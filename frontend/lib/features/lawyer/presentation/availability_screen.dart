import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_messages.dart';
import '../../../core/format/formatters.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/states.dart';
import '../application/lawyer_providers.dart';
import '../data/lawyer_account_models.dart';
import '../data/lawyer_repository.dart';
import 'widgets/lawyer_ui.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// "HH:MM" every 15 minutes; ends may also be 24:00.
List<String> _times({bool end = false}) => [
  for (var m = end ? 15 : 0; m <= (end ? 24 * 60 : 24 * 60 - 15); m += 15)
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
];

/// Weekly hours, booking rules, exceptions and holidays. Clients only see
/// slots the server computes from these.
class LawyerAvailabilityScreen extends ConsumerStatefulWidget {
  const LawyerAvailabilityScreen({super.key});

  @override
  ConsumerState<LawyerAvailabilityScreen> createState() => _LawyerAvailabilityScreenState();
}

class _LawyerAvailabilityScreenState extends ConsumerState<LawyerAvailabilityScreen> {
  bool _busy = false;

  LawyerRepository get _repo => ref.read(lawyerRepositoryProvider);

  /// Runs a change, reports the outcome and reloads.
  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on Object catch (e) {
      final d = describeError(e);
      messenger.showSnackBar(
        SnackBar(content: Text(d.fieldErrors.values.firstOrNull ?? d.message)),
      );
    } finally {
      ref
        ..invalidate(availabilityConfigProvider)
        ..invalidate(onboardingProvider);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addHours(int weekday) async {
    final range = await showDialog<HoursRange>(
      context: context,
      builder: (_) => _RangeDialog(title: 'Hours on ${_weekdays[weekday - 1]}'),
    );
    if (range == null) return;
    await _run(
      () => _repo.addRule(weekday: weekday, start: range.start, end: range.end),
      'Hours added',
    );
  }

  Future<void> _specialHours() async {
    final date = await _pickDate();
    if (date == null || !mounted) return;
    final range = await showDialog<HoursRange>(
      context: context,
      builder: (_) => _RangeDialog(title: 'Hours on ${Fmt.day(date)}'),
    );
    if (range == null) return;
    await _run(() => _repo.setCustomHours(date, [range]), 'Special hours saved');
  }

  Future<void> _blockDate() async {
    final date = await _pickDate();
    if (date == null) return;
    await _run(() => _repo.blockDate(date), '${Fmt.day(date)} blocked');
  }

  Future<void> _blockTime() async {
    final date = await _pickDate();
    if (date == null || !mounted) return;
    final range = await showDialog<HoursRange>(
      context: context,
      builder: (_) => _RangeDialog(title: 'Block time on ${Fmt.day(date)}'),
    );
    if (range == null) return;
    await _run(
      () => _repo.blockSlot(date: date, start: range.start, end: range.end),
      'Time blocked',
    );
  }

  Future<DateTime?> _pickDate() {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(availabilityConfigProvider);
    final onboarding = ref.watch(onboardingProvider).value;
    final step = onboarding?.stateOf(OnboardingStep.availability);
    final editable = (step?.editable ?? true) && !_busy;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Availability'),
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(availabilityConfigProvider.future),
        child: AsyncView(
          value: config,
          onRetry: () => ref.invalidate(availabilityConfigProvider),
          data: (c) => ListView(
            padding: const EdgeInsets.all(Gaps.md),
            children: [
              ContentWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (onboarding != null)
                      EditLockBanner(state: step, status: onboarding.verificationStatus),
                    Text('Times are in ${c.timezone}.', style: text.bodySmall),
                    const SizedBox(height: Gaps.md),
                    const SectionHeader(title: 'Weekly hours'),
                    Card(
                      key: const Key('weeklyHours'),
                      child: Column(
                        children: [
                          for (var d = 1; d <= 7; d++) ...[
                            if (d > 1) const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                Gaps.md,
                                Gaps.sm,
                                Gaps.xs,
                                Gaps.sm,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 96,
                                    child: Text(
                                      _weekdays[d - 1].substring(0, 3),
                                      style: text.titleSmall,
                                    ),
                                  ),
                                  Expanded(
                                    child: c.rulesOn(d).isEmpty
                                        ? Text(
                                            'Unavailable',
                                            style: text.bodyMedium?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          )
                                        : Wrap(
                                            spacing: Gaps.xs + 2,
                                            runSpacing: Gaps.xs + 2,
                                            children: [
                                              for (final r in c.rulesOn(d))
                                                InputChip(
                                                  key: ValueKey('rule-${r.id}'),
                                                  label: Text('${r.start}–${r.end}'),
                                                  onDeleted: editable
                                                      ? () => _run(
                                                          () => _repo.deleteRule(r.id),
                                                          'Hours removed',
                                                        )
                                                      : null,
                                                ),
                                            ],
                                          ),
                                  ),
                                  IconButton(
                                    key: ValueKey('addHours-$d'),
                                    tooltip: 'Add hours',
                                    icon: const Icon(Icons.add_circle_outline_rounded),
                                    onPressed: editable ? () => _addHours(d) : null,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'Booking rules'),
                    _SettingsCard(
                      config: c,
                      enabled: editable,
                      onSave: (s) => _run(
                        () => _repo.saveAvailabilitySettings(
                          timezone: c.timezone,
                          minNoticeMinutes: s.notice,
                          bookingHorizonDays: s.horizon,
                          bufferMinutes: s.buffer,
                          slotIntervalMinutes: s.interval,
                          observePublicHolidays: s.holidays,
                        ),
                        'Booking rules saved',
                      ),
                    ),
                    const SizedBox(height: Gaps.lg),
                    const SectionHeader(title: 'Exceptions'),
                    Wrap(
                      spacing: Gaps.sm,
                      runSpacing: Gaps.sm,
                      children: [
                        OutlinedButton.icon(
                          key: const Key('blockDate'),
                          onPressed: editable ? _blockDate : null,
                          icon: const Icon(Icons.event_busy_outlined),
                          label: const Text('Block a date'),
                        ),
                        OutlinedButton.icon(
                          onPressed: editable ? _specialHours : null,
                          icon: const Icon(Icons.edit_calendar_outlined),
                          label: const Text('Special hours'),
                        ),
                        OutlinedButton.icon(
                          onPressed: editable ? _blockTime : null,
                          icon: const Icon(Icons.more_time_rounded),
                          label: const Text('Block time'),
                        ),
                      ],
                    ),
                    const SizedBox(height: Gaps.sm),
                    if (c.dates.isEmpty && c.blocks.isEmpty)
                      Text('No exceptions in the next 90 days.', style: text.bodySmall)
                    else
                      Card(
                        child: Column(
                          children: [
                            for (final d in c.dates)
                              ListTile(
                                key: ValueKey('date-${d.date}'),
                                leading: Icon(
                                  d.blocked
                                      ? Icons.event_busy_outlined
                                      : Icons.edit_calendar_outlined,
                                ),
                                title: Text(Fmt.day(DateTime.parse(d.date))),
                                subtitle: Text(
                                  d.blocked
                                      ? 'Blocked${d.reason == null ? '' : ' · ${d.reason}'}'
                                      : d.hours.map((h) => '${h.start}–${h.end}').join(', '),
                                ),
                                trailing: IconButton(
                                  tooltip: 'Remove',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: editable
                                      ? () => _run(() => _repo.clearDate(d.date), 'Date cleared')
                                      : null,
                                ),
                              ),
                            for (final b in c.blocks)
                              ListTile(
                                leading: const Icon(Icons.block_rounded),
                                title: Text(Fmt.day(b.startAt)),
                                subtitle: Text(
                                  '${Fmt.timeRange(b.startAt, b.endAt)}'
                                  '${b.reason == null ? '' : ' · ${b.reason}'}',
                                ),
                                trailing: IconButton(
                                  tooltip: 'Remove',
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: editable
                                      ? () => _run(() => _repo.unblockSlot(b.id), 'Time unblocked')
                                      : null,
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (c.holidays.isNotEmpty) ...[
                      const SizedBox(height: Gaps.lg),
                      const SectionHeader(title: 'Public holidays (unavailable)'),
                      for (final h in c.holidays)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            '${Fmt.day(DateTime.parse(h.date))} · ${h.name}',
                            style: text.bodyMedium,
                          ),
                        ),
                    ],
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

typedef _Settings = ({int notice, int horizon, int buffer, int interval, bool holidays});

class _SettingsCard extends StatefulWidget {
  const _SettingsCard({required this.config, required this.enabled, required this.onSave});

  final AvailabilityConfig config;
  final bool enabled;
  final ValueChanged<_Settings> onSave;

  @override
  State<_SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends State<_SettingsCard> {
  late int _notice = widget.config.minNoticeMinutes;
  late int _horizon = widget.config.bookingHorizonDays;
  late int _buffer = widget.config.bufferMinutes;
  late int _interval = widget.config.slotIntervalMinutes;
  late bool _holidays = widget.config.observePublicHolidays;

  static List<int> _with(List<int> options, int current) =>
      ({...options, current}.toList()..sort());

  Widget _dropdown(
    String label,
    int value,
    List<int> options,
    String Function(int) fmt,
    ValueChanged<int> set,
  ) => DropdownButtonFormField<int>(
    initialValue: value,
    decoration: InputDecoration(labelText: label, isDense: true),
    items: [for (final o in _with(options, value)) DropdownMenuItem(value: o, child: Text(fmt(o)))],
    onChanged: widget.enabled ? (v) => setState(() => set(v!)) : null,
  );

  String _minutes(int m) => m == 0
      ? 'None'
      : m % 1440 == 0
      ? '${m ~/ 1440} day${m == 1440 ? '' : 's'}'
      : m % 60 == 0
      ? '${m ~/ 60} h'
      : '$m min';

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _dropdown(
              'Minimum notice',
              _notice,
              [0, 60, 120, 240, 720, 1440, 2880],
              _minutes,
              (v) => _notice = v,
            ),
            const SizedBox(height: Gaps.md),
            _dropdown(
              'Book up to',
              _horizon,
              [7, 14, 30, 60, 90, 180, 365],
              (d) => '$d days ahead',
              (v) => _horizon = v,
            ),
            const SizedBox(height: Gaps.md),
            _dropdown(
              'Break after each consultation',
              _buffer,
              [0, 5, 10, 15, 30, 60],
              _minutes,
              (v) => _buffer = v,
            ),
            const SizedBox(height: Gaps.md),
            _dropdown('Start times every', _interval, [15, 30, 60], _minutes, (v) => _interval = v),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _holidays,
              title: const Text('Take public holidays off'),
              subtitle: const Text('National holidays and those of your states of practice'),
              onChanged: widget.enabled ? (v) => setState(() => _holidays = v) : null,
            ),
            const SizedBox(height: Gaps.sm),
            OutlinedButton(
              key: const Key('saveRules'),
              onPressed: widget.enabled
                  ? () => widget.onSave((
                      notice: _notice,
                      horizon: _horizon,
                      buffer: _buffer,
                      interval: _interval,
                      holidays: _holidays,
                    ))
                  : null,
              child: const Text('Save booking rules'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Picks a start and end time (15-minute steps).
class _RangeDialog extends StatefulWidget {
  const _RangeDialog({required this.title});

  final String title;

  @override
  State<_RangeDialog> createState() => _RangeDialogState();
}

class _RangeDialogState extends State<_RangeDialog> {
  String _start = '09:00';
  String _end = '13:00';

  @override
  Widget build(BuildContext context) {
    final valid = _start.compareTo(_end) < 0;
    return AlertDialog(
      title: Text(widget.title),
      content: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              key: const Key('rangeStart'),
              initialValue: _start,
              decoration: const InputDecoration(labelText: 'From'),
              items: [for (final t in _times()) DropdownMenuItem(value: t, child: Text(t))],
              onChanged: (v) => setState(() => _start = v!),
            ),
          ),
          const SizedBox(width: Gaps.md),
          Expanded(
            child: DropdownButtonFormField<String>(
              key: const Key('rangeEnd'),
              initialValue: _end,
              decoration: const InputDecoration(labelText: 'To'),
              items: [
                for (final t in _times(end: true)) DropdownMenuItem(value: t, child: Text(t)),
              ],
              onChanged: (v) => setState(() => _end = v!),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('rangeSave'),
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: valid
              ? () => Navigator.pop(context, HoursRange(start: _start, end: _end))
              : null,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
