import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/auth/user_role.dart';
import 'package:legal_advisory/core/config/app_config.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/auth/application/auth_controller.dart';
import 'package:legal_advisory/features/notifications/application/deep_links.dart';
import 'package:legal_advisory/features/notifications/data/notification_models.dart';
import 'package:legal_advisory/features/notifications/push/push_service.dart';

import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/lawyer_fixtures.dart';
import '../../helpers/test_app.dart';
import '../../helpers/widget_helpers.dart';

// Fixtures shaped like the API schemas in backend/api/openapi.yaml.

Map<String, Object?> notificationJson({
  String id = 'n-1',
  String type = 'BOOKING_CONFIRMED',
  String? bookingId = 'bk-1',
  bool read = false,
}) => {
  'id': id,
  'type': type,
  'title': 'Booking confirmed',
  'body': 'Your lawyer has confirmed your booking.',
  'data': {'booking_id': ?bookingId},
  'read_at': read ? '2026-11-01T10:00:00Z' : null,
  'created_at': '2026-11-01T09:00:00Z',
};

/// A scripted push channel.
class FakePush implements PushService {
  final refreshes = StreamController<String>.broadcast();
  final foreground = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();
  PushMessage? initial;
  bool allowed = true;
  bool failToken = false;
  int permissionAsks = 0;
  int deletions = 0;
  @override
  String? platform = 'ANDROID';

  @override
  Future<bool> requestPermission() async {
    permissionAsks++;
    return allowed;
  }

  @override
  Future<String?> token() async {
    if (failToken) throw StateError('no play services');
    return 'fcm-token-000000000000';
  }

  @override
  Future<void> deleteToken() async => deletions++;
  @override
  Stream<String> get tokenRefreshes => refreshes.stream;
  @override
  Stream<PushMessage> get foregroundMessages => foreground.stream;
  @override
  Stream<PushMessage> get openedMessages => opened.stream;
  @override
  Future<PushMessage?> initialMessage() async => initial;
}

PushMessage bookingPush({String type = 'BOOKING_CONFIRMED', String bookingId = 'bk-1'}) =>
    PushMessage(
      title: 'Booking confirmed',
      body: 'Your lawyer has confirmed your booking.',
      data: {'type': type, 'notification_id': 'n-1', 'booking_id': bookingId},
    );

void stubBooking(FakeApi api, {String status = 'ACCEPTED'}) {
  api
    ..reply('GET', '/bookings/bk-1', 200, ok(bookingJson(id: 'bk-1', status: status)))
    ..reply('POST', '/notifications/read', 200, ok({'count': 0}))
    ..reply('POST', '/devices', 200, ok({'id': 'device-1'}));
}

Future<void> pumpWithPush(WidgetTester tester, FakeApi api, FakePush push) =>
    pumpClient(tester, api, extra: [pushServiceProvider.overrideWithValue(push)]);

