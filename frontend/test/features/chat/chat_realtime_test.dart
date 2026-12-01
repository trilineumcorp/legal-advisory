import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/config/app_config.dart';
import 'package:legal_advisory/core/network/auth_interceptor.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/auth/application/token_refresher.dart';
import 'package:legal_advisory/features/chat/realtime/chat_realtime.dart';

import '../../helpers/chat_fixtures.dart';
import '../../helpers/test_app.dart';

/// Hands out numbered tokens; null once the session is over.
class FakeRefresher implements SessionRefresher {
  int calls = 0;
  bool sessionOver = false;

  @override
  Future<String?> refresh() async {
    calls++;
    return sessionOver ? null : 'fresh-$calls';
  }
}

class Harness {
  Harness() {
    tokens.accessToken = 'access-1';
  }

  /// Starts listening (which opens the socket).
  void start() {
    container = testContainer([
      appConfigProvider.overrideWithValue(testConfig),
      tokenStorageProvider.overrideWithValue(tokens),
      sessionRefresherProvider.overrideWithValue(refresher),
      socketConnectorProvider.overrideWithValue(server.connect),
    ]);
    events = [];
    sub = container.listen(chatRealtimeProvider, (_, s) => statuses.add(s), fireImmediately: true);
    container.read(chatRealtimeProvider.notifier).events.listen(events.add);
  }

  final server = FakeSocketServer();
  final tokens = InMemoryTokenStorage();
  final refresher = FakeRefresher();
  late final ProviderContainer container;
  late final ProviderSubscription<RealtimeStatus> sub;
  late final List<ChatEvent> events;
  final statuses = <RealtimeStatus>[];

  RealtimeStatus get status => container.read(chatRealtimeProvider);

  bool _disposed = false;

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    sub.close();
    container.dispose();
  }
}

/// A test with a started harness, disposed before Flutter checks for
/// pending timers. [configure] runs before the first connection.
void realtimeTest(
  String description,
  Future<void> Function(WidgetTester tester, Harness h) body, {
  void Function(Harness h)? configure,
}) => testWidgets(description, (tester) async {
  final h = Harness();
  configure?.call(h);
  h.start();
  try {
    await body(tester, h);
  } finally {
    h.dispose();
    await tester.pump();
  }
});

/// Lets microtasks and stream events run, then advances fake time.
Future<void> wait(WidgetTester tester, [Duration d = Duration.zero]) async {
  await tester.pump();
  await tester.pump(d);
  await tester.pump();
}

