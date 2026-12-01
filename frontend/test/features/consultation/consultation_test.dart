import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/features/auth/application/auth_flow.dart';
import 'package:legal_advisory/features/catalog/data/catalog_models.dart';
import 'package:legal_advisory/features/consultation/application/consultation_controller.dart';
import 'package:legal_advisory/features/consultation/call/call_engine.dart';
import 'package:legal_advisory/features/consultation/data/consultation_models.dart';
import 'package:legal_advisory/features/consultation/presentation/consultation_screen.dart';

import '../../helpers/chat_fixtures.dart';
import '../../helpers/client_fixtures.dart';
import '../../helpers/fake_api.dart';
import '../../helpers/lawyer_fixtures.dart';
import '../../helpers/widget_helpers.dart';

// Fixtures shaped like the API schemas in backend/api/openapi.yaml.

final start = DateTime.utc(2026, 11, 3, 6, 30);
final end = start.add(const Duration(minutes: 30));

Map<String, Object?> participantJson(
  String role, {
  bool me = false,
  bool inRoom = false,
  int late = 0,
  int early = 0,
  int total = 0,
  bool joined = false,
}) => {
  'role': role,
  'name': role == 'CLIENT' ? 'Asha Rao' : 'Adv. Meera Iyer',
  'is_me': me,
  'in_room': inRoom,
  'first_joined_at': joined || inRoom ? start.toIso8601String() : null,
  'last_left_at': null,
  'total_seconds': total,
  'late_by_seconds': late,
  'left_early_by_seconds': early,
};

Map<String, Object?> consultationJson({
  String mode = 'VIDEO',
  String status = 'SCHEDULED',
  bool canJoin = true,
  String? blocked,
  bool canEnd = false,
  String myRole = 'CLIENT',
  List<Object?>? participants,
  Map<String, Object?>? location,
  bool underReview = false,
}) => {
  'booking_id': 'bk-1',
  'reference': 'LA-BK-1',
  'mode': mode,
  'status': status,
  'service_title': 'Family law consultation',
  'start_at': start.toIso8601String(),
  'end_at': end.toIso8601String(),
  'opens_at': start.subtract(const Duration(minutes: 10)).toIso8601String(),
  'closes_at': end.add(const Duration(minutes: 15)).toIso8601String(),
  'can_join': canJoin,
  'join_blocked_reason': blocked,
  'can_end': canEnd,
  'my_role': myRole,
  'participants':
      participants ??
      [
        participantJson('CLIENT', me: myRole == 'CLIENT'),
        participantJson('LAWYER', me: myRole == 'LAWYER'),
      ],
  'timeline': <Object?>[],
  'location': location,
  'under_review': underReview,
  'server_time': start.toIso8601String(),
};

var _tokens = 0;

Map<String, Object?> joinJson({Map<String, Object?>? consultation, bool video = true}) => {
  'kind': 'LIVEKIT',
  'livekit': {
    'url': 'wss://lk.example.test',
    'token': 'room-token-${++_tokens}',
    'room': 'bk_bk-1',
    'identity': 'u-1',
    'expires_at': end.add(const Duration(minutes: 15)).toIso8601String(),
    'publish_video': video,
  },
  'consultation': consultation ?? consultationJson(),
};

/// A scripted media connection.
class FakeEngine implements CallEngine {
  FakeEngine(this.factory);

  final FakeEngines factory;
  final _events = StreamController<CallEvent>.broadcast();
  LiveKitAccess? access;
  final mic = <bool>[];
  final camera = <bool>[];
  bool disposed = false;
  @override
  bool remotePresent = false;

  @override
  Stream<CallEvent> get events => _events.stream;

  @override
  Future<void> connect(LiveKitAccess a) async {
    if (factory.connectFails) throw StateError('no route to host');
    access = a;
  }

  @override
  Future<void> setMicEnabled(bool enabled) async {
    if (factory.mediaDenied) throw StateError('permission denied');
    mic.add(enabled);
  }

  @override
  Future<void> setCameraEnabled(bool enabled) async {
    if (factory.mediaDenied) throw StateError('permission denied');
    camera.add(enabled);
  }

  @override
  Future<void> disconnect() async {}

  @override
  Widget? remoteVideo() => null;

  @override
  Widget? localVideo() => null;