void main() {
  group('deep links', () {
    const id = {'booking_id': '019a7c1e-1111-7000-8000-000000000001'};
    final client = {
      'BOOKING_CREATED': '/client/bookings/${id['booking_id']}',
      'BOOKING_CONFIRMED': '/client/bookings/${id['booking_id']}',
      'BOOKING_REJECTED': '/client/bookings/${id['booking_id']}',
      'BOOKING_RESCHEDULED': '/client/bookings/${id['booking_id']}',
      'BOOKING_REMINDER': '/client/bookings/${id['booking_id']}',
      'PAYMENT_SUCCESS': '/client/bookings/${id['booking_id']}',
      'PAYMENT_FAILED': '/client/bookings/${id['booking_id']}',
      'REFUND_PROCESSED': '/client/bookings/${id['booking_id']}',
      'CONSULTATION_COMPLETED': '/client/bookings/${id['booking_id']}',
      'CONSULTATION_STARTED': '/client/bookings/${id['booking_id']}/consultation',
      'REVIEW_REMINDER': '/client/bookings/${id['booking_id']}/review',
    };
    client.forEach((type, route) {
      test('client: $type', () {
        expect(routeForNotification(type, id, AppExperience.client), route);
      });
    });

    final lawyer = {
      'NEW_BOOKING': '/lawyer/bookings/${id['booking_id']}',
      'BOOKING_RESCHEDULED': '/lawyer/bookings/${id['booking_id']}',
      'BOOKING_REMINDER': '/lawyer/bookings/${id['booking_id']}',
      'CONSULTATION_COMPLETED': '/lawyer/bookings/${id['booking_id']}',
    };
    lawyer.forEach((type, route) {
      test('lawyer: $type', () {
        expect(routeForNotification(type, id, AppExperience.lawyer), route);
      });
    });

    test('lawyer events without a booking', () {
      expect(routeForNotification('NEW_REVIEW', {}, AppExperience.lawyer), '/lawyer/reviews');
      expect(
        routeForNotification('VERIFICATION_UPDATE', {}, AppExperience.lawyer),
        '/lawyer/verification',
      );
    });

    test('a payload cannot choose a path', () {
      for (final bad in ['../../admin', 'bk/1', 'x?y=1', '', 'a b', 7, null]) {
        expect(
          routeForNotification('BOOKING_CONFIRMED', {'booking_id': bad}, AppExperience.client),
          '/client/notifications',
        );
      }
      expect(
        routeForNotification('BOOKING_CONFIRMED', {
          'route': '/lawyer/earnings',
        }, AppExperience.client),
        '/client/notifications',
      );
    });

    test('an unknown type still opens its booking', () {
      expect(
        routeForNotification('SOMETHING_NEW', {'booking_id': 'bk-1'}, AppExperience.client),
        '/client/bookings/bk-1',
      );
    });
  });

  test('a notification without data still parses', () {
    final n = AppNotification.fromJson({
      'id': 'n',
      'type': 'X',
      'title': 'T',
      'created_at': '2026-11-01T09:00:00Z',
    });
    expect(n.data, isEmpty);
    expect(n.isRead, isFalse);
  });

  test('Firebase settings are optional and blank means none', () {
    final c = AppConfig.validated(
      environment: AppEnvironment.development,
      apiBaseUrl: 'http://localhost:8080',
      firebaseApiKey: '  ',
      firebaseProjectId: 'p',
    );
    expect(c.firebaseApiKey, isNull);
    expect(c.firebaseProjectId, 'p');
  });

  group('device registration', () {
    testWidgets('signing in registers the token and install', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      final push = FakePush();
      await pumpWithPush(tester, api, push);
      final body = api.sent('/devices').single.body as Map;
      expect(body['platform'], 'ANDROID');
      expect(body['fcm_token'], 'fcm-token-000000000000');
      expect(body['device_id'], isNotEmpty);
    });

    testWidgets('a refreshed token is sent again', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      final push = FakePush();
      await pumpWithPush(tester, api, push);
      push.refreshes.add('fcm-token-refreshed-00000');
      await tester.pumpAndSettle();
      final sent = api.sent('/devices');
      expect(sent, hasLength(2));
      expect((sent.last.body as Map)['fcm_token'], 'fcm-token-refreshed-00000');
    });

    testWidgets('permission refused sends nothing, and the app works', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      final push = FakePush()..allowed = false;
      await pumpWithPush(tester, api, push);
      expect(push.permissionAsks, 1);
      expect(api.sent('/devices'), isEmpty);
      expect(byKey('notificationBell'), findsOneWidget);
    });

    testWidgets('a registration failure does not get in the way', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api.reply('POST', '/devices', 500, apiError('INTERNAL_ERROR', 'boom'));
      await pumpWithPush(tester, api, FakePush());
      expect(byKey('notificationBell'), findsOneWidget);
    });

    testWidgets('a token failure does not get in the way', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      await pumpWithPush(tester, api, FakePush()..failToken = true);
      expect(api.sent('/devices'), isEmpty);
      expect(byKey('notificationBell'), findsOneWidget);
    });

    testWidgets('without Firebase nothing is registered', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      await pumpClient(tester, api);
      expect(api.sent('/devices'), isEmpty);
    });

    testWidgets('signed out at launch: no registration until sign-in', (tester) async {
      final api = FakeApi();
      final push = FakePush();
      await pumpApp(tester, api, extra: [pushServiceProvider.overrideWithValue(push)]);
      expect(push.permissionAsks, 0);
      expect(api.sent('/devices'), isEmpty);
    });

    testWidgets('signing out deletes the token', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      api.reply('POST', '/auth/logout', 200, ok(null));
      final push = FakePush();
      final container = await pumpApp(
        tester,
        api,
        tokens: InMemoryTokenStorage(refreshToken: 'r-1'),
        extra: [pushServiceProvider.overrideWithValue(push)],
      );
      // Not awaited: sign-out waits on the logout request, which needs pumping.
      unawaited(container.read(authControllerProvider.notifier).signOut());
      await tester.pumpAndSettle();
      expect(push.deletions, 1);
    });
  });

  group('messages', () {
    testWidgets('foreground: a banner offers to open it, and refreshes the badge', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      api.reply('GET', '/notifications/unread-count', 200, ok({'count': 0}));
      final push = FakePush();
      await pumpWithPush(tester, api, push);
      expect(find.text('1'), findsNothing);

      api.reply('GET', '/notifications/unread-count', 200, ok({'count': 1}));
      push.foreground.add(bookingPush());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // the banner slides in
      expect(byKey('pushBanner'), findsOneWidget);
      expect(find.text('Booking confirmed'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      await tester.pumpAndSettle();
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      expect(router(tester).location, '/client/bookings/bk-1');
    });

    testWidgets('background: a tap opens the screen and marks it read', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      final push = FakePush();
      await pumpWithPush(tester, api, push);
      push.opened.add(bookingPush());
      await tester.pumpAndSettle();
      expect(router(tester).location, '/client/bookings/bk-1');
      expect((api.sent('/notifications/read').single.body as Map)['ids'], ['n-1']);
    });

    testWidgets('terminated: the launching notification opens after sign-in', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      final push = FakePush()..initial = bookingPush();
      await pumpWithPush(tester, api, push);
      await tester.pumpAndSettle();
      expect(router(tester).location, '/client/bookings/bk-1');
    });

    testWidgets('consultation started opens the consultation screen route', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      api.reply('GET', '/bookings/bk-1/consultation', 404, apiError('NOT_FOUND', 'Not found'));
      final push = FakePush();
      await pumpWithPush(tester, api, push);
      push.opened.add(bookingPush(type: 'CONSULTATION_STARTED'));
      await tester.pumpAndSettle();
      expect(router(tester).location, '/client/bookings/bk-1/consultation');
      // Leave, so the consultation screen's timers stop before the test ends.
      await router(tester).go(tester, '/client');
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('a lawyer lands in the lawyer app', (tester) async {
      final api = FakeApi();
      stubLawyerHome(api);
      api
        ..reply('POST', '/devices', 200, ok({'id': 'd'}))
        ..reply('POST', '/notifications/read', 200, ok({'count': 0}))
        ..reply('GET', '/lawyer/reviews', 200, ok(page([])));
      final push = FakePush();
      await pumpLawyer(tester, api, extra: [pushServiceProvider.overrideWithValue(push)]);
      push.opened.add(const PushMessage(data: {'type': 'NEW_REVIEW', 'notification_id': 'n-2'}));
      await tester.pumpAndSettle();
      expect(router(tester).location, '/lawyer/reviews');
    });
  });

  group('inbox', () {
    testWidgets('lists, opens and marks read', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      api
        ..reply('GET', '/notifications/unread-count', 200, ok({'count': 1}))
        ..reply(
          'GET',
          '/notifications',
          200,
          ok(page([notificationJson(), notificationJson(id: 'n-2', read: true)])),
        );
      await pumpClient(tester, api);
      expect(find.text('1'), findsOneWidget);

      await tapAndSettle(tester, byKey('notificationBell'));
      expect(byKey('notification-n-1'), findsOneWidget);
      expect(byKey('notification-n-2'), findsOneWidget);

      await tapAndSettle(tester, byKey('notification-n-2'));
      expect(router(tester).location, '/client/bookings/bk-1');
      expect(api.sent('/notifications/read'), isEmpty); // already read

      await router(tester).pop(tester);
      await tapAndSettle(tester, byKey('notification-n-1'));
      expect((api.sent('/notifications/read').single.body as Map)['ids'], ['n-1']);
      expect(router(tester).location, '/client/bookings/bk-1');
    });

    testWidgets('mark all read', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      stubBooking(api);
      api.reply('GET', '/notifications', 200, ok(page([notificationJson()])));
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/notifications');
      await tapAndSettle(tester, byKey('markAllRead'));
      expect((api.sent('/notifications/read').single.body as Map)['all'], true);
    });

    testWidgets('empty', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api.reply('GET', '/notifications', 200, ok(page([])));
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/notifications');
      expect(byKey('noNotifications'), findsOneWidget);
      expect(byKey('markAllRead'), findsNothing);
    });

    testWidgets('a failure offers a retry', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api.reply('GET', '/notifications', 500, apiError('INTERNAL_ERROR', 'boom'));
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/notifications');
      expect(find.text('Try again'), findsOneWidget);
    });
  });

  group('preferences', () {
    Map<String, Object?> categories({bool bookings = true}) => {
      'categories': [
        {'category': 'BOOKINGS', 'push': bookings},
        {'category': 'REMINDERS', 'push': true},
        {'category': 'PAYMENTS', 'push': true},
        {'category': 'CONSULTATIONS', 'push': true},
        {'category': 'REVIEWS', 'push': true},
        {'category': 'ACCOUNT', 'push': true},
      ],
    };

    testWidgets('a client sees client categories and can turn one off', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api
        ..reply('GET', '/notifications/preferences', 200, ok(categories()))
        ..reply('PUT', '/notifications/preferences', 200, ok(categories(bookings: false)));
      tester.view
        ..physicalSize = const Size(800, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/account/settings');
      expect(byKey('pushCategory-BOOKINGS'), findsOneWidget);
      expect(byKey('pushCategory-PAYMENTS'), findsOneWidget);
      expect(byKey('pushCategory-REVIEWS'), findsNothing);
      expect(byKey('pushCategory-ACCOUNT'), findsNothing);

      await tapAndSettle(tester, byKey('pushCategory-BOOKINGS'));
      final sent = api.sent('/notifications/preferences', method: 'PUT').single.body as Map;
      expect(sent['categories'], [
        {'category': 'BOOKINGS', 'push': false},
      ]);
      expect(tester.widget<SwitchListTile>(byKey('pushCategory-BOOKINGS')).value, isFalse);
    });

    testWidgets('a failed save keeps the switch and says why', (tester) async {
      final api = FakeApi();
      stubClientHome(api);
      api
        ..reply('GET', '/notifications/preferences', 200, ok(categories()))
        ..reply('PUT', '/notifications/preferences', 422, apiError('VALIDATION_FAILED', 'No.'));
      tester.view
        ..physicalSize = const Size(800, 2400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pumpClient(tester, api);
      await router(tester).push(tester, '/client/account/settings');
      await tapAndSettle(tester, byKey('pushCategory-BOOKINGS'));
      expect(tester.widget<SwitchListTile>(byKey('pushCategory-BOOKINGS')).value, isTrue);
      expect(find.byType(SnackBar), findsOneWidget);
    });
  });
}
