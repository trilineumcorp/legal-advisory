import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/config/app_config.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/chat/realtime/chat_realtime.dart';
import 'package:legal_advisory/features/payments/application/checkout_gateway.dart';
import 'package:legal_advisory/features/payments/data/payments_repository.dart';

import 'fake_api.dart';
import 'test_app.dart';

// Fixtures shaped like the API schemas in backend/api/openapi.yaml. They are
// test data only; the app never ships with any of it.

Map<String, Object?> clientPrice(int fee, {int platform = 0, int tax = 0}) => {
  'consultation_fee': fee,
  'platform_fee': platform,
  'tax': tax,
  'total': fee + platform + tax,
  'currency': 'INR',
};

Map<String, Object?> lawyerJson({
  String id = 'lw-1',
  String name = 'Adv. Meera Iyer',
  int experience = 12,
  int fee = 150000,
  Map<String, Object?>? rating = const {'average': 4.6, 'count': 38},
  List<String> modes = const ['VIDEO', 'AUDIO'],
}) => {
  'id': id,
  'slug': 'meera-iyer-$id',
  'display_name': name,
  'headline': 'Family and property disputes',
  'city': 'Mumbai',
  'state': 'IN-MH',
  'experience_years': experience,
  'consultation_modes': modes,
  'practice_areas': [
    {
      'category': {'id': 'c1', 'slug': 'family-law', 'name': 'Family Law'},
      'is_primary': true,
      'years_experience': 10,
    },
    {
      'category': {'id': 'c2', 'slug': 'property-law', 'name': 'Property Law'},
      'is_primary': false,
      'years_experience': null,
    },
  ],
  'languages': [
    {'code': 'en', 'proficiency': 'FLUENT'},
    {'code': 'hi', 'proficiency': 'NATIVE'},
    {'code': 'mr', 'proficiency': null},
  ],
  'rating': rating,
  'price_from': clientPrice(fee),
  'distance_km': null,
  'verified': true,
};

Map<String, Object?> serviceJson({
  String id = 'sv-1',
  String title = 'Family law consultation',
  String mode = 'VIDEO',
  int minutes = 30,
  int fee = 150000,
}) => {
  'id': id,
  'legal_service_id': 'ls-1',
  'title': title,
  'description': 'Discuss your matter and next steps.',
  'mode': mode,
  'duration_minutes': minutes,
  'price': {'amount': fee, 'currency': 'INR'},
  'pricing': clientPrice(fee),
};

Map<String, Object?> profileJson({String id = 'lw-1', List<Map<String, Object?>>? services}) => {
  ...lawyerJson(id: id),
  'bio': 'Advocate practising before the Bombay High Court.',
  'bar_council_state': 'IN-MH',
  'courts': ['Bombay High Court', 'Family Court, Bandra'],
  'verified_since': '2025-03-01T00:00:00Z',
  'services': services ?? [serviceJson()],
  'reviews': {
    'average': 4.6,
    'count': 38,
    'distribution': {'1': 1, '2': 1, '3': 2, '4': 8, '5': 26},
  },
};

Map<String, Object?> reviewJson(String id, {int rating = 5}) => {
  'id': id,
  'rating': rating,
  'professionalism': rating,
  'communication': rating,
  'timeliness': rating,
  'comment': 'Clear and practical advice.',
  'author': 'Verified client',
  'edited': false,
  'lawyer_response': null,
  'lawyer_responded_at': null,
  'created_at': '2026-09-20T10:00:00Z',
};

/// Midnight-aligned UTC slot starts from tomorrow, so they are always ahead.
DateTime slotStart(int dayOffset, int hourUtc) {
  final now = DateTime.now().toUtc();
  return DateTime.utc(now.year, now.month, now.day + dayOffset, hourUtc);
}

Map<String, Object?> availabilityJson(List<DateTime> starts, {int minutes = 30}) {
  final byDate = <String, List<Map<String, String>>>{};
  for (final s in starts) {
    final d = '${s.year}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}';
    (byDate[d] ??= []).add({
      'start_at': s.toIso8601String(),
      'end_at': s.add(Duration(minutes: minutes)).toIso8601String(),
    });
  }
  return {
    'timezone': 'Asia/Kolkata',
    'duration_minutes': minutes,
    'days': [
      for (final e in byDate.entries) {'date': e.key, 'slots': e.value},
    ],
  };
}

