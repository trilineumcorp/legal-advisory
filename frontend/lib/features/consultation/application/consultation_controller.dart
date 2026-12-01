import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/pagination/paged.dart';
import '../call/call_engine.dart';
import '../data/consultation_models.dart';
import '../data/consultation_repository.dart';

/// How often the consultation is refreshed while its screen is open, so the
/// join button follows the server's window and status.
const consultationPollInterval = Duration(seconds: 20);

/// A booking's consultation, kept fresh while on screen.
class ConsultationView extends AsyncNotifier<Consultation> {
  ConsultationView(this.bookingId);

  final String bookingId;

  ConsultationRepository get _repo => ref.read(consultationRepositoryProvider);

  @override
  Future<Consultation> build() async {
    final timer = Timer.periodic(consultationPollInterval, (_) => unawaited(refresh()));
    ref.onDispose(timer.cancel);
    return _repo.get(bookingId);
  }

  /// Refreshes quietly: a failed poll keeps what is on screen.
  Future<void> refresh() async {
    try {
      final fresh = await _repo.get(bookingId);
      if (ref.mounted) state = AsyncData(fresh);
    } on Object {
      // Offline: try again at the next poll.
    }
  }

  /// Stores what an API call just returned.
  void show(Consultation c) {
    if (ref.mounted) state = AsyncData(c);
  }
}

final consultationViewProvider = AsyncNotifierProvider.autoDispose
    .family<ConsultationView, Consultation, String>(ConsultationView.new, retry: noRetry);

/// Where a video or audio call is.
enum CallPhase {
  /// Not in a call.
  idle,

  /// Asking for a token and connecting.
  joining,
  connected,

  /// The connection dropped; the SDK is resuming it.
  reconnecting,

  /// The connection was lost; rejoining with a new token, after a delay.
  retrying,

  /// Could not connect after several tries; the user can try again.
  failed,
}

/// Why the last call ended, to explain it on the consultation screen.
enum CallEndNotice { none, left, closed, replaced, windowPassed }

@immutable
class CallState {
  const CallState({
    this.phase = CallPhase.idle,
    this.video = false,
    this.micOn = true,
    this.cameraOn = true,
    this.remotePresent = false,
    this.remoteSeen = false,
    this.mediaProblem = false,
    this.attempt = 0,
    this.error,
    this.notice = CallEndNotice.none,
    this.revision = 0,
  });

  final CallPhase phase;

  /// Whether this consultation sends video.
  final bool video;
  final bool micOn;
  final bool cameraOn;
  final bool remotePresent;

  /// The other participant was here at some point in this call.
  final bool remoteSeen;

  /// The microphone or camera could not be turned on (usually permission).
  final bool mediaProblem;

  /// Reconnection attempts so far.
  final int attempt;
  final String? error;
  final CallEndNotice notice;

  /// Changes whenever the video views need rebuilding.
  final int revision;

  bool get inCall =>
      phase == CallPhase.joining ||
      phase == CallPhase.connected ||
      phase == CallPhase.reconnecting ||
      phase == CallPhase.retrying;

  CallState copyWith({
    CallPhase? phase,
    bool? video,
    bool? micOn,
    bool? cameraOn,
    bool? remotePresent,
    bool? remoteSeen,
    bool? mediaProblem,
    int? attempt,
    String? error,
    CallEndNotice? notice,
    int? revision,
  }) => CallState(
    phase: phase ?? this.phase,
    video: video ?? this.video,
    micOn: micOn ?? this.micOn,
    cameraOn: cameraOn ?? this.cameraOn,
    remotePresent: remotePresent ?? this.remotePresent,
    remoteSeen: remoteSeen ?? this.remoteSeen,
    mediaProblem: mediaProblem ?? this.mediaProblem,
    attempt: attempt ?? this.attempt,
    error: error,
    notice: notice ?? this.notice,
    revision: revision ?? this.revision,
  );
}

/// How many times to try rejoining before asking the user.
const maxCallAttempts = 4;

/// Delay before rejoining attempt [attempt] (1-based): 2, 4, 8 seconds.
Duration callRetryDelay(int attempt) => Duration(seconds: 1 << attempt.clamp(1, 5));

/// One video or audio call. A brief connection loss is resumed by the SDK; a
/// lost connection rejoins with a fresh token, a few times, with increasing
/// delays. The server stays in charge: if the window has closed or the
/// consultation has ended, joining is refused and the call stops.
class CallController extends Notifier<CallState> {
  CallController(this.bookingId);

  final String bookingId;

  CallEngine? _engine;
  StreamSubscription<CallEvent>? _sub;
  Timer? _retry;
  bool _userHungUp = false;

  ConsultationRepository get _repo => ref.read(consultationRepositoryProvider);
  ConsultationView get _view => ref.read(consultationViewProvider(bookingId).notifier);

  CallEngine? get engine => _engine;

  @override
  CallState build() {
    ref.onDispose(() {
      _retry?.cancel();
      unawaited(_sub?.cancel());
      unawaited(_engine?.dispose());
      _engine = null;
    });
    return const CallState();
  }

  /// Joins the call (from the Join button or "Try again").
  Future<void> join() async {
    if (state.inCall) return;
    _userHungUp = false;
    state = CallState(phase: CallPhase.joining, video: state.video);
    await _connect();
  }

