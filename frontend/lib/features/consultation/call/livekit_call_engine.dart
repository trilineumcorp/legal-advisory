import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import '../data/consultation_models.dart';
import 'call_engine.dart';

/// [CallEngine] on the LiveKit SDK. The app only ever holds a token for one
/// room; the LiveKit API key and secret stay on the server. The SDK resumes
/// brief connection losses itself and reports them as reconnecting.
class LiveKitCallEngine implements CallEngine {
  final _events = StreamController<CallEvent>.broadcast();
  final lk.Room _room = lk.Room(
    roomOptions: const lk.RoomOptions(adaptiveStream: true, dynacast: true),
  );
  lk.EventsListener<lk.RoomEvent>? _listener;

  @override
  Stream<CallEvent> get events => _events.stream;

  void _emit(CallEvent e) {
    if (!_events.isClosed) _events.add(e);
  }

  @override
  Future<void> connect(LiveKitAccess access) async {
    final listener = _listener ??= _room.createListener();
    listener
      ..on<lk.RoomReconnectingEvent>((_) => _emit(const CallReconnecting()))
      ..on<lk.RoomReconnectedEvent>((_) => _emit(const CallReconnected()))
      ..on<lk.RoomDisconnectedEvent>((e) => _emit(CallDropped(_reason(e.reason))))
      ..on<lk.ParticipantConnectedEvent>((_) => _emit(const CallRemoteChanged()))
      ..on<lk.ParticipantDisconnectedEvent>((_) => _emit(const CallRemoteChanged()))
      ..on<lk.TrackSubscribedEvent>((_) => _emit(const CallRemoteChanged()))
      ..on<lk.TrackUnsubscribedEvent>((_) => _emit(const CallRemoteChanged()))
      ..on<lk.TrackMutedEvent>((_) => _emit(const CallRemoteChanged()))
      ..on<lk.TrackUnmutedEvent>((_) => _emit(const CallRemoteChanged()))
      ..on<lk.LocalTrackPublishedEvent>((_) => _emit(const CallRemoteChanged()));
    await _room.connect(access.url, access.token);
  }

  static CallDropReason _reason(lk.DisconnectReason? r) => switch (r) {
    lk.DisconnectReason.clientInitiated => CallDropReason.user,
    lk.DisconnectReason.roomDeleted => CallDropReason.roomClosed,
    lk.DisconnectReason.duplicateIdentity => CallDropReason.replaced,
    _ => CallDropReason.connectionLost,
  };

  @override
  Future<void> setMicEnabled(bool enabled) async {
    await _room.localParticipant?.setMicrophoneEnabled(enabled);
  }

  @override
  Future<void> setCameraEnabled(bool enabled) async {
    await _room.localParticipant?.setCameraEnabled(enabled);
  }

  @override
  Future<void> disconnect() => _room.disconnect();

  @override
  bool get remotePresent => _room.remoteParticipants.isNotEmpty;

  Widget? _render(lk.Participant<lk.TrackPublication>? p, {bool mirror = false}) {
    if (p == null) return null;
    for (final pub in p.videoTrackPublications) {
      final track = pub.track;
      if (track is lk.VideoTrack && !pub.muted) {
        return lk.VideoTrackRenderer(
          track,
          mirrorMode: mirror ? lk.VideoViewMirrorMode.mirror : lk.VideoViewMirrorMode.off,
        );
      }
    }
    return null;
  }

  @override
  Widget? remoteVideo() => _render(_room.remoteParticipants.values.firstOrNull);

  @override
  Widget? localVideo() => _render(_room.localParticipant, mirror: true);

  @override
  Future<void> dispose() async {
    await _listener?.dispose();
    await _room.disconnect();
    await _room.dispose();
    await _events.close();
  }
}
