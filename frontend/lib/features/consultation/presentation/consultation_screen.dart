import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_flow.dart';
import '../../catalog/data/catalog_models.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../application/consultation_controller.dart';
import '../data/consultation_models.dart';
import '../data/consultation_repository.dart';
import 'call_view.dart';

/// A booking's consultation, for either party. What can be done comes from
/// the server: who may join, when, and what joining means for this mode.
class ConsultationScreen extends ConsumerStatefulWidget {
  const ConsultationScreen({super.key, required this.bookingId, required this.chatRoute});

  final String bookingId;

  /// The booking's chat in this app's route tree (client or lawyer).
  final String chatRoute;

  @override
  ConsumerState<ConsultationScreen> createState() => _ConsultationScreenState();
}

class _ConsultationScreenState extends ConsumerState<ConsultationScreen> {
  bool _busy = false;

  ConsultationRepository get _repo => ref.read(consultationRepositoryProvider);

  ConsultationView get _view => ref.read(consultationViewProvider(widget.bookingId).notifier);

  CallController get _call => ref.read(callControllerProvider(widget.bookingId).notifier);

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs a consultation API call and shows what it returned.
  Future<T?> _run<T>(Future<T> Function() action) async {
    setState(() => _busy = true);
    try {
      return await action();
    } on Object catch (e) {
      _toast(describeError(e).message);
      await _view.refresh();
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(Consultation c) async {
    switch (c.mode) {
      case ConsultationMode.video || ConsultationMode.audio:
        await _call.join();
      case ConsultationMode.chat:
        final joined = await _run(() => _repo.join(widget.bookingId));
        if (joined == null || !mounted) return;
        _view.show(joined.consultation);
        await context.push(widget.chatRoute);
        final left = await _run(() => _repo.leave(widget.bookingId));
        if (left != null && mounted) _view.show(left);
      default:
        final joined = await _run(() => _repo.join(widget.bookingId));
        if (joined != null && mounted) _view.show(joined.consultation);
    }
  }

  Future<void> _checkOut() async {
    final left = await _run(() => _repo.leave(widget.bookingId));
    if (left != null && mounted) _view.show(left);
  }

  Future<void> _end() async {
    final ok = await _confirm(
      'End this consultation?',
      'It will be marked as completed for both of you.',
      'End consultation',
      const Key('confirmEnd'),
    );
    if (!ok) return;
    final done = await _run(() => _repo.end(widget.bookingId));
    if (done != null && mounted) _view.show(done);
  }

  Future<bool> _confirm(String title, String message, String action, Key key) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay')),
          FilledButton(
            key: key,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final provider = consultationViewProvider(widget.bookingId);
    final value = ref.watch(provider);
    final call = ref.watch(callControllerProvider(widget.bookingId));
    final c = value.value;
    if (c != null && call.inCall) {
      return CallView(
        consultation: c,
        bookingId: widget.bookingId,
        onOpenChat: () => context.push(widget.chatRoute),
        confirm: _confirm,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Consultation')),
      body: switch (value) {
        AsyncValue(value: final c?) => RefreshIndicator(
          onRefresh: _view.refresh,
          child: _Lobby(
            consultation: c,
            call: call,
            busy: _busy,
            now: ref.watch(clockProvider)(),
            onJoin: () => _join(c),
            onCheckOut: _checkOut,
            onEnd: _end,
            onOpenChat: () => context.push(widget.chatRoute),
          ),
        ),
        AsyncError(:final error) => _LobbyError(
          error: error,
          onRetry: () => ref.invalidate(provider),
        ),
        _ => const Skeleton(child: SkeletonCard(lines: 4)),
      },
    );
  }
}

class _LobbyError extends StatelessWidget {
  const _LobbyError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ex = AppException.from(error);
    if (ex is ApiException && ex.code == 'CONSULTATION_NOT_AVAILABLE') {
      return const EmptyState(
        key: Key('consultationNotAvailable'),
        icon: Icons.lock_clock_outlined,
        title: 'Complete payment first',
        message: 'The consultation opens once the booking is paid.',
      );
    }
    if (ex is ApiException && ex.status == 404) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: 'Booking not found',
        message: 'This booking does not exist or is not yours.',
      );
    }
    return ErrorState(error: error, onRetry: onRetry);
  }
}

