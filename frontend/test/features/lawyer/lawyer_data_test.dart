import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/errors/app_exception.dart';
import 'package:legal_advisory/features/lawyer/data/earnings_models.dart';
import 'package:legal_advisory/features/lawyer/data/lawyer_account_models.dart';
import 'package:legal_advisory/features/lawyer/data/lawyer_repository.dart';

import '../../helpers/client_fixtures.dart' show page;
import '../../helpers/fake_api.dart';
import '../../helpers/lawyer_fixtures.dart';
import '../../helpers/test_app.dart';

void main() {
  group('models', () {
    test('verification status parses the older CHANGES_REQUESTED name and unknown values', () {
      expect(
        VerificationStatus.parse('CHANGES_REQUESTED'),
        VerificationStatus.moreInformationRequired,
      );
      expect(
        VerificationStatus.parse('MORE_INFORMATION_REQUIRED'),
        VerificationStatus.moreInformationRequired,
      );
      expect(VerificationStatus.parse('SOMETHING_NEW'), VerificationStatus.unknown);
      expect(VerificationStatus.parse(null), VerificationStatus.unknown);
      expect(VerificationStatus.approved.isApproved, isTrue);
      expect(VerificationStatus.underReview.canSubmit, isFalse);
      expect(VerificationStatus.rejected.canSubmit, isTrue);
    });

    test('onboarding progress counts required steps only', () {
      final o = Onboarding.fromJson(
        onboardingJson(done: {'PERSONAL', 'PROFESSIONAL', 'BAR_ENROLMENT', 'SUBMISSION'}),
      );
      expect(o.verificationStatus, VerificationStatus.draft);
      expect(o.currentStep, OnboardingStep.practiceAreas);
      // SUBMISSION is not a required step even when reported complete.
      expect(o.requiredSteps, hasLength(12));
      expect(o.completedCount, 3);
      expect(o.progress, closeTo(0.25, 1e-9));
      expect(o.stateOf(OnboardingStep.languages)!.missing, ['languages_field']);
    });

    test('an unknown onboarding step does not break parsing', () {
      final json = onboardingJson()..['current_step'] = 'BRAND_NEW_STEP';
      expect(Onboarding.fromJson(json).currentStep, OnboardingStep.unknown);
    });

    test('earnings, transactions and payouts parse, tolerating new kinds', () {
      final d = EarningsDashboard.fromJson(
        earningsJson(available: 100, pending: 50, bookingAmount: 300, platformFees: -45),
      );
      expect(d.balances.total, 150);
      expect(d.period.net, 255);
      expect(d.period.from, '2026-10-12');
      expect(d.releaseAfterDays, 7);
      final t = LedgerTransaction.fromJson(transactionJson(type: 'SOMETHING_NEW'));
      expect(t.type, TransactionType.unknown);
      final p = LawyerPayout.fromJson(payoutJson(status: 'SOMETHING_NEW'));
      expect(p.status, PayoutStatus.unknown);
    });

    test('commission percent shows up to two decimals', () {
      LawyerPrice price(int bps) =>
          LawyerPrice(consultationFee: 1, total: 1, lawyerEarnings: 1, commissionRateBps: bps);
      expect(price(1500).commissionPercent, '15%');
      expect(price(1250).commissionPercent, '12.50%');
    });
  });

  group('repository', () {
    test('earnings sends the period as dates; transactions send the kind', () async {
      final api = FakeApi()
        ..reply('GET', '/lawyer/earnings', 200, ok(earningsJson(available: 127500)))
        ..reply('GET', '/lawyer/transactions', 200, ok(page([transactionJson()], next: 'c2')));
      final repo = LawyerRepository(testDio(api), testDio(api));
      final d = await repo.earnings(from: DateTime(2026, 9, 1), to: DateTime(2026, 9, 30, 23, 59));
      expect(api.sent('/lawyer/earnings', method: 'GET').single.query, {
        'from': '2026-09-01',
        'to': '2026-09-30',
      });
      expect(d.balances.available, 127500);
      final t = await repo.transactions(type: TransactionType.refund, cursor: 'c1');
      expect(api.sent('/lawyer/transactions', method: 'GET').single.query, {
        'limit': '20',
        'cursor': 'c1',
        'type': 'REFUND',
      });
      expect(t.nextCursor, 'c2');
      expect(t.items.single.amount, 150000);
    });

    test('documents upload to the presigned URL without the API token, then complete', () async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/lawyer/documents/upload-url',
          201,
          ok({
            'upload_id': 'up-1',
            'upload': {
              'url': 'https://storage.test/private/up-1',
              'method': 'PUT',
              'headers': {'Content-Type': 'application/pdf'},
              'expires_at': '2026-10-10T10:15:00Z',
            },
          }),
        )
        ..reply('PUT', 'https://storage.test/private/up-1', 200, '')
        ..reply('POST', '/lawyer/documents/complete', 201, ok(documentJson()));
      final repo = LawyerRepository(testDio(api), testDio(api, baseUrl: ''));

      final doc = await repo.uploadDocument(
        type: DocumentType.barEnrolmentCert,
        bytes: Uint8List.fromList(List.filled(2048, 7)),
        contentType: 'application/pdf',
        filename: 'enrolment.pdf',
      );

      expect(api.requests.map((r) => '${r.method} ${r.path}'), [
        'POST /lawyer/documents/upload-url',
        'PUT https://storage.test/private/up-1',
        'POST /lawyer/documents/complete',
      ]);
      expect(api.sent('/lawyer/documents/upload-url').single.body, {
        'doc_type': 'BAR_ENROLMENT_CERT',
        'content_type': 'application/pdf',
        'size_bytes': 2048,
        'filename': 'enrolment.pdf',
      });
      final put = api.requests[1];
      expect(put.authorization, isNull);
      expect(put.headers['Content-Type'] ?? put.headers['content-type'], 'application/pdf');
      expect(api.sent('/lawyer/documents/complete').single.body, {'upload_id': 'up-1'});
      expect(doc.docType, DocumentType.barEnrolmentCert);
    });

    test('documents over 10 MB are refused before anything is sent', () async {
      final api = FakeApi();
      final repo = LawyerRepository(testDio(api), testDio(api));
      await expectLater(
        repo.uploadDocument(
          type: DocumentType.govtId,
          bytes: Uint8List(LawyerRepository.maxDocumentBytes + 1),
          contentType: 'application/pdf',
          filename: 'id.pdf',
        ),
        throwsA(isA<ApiException>()),
      );
      expect(api.requests, isEmpty);
    });

    test('verification submit sends the declaration', () async {
      final api = FakeApi()..reply('POST', '/lawyer/verification/submit', 202, ok({}));
      await LawyerRepository(testDio(api), testDio(api)).submitVerification();
      expect(api.sent('/lawyer/verification/submit').single.body, {'declaration': true});
    });
  });
}