  @override
  Future<void> dispose() async {
    disposed = true;
    await _events.close();
  }

  void emit(CallEvent e) => _events.add(e);
}

class FakeEngines {
  final all = <FakeEngine>[];
  bool connectFails = false;
  bool mediaDenied = false;

  FakeEngine get last => all.last;

  CallEngine create() {
    final e = FakeEngine(this);
    all.add(e);
    return e;
  }
}

/// Opens the consultation screen as the client (or lawyer) at a set time.
Future<FakeEngines> open(
  WidgetTester tester,
  FakeApi api, {
  Map<String, Object?>? consultation,
  bool lawyer = false,
  DateTime? now,
}) async {
  final engines = FakeEngines();
  final overrides = [
    callEngineFactoryProvider.overrideWithValue(engines.create),
    clockProvider.overrideWithValue(() => now ?? start),
  ];
  if (lawyer) {
    stubLawyerHome(api);
  } else {
    stubClientHome(api);
  }
  if (consultation != null) {
    api.reply('GET', '/bookings/bk-1/consultation', 200, ok(consultation));
  }
  if (lawyer) {
    await pumpLawyer(tester, api, extra: overrides);
    await router(tester).push(tester, '/lawyer/bookings/bk-1/consultation');
  } else {
    await pumpClient(tester, api, extra: overrides);
    await router(tester).push(tester, '/client/bookings/bk-1/consultation');
  }
  return engines;
}

