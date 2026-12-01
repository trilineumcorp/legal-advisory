import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A push notification as the app receives it.
class PushMessage {
  const PushMessage({this.title, this.body, this.data = const {}});

  final String? title;
  final String? body;
  final Map<String, Object?> data;

  String get type => data['type'] is String ? data['type']! as String : '';
  String? get notificationId =>
      data['notification_id'] is String ? data['notification_id'] as String : null;
}

/// The device's push channel. [NoPushService] stands in when Firebase is not
/// configured; the inbox works either way.
abstract class PushService {
  /// `ANDROID` or `IOS`, or null where push is not available.
  String? get platform;

  /// Asks for permission if needed, and returns whether push may be shown.
  Future<bool> requestPermission();

  Future<String?> token();

  /// Invalidates this install's token, so it can receive nothing more.
  Future<void> deleteToken();

  Stream<String> get tokenRefreshes;

  /// Messages received while the app is open. The system shows nothing for these.
  Stream<PushMessage> get foregroundMessages;

  /// Notifications tapped while the app was in the background.
  Stream<PushMessage> get openedMessages;

  /// The notification that launched the app, if any.
  Future<PushMessage?> initialMessage();
}

class NoPushService implements PushService {
  const NoPushService();

  @override
  String? get platform => null;
  @override
  Future<bool> requestPermission() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Future<void> deleteToken() async {}
  @override
  Stream<String> get tokenRefreshes => const Stream.empty();
  @override
  Stream<PushMessage> get foregroundMessages => const Stream.empty();
  @override
  Stream<PushMessage> get openedMessages => const Stream.empty();
  @override
  Future<PushMessage?> initialMessage() async => null;
}

/// Overridden in `main.dart` once Firebase has started.
final pushServiceProvider = Provider<PushService>((ref) => const NoPushService());
