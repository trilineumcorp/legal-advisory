import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/formatters.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_theme.dart' show Gaps;
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_flow.dart';
import '../../auth/presentation/widgets/submit_mixin.dart';
import '../../client/client_routes.dart';
import '../../lawyers/application/lawyer_providers.dart';
import '../../lawyers/data/lawyer_models.dart';
import '../../lawyers/presentation/widgets/lawyer_widgets.dart';
import '../../lawyers/presentation/widgets/service_tile.dart';
import '../application/booking_providers.dart';
import '../data/bookings_repository.dart';
import 'widgets/slot_picker.dart';

/// Steps of the booking flow.
enum BookingStep {
  service('Service'),
  time('Date & time'),
  summary('Summary'),
  payment('Payment'),
  done('Done');

  const BookingStep(this.label);

  final String label;
}

/// Progress through the booking flow.
class BookingStepper extends StatelessWidget {
  const BookingStepper(this.current, {super.key});

  final BookingStep current;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    const steps = BookingStep.values;
    return Semantics(
      label: 'Step ${current.index + 1} of ${steps.length}: ${current.label}',
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final step in steps) ...[
              if (step.index > 0)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.only(top: 11),
                    height: 2,
                    color: step.index <= current.index ? scheme.primary : scheme.outlineVariant,
                  ),
                ),
              SizedBox(
                width: 56,
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: step.index <= current.index
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      child: step.index < current.index
                          ? Icon(Icons.check_rounded, size: 14, color: scheme.onPrimary)
                          : Text(
                              '${step.index + 1}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: step.index <= current.index
                                    ? scheme.onPrimary
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      step.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: text.labelSmall?.copyWith(
                        fontWeight: step == current ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Header with the lawyer's name, shared by the flow screens.
class _LawyerHeader extends ConsumerWidget {
  const _LawyerHeader({required this.lawyerId});

  final String lawyerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(lawyerProfileProvider(lawyerId)).value;
    if (profile == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.md),
      child: Row(
        children: [
          LawyerAvatar(name: profile.displayName, seed: profile.id, size: 44),
          const SizedBox(width: Gaps.sm + 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(child: Text(profile.displayName, style: text.titleMedium)),
                    if (profile.verified) ...[
                      const SizedBox(width: 4),
                      const VerifiedBadge(compact: true),
                    ],
                  ],
                ),
                RatingLabel(rating: profile.rating),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Step 1: choose one of the lawyer's services.
class ServicesScreen extends ConsumerWidget {
  const ServicesScreen({super.key, required this.lawyerId});

  final String lawyerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(lawyerServicesProvider(lawyerId));
    return Scaffold(
      appBar: AppBar(title: const Text('Choose a service')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(lawyerServicesProvider(lawyerId).future),
        child: ListView(
          padding: const EdgeInsets.all(Gaps.md),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BookingStepper(BookingStep.service),
                  const SizedBox(height: Gaps.lg),
                  _LawyerHeader(lawyerId: lawyerId),
                  switch (services) {
                    AsyncData(:final value) when value.isEmpty => const EmptyState(
                      icon: Icons.event_busy_outlined,
                      title: 'No services right now',
                      message: 'This lawyer is not offering consultations at the moment.',
                    ),
                    AsyncData(:final value) => Column(
                      children: [
                        for (final s in value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Gaps.sm),
                            child: ServiceTile(
                              service: s,
                              onTap: () => context.push(ClientRoutes.slots(lawyerId, s.id)),
                            ),
                          ),
                        const SizedBox(height: Gaps.sm),
                        Text(
                          'Prices include any fees and taxes. The final amount is confirmed '
                          'when your time is held.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    AsyncError(:final error) => ErrorState(
                      error: error,
                      onRetry: () => ref.invalidate(lawyerServicesProvider(lawyerId)),
                    ),
                    _ => const Skeleton(
                      child: Column(
                        children: [
                          SkeletonCard(lines: 2),
                          SizedBox(height: Gaps.sm),
                          SkeletonCard(lines: 2),
                        ],
                      ),
                    ),
                  },
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Resolves the chosen service from the lawyer's services.
PublicService? _findService(List<PublicService>? services, String id) {
  if (services == null) return null;
  for (final s in services) {
    if (s.id == id) return s;
  }
  return null;
}

/// Step 2: select a date, then a time. Continuing holds the time on the
/// server for 15 minutes; the summary then shows the final amount the server
/// set for that hold.
class SlotsScreen extends ConsumerStatefulWidget {
  const SlotsScreen({super.key, required this.lawyerId, required this.serviceId});

  final String lawyerId;
  final String serviceId;

  @override
  ConsumerState<SlotsScreen> createState() => _SlotsScreenState();
}

class _SlotsScreenState extends ConsumerState<SlotsScreen> with SubmitMixin {
  Slot? _selected;

  /// One idempotency key per chosen time: retrying after a network drop
  /// returns the same hold instead of creating a second one.
  final _keys = <DateTime, String>{};

  Future<void> _hold() async {
    final slot = _selected;
    if (slot == null) return;
    final key = _keys[slot.startAt] ??= 'bk_${newDeviceId()}';
    String? bookingId;
    final ok = await submit(() async {
      final booking = await ref
          .read(bookingsRepositoryProvider)
          .create(lawyerServiceId: widget.serviceId, startAt: slot.startAt, idempotencyKey: key);
      bookingId = booking.id;
    });
    if (!mounted) return;
    if (ok && bookingId != null) {
      invalidateBookingsFromWidget(ref);
      await context.push(ClientRoutes.pay(bookingId!, newHold: true));
      // Back from the summary: the hold was released or paid; show fresh slots.
      if (!mounted) return;
      _keys.remove(slot.startAt);
      ref.invalidate(availabilityProvider);
      setState(() => _selected = null);
    } else if (failureException != null && isSlotTaken(failureException!)) {
      // Someone else took the time meanwhile.
      _keys.remove(slot.startAt);
      ref.invalidate(availabilityProvider);
      setState(() => _selected = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(lawyerServicesProvider(widget.lawyerId));
    final service = _findService(services.value, widget.serviceId);
    final text = Theme.of(context).textTheme;
    final failure = this.failure;
    final now = ref.read(clockProvider)();
    return Scaffold(
      appBar: AppBar(title: const Text('Date & time')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(availabilityProvider);
          setState(() => _selected = null);
        },
        child: ListView(
          padding: const EdgeInsets.all(Gaps.md),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BookingStepper(BookingStep.time),
                  const SizedBox(height: Gaps.lg),
                  _LawyerHeader(lawyerId: widget.lawyerId),
                  if (services.hasError)
                    ErrorState(
                      compact: true,
                      error: services.error!,
                      onRetry: () => ref.invalidate(lawyerServicesProvider(widget.lawyerId)),
                    )
                  else if (services.hasValue && service == null)
                    const EmptyState(
                      compact: true,
                      icon: Icons.event_busy_outlined,
                      title: 'Service unavailable',
                      message: 'This service is no longer offered. Choose another one.',
                    )
                  else ...[
                    if (service != null)
                      Text(
                        '${service.title} · ${service.mode.label} · '
                        '${Fmt.duration(service.durationMinutes)}',
                        style: text.titleSmall,
                      ),
                    const SizedBox(height: Gaps.sm),
                    SlotPicker(
                      lawyerId: widget.lawyerId,
                      serviceId: widget.serviceId,
                      selected: _selected,
                      onSelect: (s) => setState(() {
                        _selected = s;
                        this.failure = null;
                      }),
                    ),
                    if (failure != null) ...[
                      const SizedBox(height: Gaps.md),
                      MessageBanner.error(
                        failure,
                        key: const Key('holdError'),
                        onRetry: _selected == null ? null : _hold,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, Gaps.md),
          child: LoadingButton(
            key: const Key('continueToSummary'),
            loading: submitting,
            onPressed: _selected == null || service == null ? null : _hold,
            label: _selected == null
                ? 'Select a time'
                : 'Continue · ${Fmt.relativeDay(_selected!.startAt, now: now)}, '
                      '${Fmt.time(_selected!.startAt)}',
          ),
        ),
      ),
    );
  }
}
