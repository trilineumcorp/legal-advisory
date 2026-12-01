import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/auth/user_role.dart';
import '../../../core/pagination/paged.dart';
import '../../../core/router/app_router.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/application/auth_controller.dart';
import '../data/notification_models.dart';
import '../data/notifications_repository.dart';
import '../push/push_service.dart';
import 'deep_links.dart';

class InboxNotifier extends PagedNotifier<AppNotification> {
  @override
  Future<Paged<AppNotification>> fetch(String? cursor) =>
      ref.read(notificationsRepositoryProvider).list(cursor: cursor);
}

final inboxProvider = AsyncNotifierProvider.autoDispose<InboxNotifier, PagedState<AppNotification>>(
  InboxNotifier.new,
);

final unreadCountProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(notificationsRepositoryProvider).unreadCount(),
);

final notificationCategoriesProvider = FutureProvider.autoDispose<List<CategoryPreference>>(
  (ref) => ref.watch(notificationsRepositoryProvider).categories(),
);

/// Shows in-app banners for pushes that arrive while the app is open.
final messengerKeyProvider = Provider<GlobalKey<ScaffoldMessengerState>>(
  (ref) => GlobalKey<ScaffoldMessengerState>(),
);

/// Connects the device's push channel to the signed-in session: registers the
/// token, shows foreground messages, and opens the screen a tapped notification
/// refers to. A failure here never gets in the way of using the app.
class PushCoordinator {
  PushCoordinator(this._ref);

  final Ref _ref;
  final _subscriptions = <StreamSubscription<Object?>>[];
  PushService get _push => _ref.read(pushServiceProvider);

  PushMessage? _pending;
  bool _registered = false;

  AppExperience? get _experience => switch (_ref.read(authControllerProvider)) {
    AuthAuthenticated(:final user) => user.experience,
    _ => null,
  };

  void start() {
    final push = _push;
    _subscriptions
      ..add(push.tokenRefreshes.listen(_sendToken))
      ..add(push.foregroundMessages.listen(_onForeground))
      ..add(push.openedMessages.listen(_open));
    unawaited(_openInitial());
    authChanged(_ref.read(authControllerProvider));
  }

  void dispose() {
    for (final s in _subscriptions) {
      unawaited(s.cancel());
    }
  }

  Future<void> _openInitial() async {
    try {
      final m = await _push.initialMessage();
      if (m != null) _open(m);
    } on Object {
      // Launching without the deep link is fine.
    }
  }

  void authChanged(AuthState state) {
    switch (state) {
      case AuthAuthenticated():
        unawaited(_register());
        final pending = _pending;
        if (pending != null) {
          _pending = null;
          _open(pending);
        }
      case AuthUnauthenticated():
        // The server has stopped this device if it heard the sign-out. Deleting
        // the token also covers signing out offline.
        _pending = null;
        if (_registered) {
          _registered = false;
          unawaited(_push.deleteToken().catchError((Object _) {}));
        }
      case AuthUnknown():
        break;
    }
  }

  Future<void> _register() async {
    if (_push.platform == null) return;
    try {
      if (!await _push.requestPermission()) return;
      final token = await _push.token();
      if (token != null) await _sendToken(token);
    } on Object {
      // Tried again at the next launch, sign-in or token refresh.
    }
  }

  Future<void> _sendToken(String token) async {
    final platform = _push.platform;
    if (platform == null || _experience == null) return;
    try {
      final deviceId = await _ref.read(tokenStorageProvider).deviceId();
      if (_experience == null) return; // signed out meanwhile
      await _ref
          .read(notificationsRepositoryProvider)
          .registerDevice(platform: platform, token: token, deviceId: deviceId);
      _registered = true;
    } on Object {
      // Tried again at the next launch, sign-in or token refresh.
    }
  }

  void _refreshInbox() {
    _ref
      ..invalidate(unreadCountProvider)
      ..invalidate(inboxProvider);
  }

  void _onForeground(PushMessage m) {
    _refreshInbox();
    final title = m.title;
    if (title == null) return;
    _ref
        .read(messengerKeyProvider)
        .currentState
        ?.showSnackBar(
          SnackBar(
            key: const Key('pushBanner'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (m.body != null) Text(m.body!),
              ],
            ),
            action: SnackBarAction(label: 'View', onPressed: () => _open(m)),
          ),
        );
  }

  /// Opens what a notification refers to, waiting for sign-in if necessary.
  void _open(PushMessage m) {
    final experience = _experience;
    if (experience == null) {
      _pending = m;
      return;
    }
    final id = m.notificationId;
    if (id != null) {
      unawaited(
        _ref
            .read(notificationsRepositoryProvider)
            .markRead([id])
            .then((_) => _refreshInbox())
            .catchError((Object _) {}),
      );
    }
    final route = routeForNotification(m.type, m.data, experience);
    // After this frame, so the router has handled the sign-in first.
    WidgetsBinding.instance.addPostFrameCallback((_) => _ref.read(appRouterProvider).push(route));
    WidgetsBinding.instance.scheduleFrame();
  }
}

final pushCoordinatorProvider = Provider<PushCoordinator>((ref) {
  final c = PushCoordinator(ref);
  ref
    ..listen(authControllerProvider, (_, next) => c.authChanged(next))
    ..onDispose(c.dispose);
  return c;
});