/// What the status means for this person, right now.
String statusText(Consultation c, DateTime now) {
  switch (c.status) {
    case ConsultationStatus.completed:
      return 'This consultation is complete.';
    case ConsultationStatus.cancelled:
      return 'This consultation was cancelled.';
    case ConsultationStatus.noShow:
      return 'This consultation was marked as missed.';
    default:
  }
  return switch (c.joinBlockedReason) {
    JoinBlocked.notAccepted => 'It opens once the lawyer accepts the booking.',
    JoinBlocked.tooEarly => 'It opens ${Fmt.until(c.opensAt, now: now)}, before the start.',
    JoinBlocked.timePassed => 'The time for this consultation has passed.',
    JoinBlocked.finished => 'This consultation has ended.',
    _ when c.status == ConsultationStatus.started => 'The consultation is under way.',
    _ => 'It is open now. You can wait for the other party inside.',
  };
}

String _joinLabel(Consultation c) {
  final inside = c.me?.inRoom ?? false;
  return switch (c.mode) {
    ConsultationMode.video => inside ? 'Rejoin video call' : 'Join video call',
    ConsultationMode.audio => inside ? 'Rejoin audio call' : 'Join audio call',
    ConsultationMode.chat => 'Open the consultation chat',
    ConsultationMode.inPerson => "I've arrived",
    ConsultationMode.unknown => 'Join consultation',
  };
}

class _Lobby extends StatelessWidget {
  const _Lobby({
    required this.consultation,
    required this.call,
    required this.busy,
    required this.now,
    required this.onJoin,
    required this.onCheckOut,
    required this.onEnd,
    required this.onOpenChat,
  });

  final Consultation consultation;
  final CallState call;
  final bool busy;
  final DateTime now;
  final VoidCallback onJoin;
  final VoidCallback onCheckOut;
  final VoidCallback onEnd;
  final VoidCallback onOpenChat;

