import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/chat/realtime/chat_realtime.dart';

import 'client_fixtures.dart';
import 'fake_api.dart';
import 'test_app.dart';

// Lawyer-side fixtures shaped like the API schemas in
// backend/api/openapi.yaml. Test data only.

const onboardingSteps = [
  'PERSONAL',
  'PROFESSIONAL',
  'BAR_ENROLMENT',
  'PRACTICE_AREAS',
  'LANGUAGES',
  'JURISDICTION',
  'OFFICE',
  'CONSULTATION_TYPES',
  'SERVICES',
  'PRICING',
  'AVAILABILITY',
  'DOCUMENTS',
  'SUBMISSION',
];

/// `GET /lawyer/onboarding`. Steps in [done] are complete; the rest list
/// [missing] fields. Steps are locked while the profile is in review.
Map<String, Object?> onboardingJson({
  String status = 'DRAFT',
  Set<String>? done,
  bool canSubmit = false,
  Map<String, Object?>? decision,
}) {
  final completed = done ?? onboardingSteps.toSet();
  final locked = status == 'SUBMITTED' || status == 'UNDER_REVIEW';
  return {
    'verification_status': status,
    'current_step': onboardingSteps.firstWhere(
      (s) => !completed.contains(s),
      orElse: () => 'COMPLETE',
    ),
    'can_submit': canSubmit,
    'steps': [
      for (final s in onboardingSteps)
        {
          'step': s,
          'complete': completed.contains(s),
          'editable': !locked,
          'missing': completed.contains(s) ? <String>[] : ['${s.toLowerCase()}_field'],
        },
    ],
    'latest_decision': decision,
  };
}

/// `GET /lawyer/profile`.
Map<String, Object?> ownProfileJson({String status = 'APPROVED', List<String>? modes}) => {
  'id': 'lw-1',
  'slug': 'meera-iyer-lw-1',
  'verification_status': status,
  'onboarding_step': 'COMPLETE',
  'verified_at': status == 'APPROVED' ? '2026-03-01T00:00:00Z' : null,
  'personal': {'display_name': 'Adv. Meera Iyer', 'gender': 'FEMALE'},
  'professional': {
    'headline': 'Family and property disputes',
    'bio': 'Advocate practising before the Bombay High Court.',
    'experience_years': 12,
    'education': <Object?>[],
  },
  'bar_enrolment': {
    'bar_council_state': 'IN-MH',
    'enrolment_number': 'MAH/1234/2014',
    'enrolment_date': '2014-06-01',
  },
  'practice_areas': <Object?>[],
  'languages': <Object?>[],
  'jurisdiction': {
    'courts': ['Bombay High Court'],
    'practice_states': ['IN-MH'],
  },
  'office': null,
  'consultation_modes': modes ?? ['VIDEO', 'AUDIO'],
  'is_accepting_bookings': status == 'APPROVED',
};

/// One of the lawyer's own services (`LawyerService`).
Map<String, Object?> ownServiceJson({String id = 'osv-1', int fee = 120000}) => {
  'id': id,
  'legal_service_id': 'ls-1',
  'template_name': 'Family law consultation',
  'title': 'Family law consultation',
  'description': null,
  'mode': 'VIDEO',
  'duration_minutes': 30,
  'price': {'amount': fee, 'currency': 'INR'},
  'is_active': true,
  'pricing': null,
};

/// `GET /lawyer/availability` with Monday hours.
Map<String, Object?> availabilityConfigJson() => {
  'timezone': 'Asia/Kolkata',
  'rules': [
    {'id': 'r-1', 'weekday': 1, 'start': '10:00', 'end': '13:00'},
  ],
  'min_notice_minutes': 120,
  'booking_horizon_days': 30,
  'buffer_minutes': 0,
  'slot_interval_minutes': 30,
  'observe_public_holidays': true,
  'dates': <Object?>[],
  'blocks': <Object?>[],
  'holidays': <Object?>[],
};

/// A verification document's metadata (`LawyerDocument`).
Map<String, Object?> documentJson({
  String id = 'doc-1',
  String type = 'BAR_ENROLMENT_CERT',
  String filename = 'enrolment.pdf',
}) => {
  'id': id,
  'doc_type': type,
  'status': 'UPLOADED',
  'mime_type': 'application/pdf',
  'size_bytes': 2048,
  'original_filename': filename,
  'verification_id': null,
  'created_at': '2026-10-09T10:00:00Z',
};

