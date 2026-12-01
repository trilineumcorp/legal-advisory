import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/errors/app_exception.dart';
import 'package:legal_advisory/core/format/formatters.dart';
import 'package:legal_advisory/core/reference/india.dart';
import 'package:legal_advisory/features/bookings/data/booking_models.dart';
import 'package:legal_advisory/features/bookings/data/bookings_repository.dart';
import 'package:legal_advisory/features/catalog/data/catalog_models.dart';
import 'package:legal_advisory/features/lawyers/data/lawyer_filters.dart';
import 'package:legal_advisory/features/lawyers/data/lawyer_models.dart';
import 'package:legal_advisory/features/lawyers/data/lawyers_repository.dart';
import 'package:legal_advisory/features/payments/data/payments_repository.dart';
import 'package:legal_advisory/features/profile/data/profile_models.dart';
import 'package:legal_advisory/features/profile/data/profile_repository.dart';

import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('models', () {
    test('a search result carries every card field from the API', () {
      final l = PublicLawyer.fromJson(lawyerJson());
      expect(l.displayName, 'Adv. Meera Iyer');
      expect(l.verified, isTrue);
      expect(l.experienceYears, 12);
      expect(l.sortedPracticeAreas.first.category.name, 'Family Law');
      expect(l.languages.map((x) => languageName(x.code)), ['English', 'Hindi', 'Marathi']);
      expect(l.rating?.average, 4.6);
      expect(Fmt.money(l.priceFrom!.total), '₹1,500');
      expect(l.consultationModes, [ConsultationMode.video, ConsultationMode.audio]);
    });

    test('unknown modes and statuses from a newer server are tolerated', () {
      final l = PublicLawyer.fromJson(lawyerJson(modes: ['VIDEO', 'HOLOGRAM'], rating: null));
      expect(l.consultationModes, [ConsultationMode.video]);
      expect(l.rating, isNull);
      final b = Booking.fromJson(bookingJson(status: 'ESCALATED'));
      expect(b.status, BookingStatus.unknown);
    });

    test('availability is grouped by the local day, in order', () {
      final a = LawyerAvailability.fromJson(
        availabilityJson([slotStart(2, 9), slotStart(1, 9), slotStart(1, 5)]),
      );
      final days = a.slotsByLocalDay;
      expect(days.values.expand((s) => s), hasLength(3));
      final all = days.values.expand((s) => s).map((s) => s.startAt).toList();
      expect(all, orderedEquals([...all]..sort()));
    });

    test('booking helpers', () {
      final now = DateTime.now().toUtc();
      final held = Booking.fromJson(
        bookingJson(
          status: 'PENDING',
          paid: false,
          holdExpiresAt: now.add(const Duration(minutes: 10)),
          actions: ['cancel'],
        ),
      );
      expect(held.canPayAt(now), isTrue);
      expect(held.canPayAt(now.add(const Duration(minutes: 11))), isFalse);
      expect(held.can(BookingActions.cancel), isTrue);
      expect(held.can(BookingActions.reschedule), isFalse);
      expect(held.durationMinutes, 30);
    });

    test('state codes and languages have display names', () {
      expect(stateName('IN-MH'), 'Maharashtra');
      expect(stateName('IN-TG'), 'Telangana', reason: 'former code');
      expect(stateName('Some Place'), 'Some Place');
      expect(languageName('xx'), 'XX');
    });

    test('profile update replaces the whole profile', () {
      const update = ProfileUpdate(
        fullName: ' Asha Rao ',
        city: 'Pune',
        state: 'Maharashtra',
        locale: 'en-IN',
        timezone: 'Asia/Kolkata',
        line2: 'Flat 4',
        preferredLanguages: ['en', 'mr'],
      );
      final json = update.toJson();
      expect(json['full_name'], 'Asha Rao');
      final profile = json['profile']! as Map<String, Object?>;
      final address = profile['address']! as Map<String, Object?>;
      expect(address['line2'], isNull, reason: 'line2 requires line1');
      expect(address['city'], 'Pune');
      expect(profile['preferred_languages'], ['en', 'mr']);
      expect(profile.containsKey('gender'), isTrue, reason: 'cleared fields are sent as null');
    });
  });

  group('filters', () {
    test('every filter maps to the API query', () {
      final q = const LawyerFilters(
        query: '  divorce  ',
        categorySlug: 'family-law',
        serviceSlug: 'family-law-consultation',
        city: ' Pune ',
        state: 'IN-MH',
        language: 'mr',
        minExperience: 5,
        mode: ConsultationMode.video,
        minFee: 50000,
        maxFee: 200000,
        minRating: 4,
        availableWithinDays: 3,
        sort: LawyerSort.feeLow,
      ).toQuery();
      expect(q, {
        'q': 'divorce',
        'category': 'family-law',
        'service': 'family-law-consultation',
        'city': 'Pune',
        'state': 'IN-MH',
        'language': 'mr',
        'min_experience': 5,
        'mode': 'VIDEO',
        'min_fee': 50000,
        'max_fee': 200000,
        'min_rating': 4.0,
        'available_within_days': 3,
        'sort': 'fee_low',
      });
    });

    test('short queries are not sent and a date wins over a day range', () {
      final f = LawyerFilters(
        query: 'a',
        availableOn: DateTime(2026, 11, 3),
        availableWithinDays: 3,
      );
      expect(f.toQuery(), {'available_on': '2026-11-03'});
      expect(f.effectiveSort, LawyerSort.recommended);
      expect(const LawyerFilters(query: 'tax').effectiveSort, LawyerSort.relevance);
      expect(f.refinementCount, 1);
      expect(const LawyerFilters().isEmpty, isTrue);
    });
  });

  group('repositories', () {
    test('search sends filters, limit and cursor and parses the page', () async {
      final api = FakeApi()..reply('GET', '/lawyers', 200, ok(page([lawyerJson()], next: 'cur-2')));
      final repo = LawyersRepository(testDio(api));
      final result = await repo.search(
        const LawyerFilters(mode: ConsultationMode.chat),
        cursor: 'cur-1',
      );
      expect(result.items.single.id, 'lw-1');
      expect(result.nextCursor, 'cur-2');
      expect(api.requests.single.query, {'mode': 'CHAT', 'limit': '20', 'cursor': 'cur-1'});
    });

    test('availability asks for a service and a date range', () async {
      final api = FakeApi()
        ..reply('GET', '/lawyers/lw-1/availability', 200, ok(availabilityJson([slotStart(1, 5)])));
      await LawyersRepository(
        testDio(api),
      ).availability('lw-1', serviceId: 'sv-1', from: DateTime(2026, 10, 12));
      expect(api.requests.single.query, {'service_id': 'sv-1', 'days': '14', 'from': '2026-10-12'});
    });

    test('a booking is created with the slot and an idempotency key, never a price', () async {
      final api = FakeApi()..reply('POST', '/bookings', 201, ok(bookingJson(status: 'PENDING')));
      final start = DateTime.utc(2026, 11, 3, 5, 30);
      await BookingsRepository(
        testDio(api),
      ).create(lawyerServiceId: 'sv-1', startAt: start, idempotencyKey: 'bk_abc12345');
      expect(api.sent('/bookings').single.body, {
        'lawyer_service_id': 'sv-1',
        'start_at': '2026-11-03T05:30:00.000Z',
        'idempotency_key': 'bk_abc12345',
      });
    });

    test('bookings are listed by status with order and cursor', () async {
      final api = FakeApi()..reply('GET', '/bookings', 200, ok(page([bookingJson()])));
      await BookingsRepository(
        testDio(api),
      ).list(statuses: BookingsTab.past.statuses, order: 'desc', cursor: 'c');
      expect(api.requests.single.query, {
        'status': 'COMPLETED,CANCELLED,REJECTED,NO_SHOW,REFUND_PENDING,REFUNDED',
        'order': 'desc',
        'limit': '20',
        'cursor': 'c',
      });
    });

    test('short cancellation reasons are not sent (the API needs 5+ characters)', () async {
      final api = FakeApi()..reply('POST', '/bookings/bk-1/cancel', 200, ok(bookingJson()));
      final repo = BookingsRepository(testDio(api));
      await repo.cancel('bk-1', reason: 'no');
      await repo.cancel('bk-1', reason: 'Travelling that day');
      expect(api.requests.map((r) => r.body), [
        <String, dynamic>{},
        {'reason': 'Travelling that day'},
      ]);
    });

    test('payment verification reports when the server is still confirming', () async {
      final api = FakeApi()
        ..on(
          'POST',
          '/payments/verify',
          (_) => FakeResponse(202, ok({...orderJson(), 'checkout': null})),
        );
      final result = await PaymentsRepository(testDio(api)).verify(orderId: 'la_order_123');
      expect(result.pending, isTrue);
      // Only the order ID: nothing from the SDK callback is trusted.
      expect(api.requests.single.body, {'order_id': 'la_order_123'});
    });

    test('checkout options carry the Cashfree session, never a secret', () {
      final p = Payment.fromJson(orderJson(amount: 155900));
      final c = p.checkout!;
      expect(c.provider, 'CASHFREE');
      expect(c.orderId, 'la_order_123');
      expect(c.paymentSessionId, 'session_test_abc');
      expect(c.environment, 'SANDBOX');
      expect(c.amount, 155900);
      expect(c.toJson().keys, isNot(contains(matches(RegExp('secret', caseSensitive: false)))));
    });

    test('profile updates send If-Match and return the new ETag', () async {
      final api = FakeApi()
        ..on('PUT', '/me', (_) => FakeResponse(200, ok(meJson()), headers: {'etag': '"v2"'}));
      final dio = testDio(api);
      final result = await ProfileRepository(dio, dio).update(
        const ProfileUpdate(
          fullName: 'Asha Rao',
          city: 'Pune',
          state: 'Maharashtra',
          locale: 'en-IN',
          timezone: 'Asia/Kolkata',
        ),
        etag: '"v1"',
      );
      expect(api.requests.single.headers['If-Match'], '"v1"');
      expect(result.etag, '"v2"');
    });

    test('an avatar is uploaded to the presigned URL, then confirmed', () async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/me/avatar/upload-url',
          201,
          ok({
            'upload_id': 'up-1',
            'upload': {
              'url': 'https://storage.example.test/avatars/x?sig=1',
              'method': 'PUT',
              'headers': {'Content-Type': 'image/jpeg'},
              'expires_at': '2026-10-10T10:15:00Z',
            },
          }),
        )
        ..reply('PUT', 'https://storage.example.test/avatars/x?sig=1', 200, '')
        ..reply(
          'POST',
          '/me/avatar/complete',
          200,
          ok({'url': 'u', 'expires_at': '2026-10-10T10:15:00Z'}),
        );
      final dio = testDio(api);
      final uploads = testDio(api, baseUrl: '');
      await ProfileRepository(
        dio,
        uploads,
      ).uploadAvatar(Uint8List.fromList([1, 2, 3]), 'image/jpeg');
      expect(api.requests.map((r) => r.method), ['POST', 'PUT', 'POST']);
      expect(api.requests[1].authorization, isNull, reason: 'no bearer token to storage');
      expect(api.requests.last.body, {'upload_id': 'up-1'});
    });

    test('oversized photos are refused before any request', () async {
      final api = FakeApi();
      final dio = testDio(api);
      await expectLater(
        ProfileRepository(dio, dio).uploadAvatar(Uint8List(6 * 1024 * 1024), 'image/jpeg'),
        throwsA(isA<ApiException>()),
      );
      expect(api.requests, isEmpty);
    });
  });
}