  @override
  Widget build(BuildContext context) {
    final c = consultation;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final inPerson = c.mode == ConsultationMode.inPerson;
    final checkedIn = inPerson && (c.me?.inRoom ?? false);
    final minutesLate = now.difference(c.startAt).inMinutes;
    final finished =
        c.status == ConsultationStatus.completed ||
        c.status == ConsultationStatus.cancelled ||
        c.status == ConsultationStatus.noShow;
    return ListView(
      padding: const EdgeInsets.all(Gaps.md),
      children: [
        ContentWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (call.phase == CallPhase.failed) ...[
                MessageBanner(
                  key: const Key('callFailed'),
                  title: 'The call could not connect',
                  message: call.error ?? 'Check your connection and try again.',
                ),
                const SizedBox(height: Gaps.md),
              ],
              if (_noticeText(call.notice, c, now) case final notice?) ...[
                MessageBanner(
                  key: const Key('callNotice'),
                  tone: BannerTone.info,
                  title: 'Call ended',
                  message: notice,
                ),
                const SizedBox(height: Gaps.md),
              ],
              if (c.underReview) ...[
                const MessageBanner(
                  key: Key('underReview'),
                  tone: BannerTone.info,
                  title: 'Attendance is being reviewed',
                  message:
                      'One of you did not join this consultation. Our team will review what '
                      'happened, including any refund.',
                ),
                const SizedBox(height: Gaps.md),
              ],
              Container(
                padding: const EdgeInsets.all(Gaps.lg),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(AppTheme.radius + 6),
                ),
                child: Column(
                  children: [
                    Icon(modeIcon(c.mode), size: 48, color: scheme.primary),
                    const SizedBox(height: Gaps.md),
                    Text(
                      '${c.mode.label} consultation',
                      style: text.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: Gaps.xs),
                    Text(
                      '${Fmt.relativeDay(c.startAt, now: now)} · ${Fmt.timeRange(c.startAt, c.endAt)}',
                      style: text.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: Gaps.sm),
                    Text(
                      statusText(c, now),
                      key: const Key('consultationStatus'),
                      style: text.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    if (c.canJoin && minutesLate >= 2) ...[
                      const SizedBox(height: Gaps.sm),
                      Text(
                        'It started $minutesLate minutes ago and still ends at '
                        '${Fmt.time(c.endAt)}.',
                        key: const Key('lateNotice'),
                        style: text.bodySmall,
                        textAlign: TextAlign.center,
                      ),
                    ],
                    const SizedBox(height: Gaps.lg),
                    if (!finished && !checkedIn)
                      FilledButton.icon(
                        key: const Key('joinConsultation'),
                        onPressed: c.canJoin && !busy ? onJoin : null,
                        icon: Icon(modeIcon(c.mode)),
                        label: Text(_joinLabel(c)),
                      ),
                    if (checkedIn) ...[
                      Text(
                        "You've checked in.",
                        key: const Key('checkedIn'),
                        style: text.titleSmall,
                      ),
                      TextButton(
                        key: const Key('checkOut'),
                        onPressed: busy ? null : onCheckOut,
                        child: const Text("I've left"),
                      ),
                    ],
                    if (c.canEnd) ...[
                      const SizedBox(height: Gaps.sm),
                      OutlinedButton.icon(
                        key: const Key('endConsultation'),
                        onPressed: busy ? null : onEnd,
                        icon: const Icon(Icons.task_alt_rounded),
                        label: const Text('End consultation'),
                      ),
                    ],
                  ],
                ),
              ),
              if (c.location != null) ...[
                const SizedBox(height: Gaps.md),
                _Location(location: c.location!),
              ],
              const SizedBox(height: Gaps.lg),
              const SectionHeader(title: 'Attendance'),
              for (final p in c.participants) _ParticipantTile(participant: p),
              if (!finished && c.mode != ConsultationMode.chat) ...[
                const SizedBox(height: Gaps.sm),
                ListTile(
                  key: const Key('consultationChat'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.forum_outlined),
                  title: const Text('Message the other party'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: onOpenChat,
                ),
              ],
              if (!finished &&
                  (c.mode == ConsultationMode.video || c.mode == ConsultationMode.audio)) ...[
                const SizedBox(height: Gaps.md),
                const SectionHeader(title: 'Before you join'),
                for (final tip in const [
                  (Icons.wifi_rounded, 'Use a stable internet connection.'),
                  (Icons.headset_mic_outlined, 'Find a quiet, private place; headphones help.'),
                  (Icons.lock_outline_rounded, 'Calls are private and are not recorded.'),
                ])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(tip.$1),
                    title: Text(tip.$2),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  String? _noticeText(CallEndNotice notice, Consultation c, DateTime now) => switch (notice) {
    CallEndNotice.none => null,
    CallEndNotice.left =>
      c.canJoin
          ? 'You can rejoin until ${Fmt.time(c.closesAt)}.'
          : 'The consultation can no longer be joined.',
    CallEndNotice.closed => 'The consultation has ended.',
    CallEndNotice.replaced => 'You joined from another device, so this one was disconnected.',
    CallEndNotice.windowPassed => 'The time for this consultation has passed.',
  };
}

class _Location extends StatelessWidget {
  const _Location({required this.location});

  final ConsultationLocation location;

  Future<void> _openMaps(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final p = location.point;
    final query = p != null ? '${p.lat},${p.lng}' : location.address.oneLine;
    final url = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': query});
    try {
      if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
        messenger.showSnackBar(const SnackBar(content: Text('No app can open maps.')));
      }
    } on Object {
      messenger.showSnackBar(const SnackBar(content: Text('No app can open maps.')));
    }
  }

  @override
  Widget build(BuildContext context) => Card(
    key: const Key('consultationLocation'),
    child: ListTile(
      leading: const Icon(Icons.location_on_outlined),
      title: const Text("The lawyer's office"),
      subtitle: Text(location.address.oneLine),
      trailing: IconButton(
        key: const Key('openMaps'),
        tooltip: 'Open in maps',
        icon: const Icon(Icons.map_outlined),
        onPressed: () => unawaited(_openMaps(context)),
      ),
    ),
  );
}

class _ParticipantTile extends StatelessWidget {
  const _ParticipantTile({required this.participant});

  final ConsultationParticipant participant;

  String get _detail {
    final p = participant;
    final minutes = (p.totalSeconds / 60).ceil();
    final parts = <String>[
      if (p.inRoom) 'Here now' else if (p.firstJoinedAt == null) 'Not joined yet' else 'Not here',
      if (p.lateBySeconds >= 60) 'joined ${p.lateBySeconds ~/ 60} min late',
      if (p.leftEarlyBySeconds >= 60) 'left ${p.leftEarlyBySeconds ~/ 60} min early',
      if (p.totalSeconds > 0) '$minutes min in total',
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final p = participant;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      key: ValueKey('participant-${p.role.name}'),
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        p.inRoom ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
        color: p.inRoom ? scheme.tertiary : scheme.onSurfaceVariant,
      ),
      title: Text(p.isMe ? 'You' : p.name),
      subtitle: Text(_detail),
    );
  }
}
