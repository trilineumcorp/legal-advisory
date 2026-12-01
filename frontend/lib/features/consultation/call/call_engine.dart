import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/consultation_models.dart';
import 'livekit_call_engine.dart';

/// Why a call connection ended.
enum CallDropReason {
  /// This app hung up.
  user,

  /// The room was closed on the server: the consultation is over.
  roomClosed,

  /// The same account joined from another device.
  replaced,

  /// The connection was lost and could not be resumed by the SDK.
  connectionLost,
}

/// What happens to a call while it is connected.
sealed class CallEvent {
  const CallEvent();
}

/// The connection dropped; the SDK is trying to resume it.
class CallReconnecting extends CallEvent {
  const CallReconnecting();
}

/// The connection resumed.
class CallReconnected extends CallEvent {
  const CallReconnected();
}

/// The connection ended.
class CallDropped extends CallEvent {
  const CallDropped(this.reason);

  final CallDropReason reason;
}

/// The other participant arrived or left, or their video changed.
class CallRemoteChanged extends CallEvent {
  const CallRemoteChanged();
}

/// The media connection, behind an interface so the app's call logic can be
/// tested without WebRTC. Production uses LiveKit.
abstract interface class CallEngine {
  Stream<CallEvent> get events;

  /// Connects to the room; throws if it cannot.
  Future<void> connect(LiveKitAccess access);

  /// Turns the microphone on or off; throws if it cannot (permission denied).
  Future<void> setMicEnabled(bool enabled);

  /// Turns the camera on or off; throws if it cannot (permission denied).
  Future<void> setCameraEnabled(bool enabled);

  /// Hangs up. Safe to call at any time, and more than once.
  Future<void> disconnect();

  /// Whether the other participant is connected.
  bool get remotePresent;

  /// The other participant's video, if they are sending any.
  Widget? remoteVideo();

  /// This device's camera, if on.
  Widget? localVideo();

  /// Releases everything. The engine is not used afterwards.
  Future<void> dispose();
}

typedef CallEngineFactory = CallEngine Function();

final callEngineFactoryProvider = Provider<CallEngineFactory>((ref) => LiveKitCallEngine.new);