/// `GET /lawyer/earnings`: balances and totals from the server's ledger.
Map<String, Object?> earningsJson({
  int available = 0,
  int pending = 0,
  int inPayout = 0,
  int paidOut = 0,
  int bookingAmount = 0,
  int platformFees = 0,
  int refunds = 0,
  int adjustments = 0,
}) {
  final totals = {
    'booking_amount': bookingAmount,
    'platform_fees': platformFees,
    'refunds': refunds,
    'adjustments': adjustments,
    'net': bookingAmount + platformFees + refunds + adjustments,
  };
  return {
    'currency': 'INR',
    'balances': {
      'pending': pending,
      'available': available,
      'in_payout': inPayout,
      'total': pending + available + inPayout,
    },
    'paid_out': paidOut,
    'period': {...totals, 'from': '2026-10-12', 'to': '2026-11-10', 'timezone': 'Asia/Kolkata'},
    'lifetime': totals,
    'release_after_days': 7,
  };
}

/// A line of `GET /lawyer/transactions`.
Map<String, Object?> transactionJson({
  String id = 'j-1:BOOKING_AMOUNT',
  String type = 'BOOKING_AMOUNT',
  int amount = 150000,
  String? bookingId = 'bk-1',
  String? description,
}) => {
  'id': id,
  'type': type,
  'amount': amount,
  'booking_id': bookingId,
  'booking_reference': bookingId == null ? null : 'LA-${bookingId.toUpperCase()}',
  'payout_id': null,
  'description': description,
  'created_at': '2026-11-08T06:00:00Z',
};

/// A payout of `GET /lawyer/payouts`.
Map<String, Object?> payoutJson({
  String id = 'po-1',
  String status = 'COMPLETED',
  int amount = 127500,
  String? utr = 'UTR123456789',
  String? failureReason,
}) => {
  'id': id,
  'amount': amount,
  'currency': 'INR',
  'status': status,
  'utr': utr,
  'failure_reason': failureReason,
  'created_at': '2026-11-01T06:00:00Z',
  'processing_at': '2026-11-01T07:00:00Z',
  'paid_at': status == 'COMPLETED' ? '2026-11-02T06:00:00Z' : null,
  'failed_at': status == 'FAILED' ? '2026-11-02T06:00:00Z' : null,
  'reversed_at': null,
};

/// A booking as its lawyer sees it.
Map<String, Object?> lawyerBookingJson({
  String id = 'bk-1',
  String status = 'CONFIRMED',
  DateTime? start,
  List<String> actions = const ['accept', 'reject', 'cancel'],
}) => {
  ...bookingJson(id: id, status: status, start: start, actions: actions),
  'client_name': 'Ravi Kumar',
};

/// Registers what a signed-in lawyer's dashboard loads.
void stubLawyerHome(
  FakeApi api, {
  String status = 'APPROVED',
  Map<String, Object?>? onboarding,
  List<Object?> bookings = const [],
  Map<String, Object?>? earnings,
  List<Object?> transactions = const [],
  List<Object?> payouts = const [],
}) {
  api
    ..reply('POST', '/auth/refresh', 200, ok(tokenJson(access: 'a-1', refresh: 'r-2')))
    ..reply(
      'GET',
      '/me',
      200,
      ok(
        userJson(
          id: 'u-lw',
          fullName: 'Meera Iyer',
          roles: ['LAWYER'],
          lawyer: {'profile_id': 'lw-1', 'verification_status': status},
        ),
      ),
    )
    ..reply('GET', '/lawyer/onboarding', 200, ok(onboarding ?? onboardingJson(status: status)))
    ..reply('GET', '/lawyer/profile', 200, ok(ownProfileJson(status: status)))
    ..reply('GET', '/bookings', 200, ok(page(bookings)))
    ..reply('GET', '/lawyer/earnings', 200, ok(earnings ?? earningsJson()))
    ..reply('GET', '/lawyer/transactions', 200, ok(page(transactions)))
    ..reply('GET', '/lawyer/payouts', 200, ok(page(payouts)));
}

/// Pumps the app signed in as a lawyer (session restored at launch).
Future<void> pumpLawyer(
  WidgetTester tester,
  FakeApi api, {
  List<Override> extra = const [],
  SocketConnector? sockets,
}) => pumpApp(
  tester,
  api,
  tokens: InMemoryTokenStorage(refreshToken: 'r-1'),
  extra: extra,
  sockets: sockets,
);