/// Leaves the screen so its timers stop before the test ends.
Future<void> close(WidgetTester tester, {bool lawyer = false}) async {
  await router(tester).go(tester, lawyer ? '/lawyer' : '/client');
  await tester.pump(const Duration(seconds: 1));
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

bool joinButtonEnabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(byKey('joinConsultation')).enabled;

void main() {
  group('models', () {
    test('parse, tolerating values the app does not know yet', () {
      final c = Consultation.fromJson(
        consultationJson(status: 'SOMETHING_NEW', blocked: 'ANOTHER_REASON', canJoin: false),
      );
      expect(c.status, ConsultationStatus.unknown);
      expect(c.joinBlockedReason, JoinBlocked.unknown);
      expect(c.me!.role, ConsultationRole.client);
      expect(c.other!.name, 'Adv. Meera Iyer');
      final j = ConsultationJoin.fromJson(joinJson());
      expect(j.livekit!.publishVideo, isTrue);
      expect(j.toString(), isNot(contains('secret')));
    });

    test('retry delays grow, and attempts are limited', () {
      expect(callRetryDelay(1), const Duration(seconds: 2));
      expect(callRetryDelay(2), const Duration(seconds: 4));
      expect(callRetryDelay(3), const Duration(seconds: 8));
      expect(maxCallAttempts, greaterThan(1));
    });

    test('the office address reads as one line', () {
      const a = OfficeLocationAddress(
        line1: '1 Lane',
        city: 'Pune',
        state: 'MH',
        postalCode: '411001',
      );
      expect(a.oneLine, '1 Lane, Pune, MH 411001');
    });
  });

  group('lobby', () {
    testWidgets('before the window, joining is off and says when it opens', (tester) async {
      final api = FakeApi();
      await open(
        tester,
        api,
        consultation: consultationJson(canJoin: false, blocked: 'TOO_EARLY'),
        now: start.subtract(const Duration(hours: 1)),
      );
      expect(joinButtonEnabled(tester), isFalse);
      expect(find.textContaining('It opens'), findsOneWidget);
      await close(tester);
    });

    testWidgets('the join button follows the server as time passes', (tester) async {
      final api = FakeApi();
      await open(tester, api, consultation: consultationJson(canJoin: false, blocked: 'TOO_EARLY'));
      expect(joinButtonEnabled(tester), isFalse);
      api.reply('GET', '/bookings/bk-1/consultation', 200, ok(consultationJson()));
      await tester.pump(consultationPollInterval);
      await settle(tester);
      expect(joinButtonEnabled(tester), isTrue);
      await close(tester);
    });

    testWidgets('not accepted, finished, cancelled and reviewed states', (tester) async {
      final api = FakeApi();
      await open(
        tester,
        api,
        consultation: consultationJson(canJoin: false, blocked: 'NOT_ACCEPTED'),
      );
      expect(find.textContaining('once the lawyer accepts'), findsOneWidget);
      expect(joinButtonEnabled(tester), isFalse);

      api.reply(
        'GET',
        '/bookings/bk-1/consultation',
        200,
        ok(consultationJson(status: 'COMPLETED', canJoin: false, blocked: 'FINISHED')),
      );
      await tester.pump(consultationPollInterval);
      await settle(tester);
      expect(find.text('This consultation is complete.'), findsOneWidget);
      expect(byKey('joinConsultation'), findsNothing);

      api.reply(
        'GET',
        '/bookings/bk-1/consultation',
        200,
        ok(consultationJson(status: 'CANCELLED', canJoin: false, blocked: 'FINISHED')),
      );
      await tester.pump(consultationPollInterval);
      await settle(tester);
      expect(find.text('This consultation was cancelled.'), findsOneWidget);

      api.reply(
        'GET',
        '/bookings/bk-1/consultation',
        200,
        ok(consultationJson(canJoin: false, blocked: 'TIME_PASSED', underReview: true)),
      );
      await tester.pump(consultationPollInterval);
      await settle(tester);
      expect(byKey('underReview'), findsOneWidget);
      expect(find.textContaining('has passed'), findsOneWidget);
      await close(tester);
    });

    testWidgets('an unpaid booking explains itself', (tester) async {
      final api = FakeApi()
        ..reply(
          'GET',
          '/bookings/bk-1/consultation',
          409,
          apiError('CONSULTATION_NOT_AVAILABLE', 'Pay first.'),
        );
      await open(tester, api);
      expect(byKey('consultationNotAvailable'), findsOneWidget);
      await close(tester);
    });

    testWidgets('joining late says so, with when it still ends', (tester) async {
      final api = FakeApi();
      await open(
        tester,
        api,
        consultation: consultationJson(status: 'STARTED'),
        now: start.add(const Duration(minutes: 7)),
      );
      expect(byKey('lateNotice'), findsOneWidget);
      expect(find.textContaining('started 7 minutes ago'), findsOneWidget);
      await close(tester);
    });

    testWidgets('attendance shows late joins and early leaves', (tester) async {
      final api = FakeApi();
      await open(
        tester,
        api,
        consultation: consultationJson(
          status: 'STARTED',
          participants: [
            participantJson('CLIENT', me: true, joined: true, late: 420, early: 600, total: 300),
            participantJson('LAWYER', inRoom: true, total: 900),
          ],
        ),
      );
      expect(find.textContaining('joined 7 min late'), findsOneWidget);
      expect(find.textContaining('left 10 min early'), findsOneWidget);
      expect(find.textContaining('Here now'), findsOneWidget);
      await close(tester);
    });
  });

  group('video and audio calls', () {
    testWidgets('joining gets a token from the server and connects with it', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson());
      await tapAndSettle(tester, byKey('joinConsultation'));

      final engine = engines.last;
      expect(engine.access!.url, 'wss://lk.example.test');
      expect(engine.access!.token, startsWith('room-token-'));
      expect(engine.mic, [true]);
      expect(engine.camera, [true]);
      expect(byKey('waitingForOther'), findsOneWidget);
      expect(byKey('toggleCamera'), findsOneWidget);
      // The other party arrives, then leaves: their leaving is explained.
      engine.remotePresent = true;
      engine.emit(const CallRemoteChanged());
      await settle(tester);
      expect(byKey('otherHere'), findsOneWidget);
      engine.remotePresent = false;
      engine.emit(const CallRemoteChanged());
      await settle(tester);
      expect(byKey('otherLeft'), findsOneWidget);
      expect(find.textContaining('They can rejoin until'), findsOneWidget);

      await tapAndSettle(tester, byKey('toggleMic'));
      expect(engine.mic, [true, false]);
      await tapAndSettle(tester, byKey('toggleCamera'));
      expect(engine.camera, [true, false]);
      await close(tester);
    });

    testWidgets('an audio call has no camera', (tester) async {
      final api = FakeApi()
        ..on(
          'POST',
          '/bookings/bk-1/consultation/join',
          (_) => FakeResponse(
            200,
            ok(joinJson(video: false, consultation: consultationJson(mode: 'AUDIO'))),
          ),
        );
      final engines = await open(tester, api, consultation: consultationJson(mode: 'AUDIO'));
      expect(find.text('Join audio call'), findsOneWidget);
      await tapAndSettle(tester, byKey('joinConsultation'));
      expect(engines.last.camera, isEmpty);
      expect(engines.last.mic, [true]);
      expect(byKey('toggleCamera'), findsNothing);
      await close(tester);
    });

    testWidgets('a denied microphone keeps you in the call and says why', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson());
      engines.mediaDenied = true;
      await tapAndSettle(tester, byKey('joinConsultation'));
      expect(byKey('mediaProblem'), findsOneWidget);
      expect(byKey('leaveCall'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a brief connection loss shows reconnecting and recovers', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson());
      await tapAndSettle(tester, byKey('joinConsultation'));

      engines.last.emit(const CallReconnecting());
      await settle(tester);
      expect(find.textContaining('Reconnecting'), findsOneWidget);
      engines.last.emit(const CallReconnected());
      await settle(tester);
      expect(byKey('callBanner'), findsNothing);
      expect(
        api.sent('/bookings/bk-1/consultation/join'),
        hasLength(1),
        reason: 'the SDK resumed it',
      );
      await close(tester);
    });

    testWidgets('a lost connection rejoins with a fresh token', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson());
      await tapAndSettle(tester, byKey('joinConsultation'));
      final first = engines.last;
      final firstToken = first.access!.token;

      first.emit(const CallDropped(CallDropReason.connectionLost));
      await settle(tester);
      expect(find.textContaining('Trying again (1)'), findsOneWidget);
      expect(first.disposed, isTrue);

      await tester.pump(callRetryDelay(1));
      await settle(tester);
      expect(api.sent('/bookings/bk-1/consultation/join'), hasLength(2));
      expect(engines.last, isNot(same(first)));
      expect(engines.last.access!.token, isNot(firstToken));
      expect(byKey('callBanner'), findsNothing);
      expect(engines.last.mic, [true], reason: 'the microphone comes back on');
      await close(tester);
    });

    testWidgets('after several failures it stops and offers to try again', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson());
      engines.connectFails = true;
      await tester.tap(byKey('joinConsultation'));
      await settle(tester);
      for (var attempt = 1; attempt < maxCallAttempts; attempt++) {
        expect(find.textContaining('Trying again ($attempt)'), findsOneWidget);
        await tester.pump(callRetryDelay(attempt));
        await settle(tester);
      }
      expect(byKey('callFailed'), findsOneWidget);
      expect(api.sent('/bookings/bk-1/consultation/join'), hasLength(maxCallAttempts));

      // Nothing more happens until the user asks.
      await tester.pump(const Duration(minutes: 1));
      await settle(tester);
      expect(api.sent('/bookings/bk-1/consultation/join'), hasLength(maxCallAttempts));

      engines.connectFails = false;
      await tester.tap(byKey('joinConsultation'));
      await settle(tester);
      expect(byKey('callFailed'), findsNothing);
      expect(byKey('leaveCall'), findsOneWidget);
      await close(tester);
    });

    testWidgets('no network at all retries without treating it as the end', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      await open(tester, api, consultation: consultationJson());
      api.offline = true;
      await tester.tap(byKey('joinConsultation'));
      await settle(tester);
      expect(find.textContaining('Trying again (1)'), findsOneWidget);
      api.offline = false;
      await tester.pump(callRetryDelay(1));
      await settle(tester);
      expect(byKey('callBanner'), findsNothing);
      expect(byKey('leaveCall'), findsOneWidget);
      await close(tester);
    });

    testWidgets('if the window closed meanwhile, it stops retrying and says so', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson());
      await tapAndSettle(tester, byKey('joinConsultation'));
      api
        ..reply(
          'POST',
          '/bookings/bk-1/consultation/join',
          409,
          apiError('CONSULTATION_ENDED', 'The time has passed.'),
        )
        ..reply(
          'GET',
          '/bookings/bk-1/consultation',
          200,
          ok(consultationJson(canJoin: false, blocked: 'TIME_PASSED')),
        );
      engines.last.emit(const CallDropped(CallDropReason.connectionLost));
      await settle(tester);
      await tester.pump(callRetryDelay(1));
      await settle(tester);
      expect(byKey('callNotice'), findsOneWidget);
      expect(find.textContaining('has passed'), findsWidgets);
      expect(joinButtonEnabled(tester), isFalse);
      final calls = api.sent('/bookings/bk-1/consultation/join').length;
      await tester.pump(const Duration(minutes: 1));
      await settle(tester);
      expect(api.sent('/bookings/bk-1/consultation/join'), hasLength(calls));
      await close(tester);
    });

    testWidgets('the room closing ends the call', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson(status: 'STARTED'));
      await tapAndSettle(tester, byKey('joinConsultation'));
      api.reply(
        'GET',
        '/bookings/bk-1/consultation',
        200,
        ok(consultationJson(status: 'COMPLETED', canJoin: false, blocked: 'FINISHED')),
      );
      engines.last.emit(const CallDropped(CallDropReason.roomClosed));
      await settle(tester);
      expect(byKey('leaveCall'), findsNothing);
      expect(find.text('This consultation is complete.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(api.sent('/bookings/bk-1/consultation/join'), hasLength(1), reason: 'no retry');
      await close(tester);
    });

    testWidgets('joining from another device explains the disconnect', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson());
      await tapAndSettle(tester, byKey('joinConsultation'));
      engines.last.emit(const CallDropped(CallDropReason.replaced));
      await settle(tester);
      expect(find.textContaining('another device'), findsOneWidget);
      await close(tester);
    });

    testWidgets('leaving early asks first and can rejoin', (tester) async {
      final api = FakeApi()
        ..on('POST', '/bookings/bk-1/consultation/join', (_) => FakeResponse(200, ok(joinJson())));
      final engines = await open(tester, api, consultation: consultationJson(status: 'STARTED'));
      await tapAndSettle(tester, byKey('joinConsultation'));
      await tapAndSettle(tester, byKey('leaveCall'));
      expect(find.textContaining('You can rejoin until'), findsOneWidget);
      await tapAndSettle(tester, find.text('Stay'));
      expect(byKey('leaveCall'), findsOneWidget);
      expect(engines.last.disposed, isFalse);

      await tapAndSettle(tester, byKey('leaveCall'));
      await tapAndSettle(tester, byKey('confirmLeave'));
      expect(engines.last.disposed, isTrue);
      expect(byKey('callNotice'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      expect(
        api.sent('/bookings/bk-1/consultation/join'),
        hasLength(1),
        reason: 'leaving is not a failure',
      );

      await tapAndSettle(tester, byKey('joinConsultation'));
      expect(byKey('leaveCall'), findsOneWidget);
      expect(engines.all, hasLength(2));
      await close(tester);
    });

    testWidgets('only the lawyer can end it, which closes the call', (tester) async {
      final api = FakeApi()
        ..on(
          'POST',
          '/bookings/bk-1/consultation/join',
          (_) => FakeResponse(
            200,
            ok(
              joinJson(
                consultation: consultationJson(status: 'STARTED', canEnd: true, myRole: 'LAWYER'),
              ),
            ),
          ),
        )
        ..reply(
          'POST',
          '/bookings/bk-1/consultation/end',
          200,
          ok(
            consultationJson(
              status: 'COMPLETED',
              canJoin: false,
              blocked: 'FINISHED',
              myRole: 'LAWYER',
            ),
          ),
        );
      final engines = await open(
        tester,
        api,
        consultation: consultationJson(myRole: 'LAWYER'),
        lawyer: true,
      );
      await tapAndSettle(tester, byKey('joinConsultation'));
      expect(byKey('endConsultation'), findsOneWidget);
      await tapAndSettle(tester, byKey('endConsultation'));
      await tapAndSettle(tester, byKey('confirmEnd'));
      expect(api.sent('/bookings/bk-1/consultation/end'), hasLength(1));
      expect(engines.last.disposed, isTrue);
      expect(find.text('This consultation is complete.'), findsOneWidget);
      await close(tester, lawyer: true);
    });

    testWidgets('the client has no end button', (tester) async {
      final api = FakeApi()
        ..on(
          'POST',
          '/bookings/bk-1/consultation/join',
          (_) => FakeResponse(200, ok(joinJson(consultation: consultationJson(status: 'STARTED')))),
        );
      await open(tester, api, consultation: consultationJson(status: 'STARTED'));
      expect(byKey('endConsultation'), findsNothing);
      await tapAndSettle(tester, byKey('joinConsultation'));
      expect(byKey('endConsultation'), findsNothing);
      await close(tester);
    });
  });

  group('chat consultations', () {
    testWidgets('join opens the booking chat, and coming back records leaving', (tester) async {
      final api = FakeApi();
      stubChat(api);
      final inRoom = consultationJson(
        mode: 'CHAT',
        participants: [
          participantJson('CLIENT', me: true, inRoom: true),
          participantJson('LAWYER'),
        ],
      );
      api
        ..on(
          'POST',
          '/bookings/bk-1/consultation/join',
          (_) => FakeResponse(200, ok({'kind': 'CHAT', 'livekit': null, 'consultation': inRoom})),
        )
        ..reply(
          'POST',
          '/bookings/bk-1/consultation/leave',
          200,
          ok(consultationJson(mode: 'CHAT')),
        );
      final engines = await open(tester, api, consultation: consultationJson(mode: 'CHAT'));
      expect(find.text('Open the consultation chat'), findsOneWidget);

      await tapAndSettle(tester, byKey('joinConsultation'));
      expect(engines.all, isEmpty, reason: 'no media connection for chat');
      expect(byKey('chatTitle'), findsOneWidget);
      expect(api.sent('/bookings/bk-1/consultation/leave'), isEmpty);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(api.sent('/bookings/bk-1/consultation/leave'), hasLength(1));
      expect(find.byType(ConsultationScreen), findsOneWidget);
      await close(tester);
    });
  });

  group('in-person consultations', () {
    Map<String, Object?> office({bool checkedIn = false}) => consultationJson(
      mode: 'IN_PERSON',
      location: {
        'address': {
          'line1': '1 Court Road',
          'line2': null,
          'city': 'Pune',
          'state': 'MH',
          'postal_code': '411001',
        },
        'point': {'lat': 18.52, 'lng': 73.85},
      },
      participants: [
        participantJson('CLIENT', me: true, inRoom: checkedIn),
        participantJson('LAWYER'),
      ],
    );

    testWidgets('shows the office, and checks in and out', (tester) async {
      final api = FakeApi()
        ..on(
          'POST',
          '/bookings/bk-1/consultation/join',
          (_) => FakeResponse(
            200,
            ok({'kind': 'IN_PERSON', 'livekit': null, 'consultation': office(checkedIn: true)}),
          ),
        )
        ..reply('POST', '/bookings/bk-1/consultation/leave', 200, ok(office()));
      final engines = await open(tester, api, consultation: office());
      expect(byKey('consultationLocation'), findsOneWidget);
      expect(find.textContaining('1 Court Road, Pune'), findsOneWidget);
      expect(find.text("I've arrived"), findsOneWidget);

      await tapAndSettle(tester, byKey('joinConsultation'));
      expect(engines.all, isEmpty);
      expect(byKey('checkedIn'), findsOneWidget);
      expect(byKey('joinConsultation'), findsNothing);

      await tapAndSettle(tester, byKey('checkOut'));
      expect(api.sent('/bookings/bk-1/consultation/leave'), hasLength(1));
      expect(byKey('joinConsultation'), findsOneWidget);
      await close(tester);
    });

    testWidgets('the lawyer ends it from the lobby, after confirming', (tester) async {
      final api = FakeApi()
        ..reply(
          'POST',
          '/bookings/bk-1/consultation/end',
          200,
          ok(
            consultationJson(
              mode: 'IN_PERSON',
              status: 'COMPLETED',
              canJoin: false,
              blocked: 'FINISHED',
              myRole: 'LAWYER',
            ),
          ),
        );
      await open(
        tester,
        api,
        consultation: consultationJson(
          mode: 'IN_PERSON',
          status: 'STARTED',
          canEnd: true,
          myRole: 'LAWYER',
        ),
        lawyer: true,
      );
      await tapAndSettle(tester, byKey('endConsultation'));
      await tapAndSettle(tester, byKey('confirmEnd'));
      expect(api.sent('/bookings/bk-1/consultation/end'), hasLength(1));
      expect(find.text('This consultation is complete.'), findsOneWidget);
      await close(tester, lawyer: true);
    });
  });

  test('every mode has a label for the join button', () {
    for (final m in ConsultationMode.values) {
      expect(m.label, isNotEmpty);
    }
  });
}
