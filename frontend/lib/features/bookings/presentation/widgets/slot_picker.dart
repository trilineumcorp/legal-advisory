import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../core/format/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/skeleton.dart';
import '../../../../core/widgets/states.dart';
import '../../../auth/application/auth_flow.dart';
import '../../../lawyers/application/lawyer_providers.dart';
import '../../../lawyers/data/lawyer_models.dart';

/// Day strip and slot grid for a lawyer's service. Slots come from the
/// server (rules, holidays, blocks, existing bookings, notice) and are shown
/// in the device's time zone. Shows 14 days at a time.
class SlotPicker extends ConsumerStatefulWidget {
  const SlotPicker({
    super.key,
    required this.lawyerId,
    required this.serviceId,
    required this.selected,
    required this.onSelect,
    this.exclude,
  });

  final String lawyerId;
  final String serviceId;
  final Slot? selected;
  final ValueChanged<Slot> onSelect;

  /// A start time not to offer (the booking's current time when rescheduling).
  final DateTime? exclude;

  @override
  ConsumerState<SlotPicker> createState() => _SlotPickerState();
}

class _SlotPickerState extends ConsumerState<SlotPicker> {
  late DateTime _from = _today();
  DateTime? _day;

  DateTime _today() {
    final now = ref.read(clockProvider)();
    return DateTime(now.year, now.month, now.day);
  }

  AvailabilityKey get _key => (lawyerId: widget.lawyerId, serviceId: widget.serviceId, from: _from);

  void _page(int days) => setState(() {
    _from = _from.add(Duration(days: days));
    _day = null;
  });

  @override
  Widget build(BuildContext context) {
    final availability = ref.watch(availabilityProvider(_key));
    final canGoBack = _from.isAfter(_today());
    return switch (availability) {
      AsyncData(:final value) => _build(context, value, canGoBack),
      AsyncError(:final error) => ErrorState(
        compact: true,
        error: error,
        onRetry: () => ref.invalidate(availabilityProvider(_key)),
      ),
      _ => const _SlotsSkeleton(),
    };
  }

  Widget _build(BuildContext context, LawyerAvailability availability, bool canGoBack) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final byDay = availability.slotsByLocalDay.map(
      (day, slots) => MapEntry(
        day,
        slots
            .where((s) => widget.exclude == null || !s.startAt.isAtSameMomentAs(widget.exclude!))
            .toList(),
      ),
    )..removeWhere((_, slots) => slots.isEmpty);
    final days = byDay.keys.toList();
    final day = _day != null && byDay.containsKey(_day) ? _day! : days.firstOrNull;
    final now = ref.read(clockProvider)();

    final pager = Row(
      children: [
        IconButton(
          tooltip: 'Earlier dates',
          onPressed: canGoBack ? () => _page(-14) : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Text(
            '${Fmt.day(_from)} – ${Fmt.day(_from.add(const Duration(days: 13)))}',
            textAlign: TextAlign.center,
            style: text.titleSmall,
          ),
        ),
        IconButton(
          key: const Key('laterDates'),
          tooltip: 'Later dates',
          onPressed: () => _page(14),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );

    if (day == null) {
      return Column(
        children: [
          pager,
          EmptyState(
            compact: true,
            icon: Icons.event_busy_outlined,
            title: 'No free slots in these dates',
            message: 'Try later dates, or choose another service.',
            action: OutlinedButton(
              onPressed: () => _page(14),
              child: const Text('Show later dates'),
            ),
          ),
        ],
      );
    }
    final slots = byDay[day]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text('1. Select a date', style: text.titleSmall)),
        pager,
        SizedBox(
          height: 96,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(width: Gaps.sm),
            itemBuilder: (context, i) {
              final d = days[i];
              final selected = d == day;
              return _DayChip(
                day: d,
                count: byDay[d]!.length,
                selected: selected,
                label: Fmt.relativeDay(d, now: now),
                onTap: () => setState(() => _day = d),
              );
            },
          ),
        ),
        const SizedBox(height: Gaps.lg),
        Semantics(
          header: true,
          child: Text('2. Select a time on ${Fmt.day(day, now: now)}', style: text.titleSmall),
        ),
        const SizedBox(height: Gaps.xs),
        Text(
          '${slots.length} slot${slots.length == 1 ? '' : 's'} · '
          '${Fmt.duration(availability.durationMinutes)} each',
          style: text.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: Gaps.sm),
        Wrap(
          spacing: Gaps.sm,
          runSpacing: Gaps.sm,
          children: [
            for (final s in slots)
              ChoiceChip(
                key: ValueKey('slot-${s.startAt.toUtc().toIso8601String()}'),
                label: Text(Fmt.time(s.startAt)),
                selected: widget.selected?.startAt.isAtSameMomentAs(s.startAt) ?? false,
                onSelected: (_) => widget.onSelect(s),
                showCheckmark: false,
              ),
          ],
        ),
        const SizedBox(height: Gaps.sm),
        Text(
          'Times are shown in your time zone.',
          style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.day,
    required this.count,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final DateTime day;
  final int count;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    final relative = label == 'Today' || label == 'Tomorrow';
    return Semantics(
      selected: selected,
      button: true,
      label: '${Fmt.day(day)}, $count slots',
      child: Material(
        color: selected ? scheme.primary : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        child: InkWell(
          key: ValueKey('day-${Fmt.isoDate(day)}'),
          borderRadius: BorderRadius.circular(AppTheme.radius),
          onTap: onTap,
          child: SizedBox(
            width: 68,
            child: ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    relative ? label : Fmt.weekday(day),
                    style: text.labelSmall?.copyWith(color: fg),
                  ),
                  Text(Fmt.dayNumber(day), style: text.titleLarge?.copyWith(color: fg)),
                  Text(
                    '$count free',
                    style: text.labelSmall?.copyWith(color: fg.withValues(alpha: 0.8)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SlotsSkeleton extends StatelessWidget {
  const _SlotsSkeleton();

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: Gaps.md),
          Row(
            children: [
              for (var i = 0; i < 4; i++) ...[
                const SkeletonBox(width: 68, height: 76, radius: 14),
                const SizedBox(width: Gaps.sm),
              ],
            ],
          ),
          const SizedBox(height: Gaps.lg),
          Wrap(
            spacing: Gaps.sm,
            runSpacing: Gaps.sm,
            children: [
              for (var i = 0; i < 8; i++) const SkeletonBox(width: 88, height: 36, radius: 10),
            ],
          ),
        ],
      ),
    );
  }
}

/// True when [e] means the chosen slot was taken meanwhile.
bool isSlotTaken(Object e) => e is ApiException && e.code == 'BOOKING_SLOT_UNAVAILABLE';