void main() {
  realtimeTest('connects to /api/v1/ws and authenticates with the first message', (
    tester,
    h,
  ) async {
    await wait(tester);

    expect(h.server.links, hasLength(1));
    final link = h.server.last;
    expect(link.uri.toString(), 'ws://localhost:8080/api/v1/ws');
    expect(link.uri.query, isEmpty, reason: 'the token never goes in the URL');
    expect(link.sent.first, {'type': 'auth', 'token': 'access-1'});
    expect(h.status, RealtimeStatus.connected);
    expect(h.events, isEmpty, reason: 'the first connection is not a reconnection');
  });

  realtimeTest('reconnects with backoff after a lost connection and announces it', (
    tester,
    h,
  ) async {
    await wait(tester);

    h.server.refuse = true;
    h.server.last.serverClose(); // network drop, no close code
    await wait(tester);
    expect(h.status, RealtimeStatus.reconnecting);

    // Attempt 1 after ~1 s fails, attempt 2 after ~2 s fails, then ~4 s.
    await wait(tester, const Duration(milliseconds: 1300));
    expect(h.server.attempts, 2);
    await wait(tester, const Duration(milliseconds: 1500));
    expect(h.server.attempts, 2, reason: 'the second delay is longer');
    await wait(tester, const Duration(milliseconds: 1000));
    expect(h.server.attempts, 3);

    h.server.refuse = false;
    await wait(tester, const Duration(seconds: 5));
    expect(h.server.attempts, 4);
    expect(h.status, RealtimeStatus.connected);
    expect(h.events.whereType<Reconnected>(), hasLength(1));
  });

  testWidgets('backoff is capped at 30 seconds', (tester) async {
    expect(const RealtimeTiming().backoff(1, _ZeroRandom()), const Duration(seconds: 1));
    expect(const RealtimeTiming().backoff(4, _ZeroRandom()), const Duration(seconds: 8));
    expect(const RealtimeTiming().backoff(12, _ZeroRandom()), const Duration(seconds: 30));
    expect(
      const RealtimeTiming().backoff(12, _MaxRandom()),
      lessThanOrEqualTo(const Duration(seconds: 36)),
    );
  });

  realtimeTest('an expired token is refreshed and the socket reopens at once', (tester, h) async {
    await wait(tester);

    h.server.last.serverClose(CloseCodes.tokenExpired);
    await wait(tester);
    expect(h.refresher.calls, 1);
    expect(h.server.links, hasLength(2));
    expect(h.server.last.authTokens, ['fresh-1']);
    expect(h.status, RealtimeStatus.connected);
    // The stored access token is left to the REST client.
    expect(h.tokens.accessToken, 'access-1');
  });

  for (final code in [
    CloseCodes.unauthenticated,
    CloseCodes.forbidden,
    CloseCodes.sessionEnded,
    CloseCodes.replaced,
  ]) {
    realtimeTest('close code $code stops reconnecting', (tester, h) async {
      await wait(tester);
      h.server.last.serverClose(code);
      await wait(tester, const Duration(minutes: 5));
      expect(h.status, RealtimeStatus.unavailable);
      expect(h.server.links, hasLength(1));
    });
  }

  realtimeTest(
    'no ready answer within 10 seconds drops and retries',
    configure: (h) {
      h.server.autoReady = false;
    },
    (tester, h) async {
      await wait(tester);
      expect(h.status, RealtimeStatus.connecting);
      await wait(tester, const Duration(seconds: 10));
      expect(h.server.links.first.closedByClient, isTrue);
      h.server.autoReady = true;
      await wait(tester, const Duration(seconds: 2));
      expect(h.server.links, hasLength(2));
      expect(h.status, RealtimeStatus.connected);
    },
  );

  realtimeTest(
    'pings every 25 seconds and drops a silent socket',
    configure: (h) => h.server.autoPong = false,
    (tester, h) async {
      await wait(tester);
      final link = h.server.last;

      await wait(tester, const Duration(seconds: 25));
      expect(link.pings, 1);
      link.push('pong');
      await wait(tester, const Duration(seconds: 25));
      expect(link.pings, 2);
      // No frame for over 70 s: considered dead.
      await wait(tester, const Duration(seconds: 50));
      expect(link.closedByClient, isTrue);
      await wait(tester, const Duration(seconds: 2));
      expect(h.server.links, hasLength(2));
      expect(h.events.whereType<Reconnected>(), hasLength(1));
    },
  );

  realtimeTest(
    're-authenticates before the token expires without reconnecting',
    configure: (h) {
      h.server.expiresAt = DateTime.now().add(const Duration(minutes: 5));
    },
    (tester, h) async {
      await wait(tester);
      await wait(tester, const Duration(minutes: 4, seconds: 1));
      expect(h.refresher.calls, 1);
      expect(h.server.last.authTokens, ['access-1', 'fresh-1']);
      expect(h.server.links, hasLength(1));
      expect(h.events.whereType<Reconnected>(), isEmpty);
    },
  );

  realtimeTest(
    'without a session it does not connect',
    configure: (h) {
      h.tokens.accessToken = null;
      h.refresher.sessionOver = true;
    },
    (tester, h) async {
      await wait(tester);
      expect(h.server.links, isEmpty);
      expect(h.status, RealtimeStatus.unavailable);
    },
  );

  realtimeTest('resume reconnects immediately instead of waiting for the backoff', (
    tester,
    h,
  ) async {
    await wait(tester);
    h.server.refuse = true;
    h.server.last.serverClose();
    await wait(tester, const Duration(seconds: 20)); // several failed attempts
    final before = h.server.attempts;
    h.server.refuse = false;
    h.container.read(chatRealtimeProvider.notifier).resume();
    await wait(tester);
    expect(h.server.attempts, before + 1);
    expect(h.status, RealtimeStatus.connected);
  });

  realtimeTest('events are decoded; unknown or malformed frames are ignored', (tester, h) async {
    await wait(tester);
    final link = h.server.last
      ..push('typing', {'x': 1})
      ..message({'broken': true})
      ..message(chatMessageJson(id: 'm-9', body: 'Hi there'))
      ..push('conversation.read', {
        'conversation_id': 'cv-1',
        'user_id': lawyerUserId,
        'last_read_message_id': 'm-9',
      });
    await wait(tester);
    expect(h.events, hasLength(2));
    expect((h.events[0] as MessageCreated).message.body, 'Hi there');
    expect((h.events[1] as ConversationRead).lastReadMessageId, 'm-9');
    expect(link.isOpen, isTrue);
  });

  realtimeTest('closes the socket when the last listener goes away', (tester, h) async {
    await wait(tester);
    final link = h.server.last;
    h.dispose();
    await wait(tester, const Duration(minutes: 1));
    expect(link.closedByClient, isTrue);
    expect(h.server.links, hasLength(1));
  });

  test('the skip-auth flag name is unchanged (used by the upload client)', () {
    expect(AuthInterceptor.skipAuthKey, 'skipAuth');
  });
}

class _ZeroRandom implements Random {
  @override
  double nextDouble() => 0;
  @override
  bool nextBool() => false;
  @override
  int nextInt(int max) => 0;
}

class _MaxRandom implements Random {
  @override
  double nextDouble() => 0.9999;
  @override
  bool nextBool() => true;
  @override
  int nextInt(int max) => max - 1;
}