  Future<void> _connect() async {
    final ConsultationJoin joined;
    try {
      joined = await _repo.join(bookingId);
    } on Object catch (e) {
      if (!ref.mounted) return;
      final ex = AppException.from(e);
      if (ex is ApiException && ex.status < 500) {
        _refused(ex);
      } else {
        _scheduleRetry(describeError(e).message);
      }
      return;
    }
    if (!ref.mounted || _userHungUp) return;
    _view.show(joined.consultation);
    final access = joined.livekit;
    if (access == null) {
      state = state.copyWith(phase: CallPhase.idle);
      return;
    }
    await _tearDownEngine();
    final engine = ref.read(callEngineFactoryProvider)();
    _engine = engine;
    _sub = engine.events.listen(_onEvent);
    try {
      await engine.connect(access);
    } on Object {
      if (!ref.mounted) return;
      await _tearDownEngine();
      _scheduleRetry('The call could not connect.');
      return;
    }
    if (!ref.mounted || _userHungUp) return;
    state = state.copyWith(
      phase: CallPhase.connected,
      video: access.publishVideo,
      attempt: 0,
      remotePresent: engine.remotePresent,
      remoteSeen: state.remoteSeen || engine.remotePresent,
    );
    await _startMedia(engine, access.publishVideo);
  }

  /// Turns on what the user had on. A denied permission keeps them in the
  /// call: they can still hear and see the other side.
  Future<void> _startMedia(CallEngine engine, bool video) async {
    var problem = false;
    try {
      await engine.setMicEnabled(state.micOn);
    } on Object {
      problem = true;
    }
    if (video) {
      try {
        await engine.setCameraEnabled(state.cameraOn);
      } on Object {
        problem = true;
      }
    }
    if (!ref.mounted) return;
    state = state.copyWith(mediaProblem: problem, revision: state.revision + 1);
  }

  /// The server said no: this is not worth retrying.
  void _refused(ApiException ex) {
    final passed = ex.code == 'CONSULTATION_ENDED';
    state = state.copyWith(
      phase: passed ? CallPhase.idle : CallPhase.failed,
      error: passed ? null : ex.message,
      notice: passed ? CallEndNotice.windowPassed : CallEndNotice.none,
      attempt: 0,
    );
    unawaited(_view.refresh());
  }

  void _scheduleRetry(String message) {
    final attempt = state.attempt + 1;
    if (attempt >= maxCallAttempts) {
      state = state.copyWith(phase: CallPhase.failed, error: message, attempt: 0);
      return;
    }
    state = state.copyWith(phase: CallPhase.retrying, attempt: attempt, error: message);
    _retry?.cancel();
    _retry = Timer(callRetryDelay(attempt), () {
      if (ref.mounted && !_userHungUp) unawaited(_connect());
    });
  }

  void _onEvent(CallEvent e) {
    if (!ref.mounted) return;
    switch (e) {
      case CallReconnecting():
        state = state.copyWith(phase: CallPhase.reconnecting);
      case CallReconnected():
        state = state.copyWith(phase: CallPhase.connected, revision: state.revision + 1);
      case CallRemoteChanged():
        final present = _engine?.remotePresent ?? false;
        state = state.copyWith(
          remotePresent: present,
          remoteSeen: state.remoteSeen || present,
          revision: state.revision + 1,
        );
      case CallDropped(:final reason):
        unawaited(_dropped(reason));
    }
  }

  Future<void> _dropped(CallDropReason reason) async {
    await _tearDownEngine();
    if (!ref.mounted || _userHungUp) return;
    switch (reason) {
      case CallDropReason.user:
        state = state.copyWith(phase: CallPhase.idle, notice: CallEndNotice.left);
      case CallDropReason.roomClosed:
        state = state.copyWith(phase: CallPhase.idle, notice: CallEndNotice.closed);
        unawaited(_view.refresh());
      case CallDropReason.replaced:
        state = state.copyWith(phase: CallPhase.idle, notice: CallEndNotice.replaced);
      case CallDropReason.connectionLost:
        _scheduleRetry('The connection was lost.');
    }
  }

  Future<void> _tearDownEngine() async {
    final engine = _engine;
    _engine = null;
    unawaited(_sub?.cancel()); // takes effect at once
    _sub = null;
    await engine?.dispose();
  }

  Future<void> toggleMic() async {
    final on = !state.micOn;
    try {
      await _engine?.setMicEnabled(on);
      state = state.copyWith(micOn: on, mediaProblem: false);
    } on Object {
      state = state.copyWith(mediaProblem: true);
    }
  }

  Future<void> toggleCamera() async {
    final on = !state.cameraOn;
    try {
      await _engine?.setCameraEnabled(on);
      state = state.copyWith(cameraOn: on, mediaProblem: false, revision: state.revision + 1);
    } on Object {
      state = state.copyWith(mediaProblem: true);
    }
  }

  /// Leaves the call. The participant can rejoin while the window is open.
  Future<void> leave() async {
    _userHungUp = true;
    _retry?.cancel();
    await _tearDownEngine();
    if (!ref.mounted) return;
    state = state.copyWith(phase: CallPhase.idle, notice: CallEndNotice.left);
    unawaited(_view.refresh());
  }

  /// Lawyer: completes the consultation and closes the room for everyone.
  Future<void> end() async {
    final done = await _repo.end(bookingId);
    _userHungUp = true;
    _retry?.cancel();
    await _tearDownEngine();
    if (!ref.mounted) return;
    _view.show(done);
    state = state.copyWith(phase: CallPhase.idle, notice: CallEndNotice.closed);
  }
}

final callControllerProvider = NotifierProvider.autoDispose
    .family<CallController, CallState, String>(CallController.new);