Map<String, Object?> bookingJson({
  String id = 'bk-1',
  String status = 'ACCEPTED',
  DateTime? start,
  int fee = 150000,
  DateTime? holdExpiresAt,
  List<String> actions = const ['cancel', 'reschedule'],
  bool paid = true,
  int refund = 0,
}) {
  final s = start ?? slotStart(2, 6);
  return {
    'id': id,
    'reference': 'LA-BK-${id.toUpperCase()}',
    'status': status,
    'lawyer_id': 'lw-1',
    'lawyer_name': 'Adv. Meera Iyer',
    'client_name': null,
    'lawyer_service_id': 'sv-1',
    'service_title': 'Family law consultation',
    'mode': 'VIDEO',
    'start_at': s.toIso8601String(),
    'end_at': s.add(const Duration(minutes: 30)).toIso8601String(),
    'hold_expires_at': holdExpiresAt?.toIso8601String(),
    'accept_by': null,
    'price': clientPrice(fee),
    'refund_amount': refund,
    'cancellation': null,
    'rejection_reason': null,
    'reschedule': null,
    'reschedule_count': 0,
    'paid_at': paid ? '2026-10-01T10:00:00Z' : null,
    'accepted_at': null,
    'started_at': null,
    'completed_at': null,
    'refunded_at': null,
    'allowed_actions': actions,
    'created_at': '2026-10-01T09:55:00Z',
  };
}

Map<String, Object?> page(List<Object?> items, {String? next}) => {
  'items': items,
  'next_cursor': next,
};

Map<String, Object?> meJson({bool completed = true}) => {
  ...userJson(),
  'email': 'asha@example.com',
  'profile': {
    'address': completed
        ? {
            'line1': null,
            'line2': null,
            'city': 'Pune',
            'state': 'Maharashtra',
            'postal_code': '411001',
            'country': 'IN',
          }
        : null,
    'preferred_languages': ['en'],
    'date_of_birth': null,
    'gender': null,
    'avatar': null,
    'completed': completed,
  },
  'notification_preferences': {'push': true, 'email': true, 'sms': false, 'marketing': false},
  'deletion': null,
};

/// Registers the calls of a signed-in client's home screen, with empty
/// lists unless given.
void stubClientHome(
  FakeApi api, {
  List<Object?> categories = const [],
  List<Object?> lawyers = const [],
  List<Object?> bookings = const [],
}) {
  api
    ..reply('POST', '/auth/refresh', 200, ok(tokenJson(access: 'a-1', refresh: 'r-2')))
    ..reply('GET', '/me', 200, ok(meJson()))
    ..reply('GET', '/categories', 200, ok({'items': categories}))
    ..reply('GET', '/lawyers', 200, ok(page(lawyers)))
    ..reply('GET', '/bookings', 200, ok(page(bookings)));
}

/// Pumps the app signed in as a client (session restored at launch).
Future<void> pumpClient(
  WidgetTester tester,
  FakeApi api, {
  List<Override> extra = const [],
  AppConfig? config,
  SocketConnector? sockets,
}) => pumpApp(
  tester,
  api,
  tokens: InMemoryTokenStorage(refreshToken: 'r-1'),
  extra: extra,
  config: config,
  sockets: sockets,
);

/// Checkout that returns a scripted result instead of opening Cashfree.
class FakeCheckout implements CheckoutGateway {
  FakeCheckout(this.result, {this.onOpen});

  CheckoutResult result;
  final opened = <CheckoutOptions>[];

  /// Runs while checkout is "open" (for example, to drop the network).
  void Function()? onOpen;

  @override
  bool get isSupported => true;

  @override
  Future<CheckoutResult> open(CheckoutOptions options) async {
    opened.add(options);
    onOpen?.call();
    return result;
  }
}

/// `Payment` with checkout options, as `POST /payments/orders` returns it.
Map<String, Object?> orderJson({String bookingId = 'bk-new', int amount = 150000}) => {
  'id': 'pay-1',
  'booking_id': bookingId,
  'status': 'CREATED',
  'amount': amount,
  'refunded_amount': 0,
  'currency': 'INR',
  'method': null,
  'failed_attempts': 0,
  'captured_at': null,
  'created_at': '2026-10-10T10:00:00Z',
  'checkout': {
    'provider': 'CASHFREE',
    'order_id': 'la_order_123',
    'payment_session_id': 'session_test_abc',
    'environment': 'SANDBOX',
    'amount': amount,
    'currency': 'INR',
  },
};
