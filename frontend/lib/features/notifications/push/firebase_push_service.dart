import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import 'push_service.dart';

/// Runs in a separate isolate when a message arrives in the background. The
/// system tray shows the notification itself, so there is nothing to do; a tap
/// reaches the app through [PushService.openedMessages].
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {}

PushMessage _toPush(RemoteMessage m) =>
    PushMessage(title: m.notification?.title, body: m.notification?.body, data: m.data);

/// Push through Firebase Cloud Messaging.
class FirebasePushService implements PushService {
  FirebasePushService._(this._platform);

  final String _platform;

  FirebaseMessaging get _fm => FirebaseMessaging.instance;

  /// Starts Firebase. Without configuration, or if it fails to start, the app
  /// runs without push rather than failing to open.
  static Future<PushService> initialize(AppConfig config) async {
    final (platform, appId) = switch (defaultTargetPlatform) {
      TargetPlatform.android when !kIsWeb => ('ANDROID', config.firebaseAndroidAppId),
      TargetPlatform.iOS when !kIsWeb => ('IOS', config.firebaseIosAppId),
      _ => ('', null),
    };
    final apiKey = config.firebaseApiKey;
    final senderId = config.firebaseSenderId;
    final projectId = config.firebaseProjectId;
    if (appId == null || apiKey == null || senderId == null || projectId == null) {
      return const NoPushService();
    }
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: apiKey,
          appId: appId,
          messagingSenderId: senderId,
          projectId: projectId,
        ),
      );
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      return FirebasePushService._(platform);
    } on Object catch (e) {
      debugPrint('Push is unavailable: ${e.runtimeType}');
      return const NoPushService();
    }
  }

  @override
  String? get platform => _platform;

  @override
  Future<bool> requestPermission() async {
    final s = await _fm.requestPermission();
    return s.authorizationStatus == AuthorizationStatus.authorized ||
        s.authorizationStatus == AuthorizationStatus.provisional;
  }

  // firebase_messaging 17 deprecates the token calls in favour of register()
  // and onRegistered, which give an installation ID. The server sends to
  // tokens through the HTTP v1 API, so these stay until that is moved and
  // tested on devices together.
  @override
  // ignore: deprecated_member_use
  Future<String?> token() => _fm.getToken();

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _fm.deleteToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenRefreshes => _fm.onTokenRefresh;

  @override
  Stream<PushMessage> get foregroundMessages => FirebaseMessaging.onMessage.map(_toPush);

  @override
  Stream<PushMessage> get openedMessages => FirebaseMessaging.onMessageOpenedApp.map(_toPush);

  @override
  Future<PushMessage?> initialMessage() async {
    final m = await _fm.getInitialMessage();
    return m == null ? null : _toPush(m);
  }
}
