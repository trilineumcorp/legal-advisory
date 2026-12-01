import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart' show Gaps;
import '../../auth/application/auth_flow.dart';
import '../application/consultation_controller.dart';
import '../data/consultation_models.dart';

/// The call itself: the other party, this device's camera, connection state
/// and controls.
class CallView extends ConsumerWidget {
  const CallView({
    super.key,
    required this.consultation,
    required this.bookingId,
    required this.onOpenChat,
    required this.confirm,
  });

  final Consultation consultation;
  final String bookingId;
  final VoidCallback onOpenChat;
  final Future<bool> Function(String title, String message, String action, Key key) confirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = callControllerProvider(bookingId);
    final call = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final now = ref.watch(clockProvider)();
    final c = consultation;
    final otherName = c.other?.name ?? 'The other party';
    final remote = controller.engine?.remoteVideo();
    final local = call.video && call.cameraOn ? controller.engine?.localVideo() : null;
    final text = Theme.of(context).textTheme;
    const onDark = Colors.white;

    Future<void> leave() async {
      final early = now.isBefore(c.endAt);
      if (early &&
          !await confirm(
            'Leave the call?',
            'The consultation is still running. You can rejoin until ${Fmt.time(c.closesAt)}.',
            'Leave',
            const Key('confirmLeave'),
          )) {
        return;
      }
      await controller.leave();
    }

    Future<void> end() async {
      if (!await confirm(
        'End this consultation?',
        'The call closes for both of you, and it is marked as completed.',
        'End consultation',
        const Key('confirmEnd'),
      )) {
        return;
      }
      try {
        await controller.end();
      } on Object catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(describeError(e).message)));
        }
      }
    }

    final String? banner = switch (call.phase) {
      CallPhase.joining => 'Connecting…',
      CallPhase.reconnecting => 'Connection lost. Reconnecting…',
      CallPhase.retrying => 'Connection lost. Trying again (${call.attempt})…',
      _ => null,
    };
    final minutesLeft = c.endAt.difference(now).inMinutes;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF101418),
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child:
                    remote ??
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.all(Gaps.lg),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircleAvatar(
                              radius: 44,
                              child: Icon(Icons.person_rounded, size: 44),
                            ),
                            const SizedBox(height: Gaps.md),
                            Text(
                              otherName,
                              style: text.titleLarge?.copyWith(color: onDark),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: Gaps.xs),
                            if (call.phase == CallPhase.connected ||
                                call.phase == CallPhase.reconnecting)
                              Text(
                                call.remotePresent
                                    ? (call.video ? 'Camera off' : 'On the call')
                                    : call.remoteSeen
                                    ? '$otherName left. They can rejoin until '
                                          '${Fmt.time(c.closesAt)}.'
                                    : 'Waiting for $otherName to join…',
                                key: Key(
                                  call.remotePresent
                                      ? 'otherHere'
                                      : call.remoteSeen
                                      ? 'otherLeft'
                                      : 'waitingForOther',
                                ),
                                style: text.bodyMedium?.copyWith(color: Colors.white70),
                                textAlign: TextAlign.center,
                              ),
                          ],
                        ),
                      ),
                    ),
              ),
              if (local != null)
                Positioned(
                  right: Gaps.md,
                  top: Gaps.md,
                  width: 110,
                  height: 150,
                  child: ClipRRect(borderRadius: BorderRadius.circular(12), child: local),
                ),
              Positioned(
                left: Gaps.md,
                right: Gaps.md,
                top: Gaps.md,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (banner != null) _Pill(key: const Key('callBanner'), text: banner),
                    if (call.mediaProblem)
                      const _Pill(
                        key: Key('mediaProblem'),
                        text:
                            'The microphone or camera is not available. Check the app permissions '
                            'in Settings.',
                      ),
                    if (now.isAfter(c.startAt) && minutesLeft >= 0 && minutesLeft < 5)
                      _Pill(key: const Key('endingSoon'), text: 'Ends in ${minutesLeft + 1} min'),
                    if (!now.isBefore(c.endAt))
                      _Pill(
                        key: const Key('overTime'),
                        text: 'Past the scheduled end. Closes at ${Fmt.time(c.closesAt)}.',
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: Gaps.lg,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: Gaps.md,
                  runSpacing: Gaps.sm,
                  children: [
                    _Control(
                      key: const Key('toggleMic'),
                      icon: call.micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
                      label: call.micOn ? 'Mute' : 'Unmute',
                      onTap: controller.toggleMic,
                    ),
                    if (call.video)
                      _Control(
                        key: const Key('toggleCamera'),
                        icon: call.cameraOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
                        label: call.cameraOn ? 'Camera off' : 'Camera on',
                        onTap: controller.toggleCamera,
                      ),
                    _Control(
                      key: const Key('openChat'),
                      icon: Icons.forum_outlined,
                      label: 'Chat',
                      onTap: onOpenChat,
                    ),
                    if (c.canEnd)
                      _Control(
                        key: const Key('endConsultation'),
                        icon: Icons.task_alt_rounded,
                        label: 'End',
                        onTap: end,
                      ),
                    _Control(
                      key: const Key('leaveCall'),
                      icon: Icons.call_end_rounded,
                      label: 'Leave',
                      color: Theme.of(context).colorScheme.error,
                      onTap: leave,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: Gaps.xs),
    constraints: const BoxConstraints(maxWidth: 240),
    padding: const EdgeInsets.symmetric(horizontal: Gaps.sm + 2, vertical: Gaps.xs + 2),
    decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
    child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white)),
  );
}

class _Control extends StatelessWidget {
  const _Control({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton.filled(
        style: IconButton.styleFrom(
          backgroundColor: color ?? Colors.white24,
          foregroundColor: Colors.white,
          minimumSize: const Size.square(56),
        ),
        tooltip: label,
        icon: Icon(icon),
        onPressed: onTap,
      ),
      const SizedBox(height: 4),
      Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.white)),
    ],
  );
}
