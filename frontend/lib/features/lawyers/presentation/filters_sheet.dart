import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format/formatters.dart';
import '../../../core/reference/india.dart';
import '../../../core/theme/app_theme.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/data/catalog_models.dart';
import '../data/lawyer_filters.dart';

/// Opens the filter sheet; resolves to the new filters, or null if dismissed.
Future<LawyerFilters?> showLawyerFilters(BuildContext context, LawyerFilters current) =>
    showModalBottomSheet<LawyerFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => FiltersSheet(initial: current),
    );

/// Fee steps for the fee filter, in rupees.
const _feeSteps = [0, 500, 1000, 2000, 3000, 5000, 10000, 25000];

/// Search filters. Categories and services come from the server; the
/// server applies every filter.
class FiltersSheet extends ConsumerStatefulWidget {
  const FiltersSheet({super.key, required this.initial});

  final LawyerFilters initial;

  @override
  ConsumerState<FiltersSheet> createState() => _FiltersSheetState();
}

class _FiltersSheetState extends ConsumerState<FiltersSheet> {
  late LawyerFilters _f = widget.initial;
  late final _city = TextEditingController(text: widget.initial.city);

  @override
  void dispose() {
    _city.dispose();
    super.dispose();
  }

  void _set(LawyerFilters Function(LawyerFilters) change) => setState(() => _f = change(_f));

  /// Finds a category (or subcategory) by slug in the loaded tree.
  Category? _category(List<Category> tree, String? slug) {
    if (slug == null) return null;
    for (final c in tree) {
      if (c.slug == slug) return c;
      for (final child in c.children) {
        if (child.slug == slug) return child;
      }
    }
    return null;
  }

  RangeValues get _feeRange {
    int index(int? paise, int fallback) {
      if (paise == null) return fallback;
      final rupees = paise ~/ 100;
      final i = _feeSteps.lastIndexWhere((s) => s <= rupees);
      return i < 0 ? 0 : i;
    }

    return RangeValues(
      index(_f.minFee, 0).toDouble(),
      index(_f.maxFee, _feeSteps.length - 1).toDouble(),
    );
  }

  String _feeLabel(int i) => i == _feeSteps.length - 1
      ? '${Fmt.money(_feeSteps[i] * 100)}+'
      : Fmt.money(_feeSteps[i] * 100);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final categories = ref.watch(categoriesProvider).value ?? const <Category>[];
    final selectedCategory = _category(categories, _f.categorySlug);
    final services = selectedCategory == null
        ? null
        : ref.watch(servicesProvider(selectedCategory.id)).value;
    final fee = _feeRange;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gaps.lg, 0, Gaps.sm, Gaps.sm),
            child: Row(
              children: [
                Expanded(child: Text('Filters', style: text.titleLarge)),
                TextButton(
                  onPressed: () => _set((f) => LawyerFilters(query: f.query, sort: f.sort)),
                  child: const Text('Clear all'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(Gaps.lg, 0, Gaps.lg, Gaps.lg),
              children: [
                const _Section('Sort by'),
                Wrap(
                  spacing: Gaps.sm,
                  runSpacing: Gaps.sm,
                  children: [
                    for (final s in LawyerSort.values)
                      if (s != LawyerSort.relevance || _f.effectiveQuery != null)
                        ChoiceChip(
                          label: Text(s.label),
                          selected: _f.effectiveSort == s,
                          onSelected: (_) => _set((f) => f.copyWith(sort: s)),
                        ),
                  ],
                ),
                if (categories.isNotEmpty) ...[
                  const _Section('Legal category'),
                  DropdownButtonFormField<String?>(
                    key: const Key('categoryFilter'),
                    initialValue: selectedCategory?.slug,
                    isExpanded: true,
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.category_outlined)),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Any category')),
                      for (final c in categories) ...[
                        DropdownMenuItem(value: c.slug, child: Text(c.name)),
                        for (final child in c.children)
                          DropdownMenuItem(value: child.slug, child: Text('   ${child.name}')),
                      ],
                    ],
                    onChanged: (slug) => _set(
                      (f) => f.copyWith(
                        categorySlug: slug,
                        categoryName: _category(categories, slug)?.name,
                        serviceSlug: null,
                        serviceName: null,
                      ),
                    ),
                  ),
                ],
                if (services != null && services.isNotEmpty) ...[
                  const _Section('Service'),
                  Wrap(
                    spacing: Gaps.sm,
                    runSpacing: Gaps.sm,
                    children: [
                      for (final s in services)
                        FilterChip(
                          label: Text(s.name),
                          selected: _f.serviceSlug == s.slug,
                          onSelected: (on) => _set(
                            (f) => f.copyWith(
                              serviceSlug: on ? s.slug : null,
                              serviceName: on ? s.name : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const _Section('Consultation type'),
                Wrap(
                  spacing: Gaps.sm,
                  runSpacing: Gaps.sm,
                  children: [
                    for (final m in ConsultationMode.values)
                      if (m != ConsultationMode.unknown)
                        FilterChip(
                          label: Text(m.label),
                          selected: _f.mode == m,
                          onSelected: (on) => _set((f) => f.copyWith(mode: on ? m : null)),
                        ),
                  ],
                ),
                const _Section('Location'),
                TextField(
                  key: const Key('cityFilter'),
                  controller: _city,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'City',
                    prefixIcon: Icon(Icons.location_city_outlined),
                  ),
                  onChanged: (v) => _f = _f.copyWith(city: v.trim().isEmpty ? null : v.trim()),
                ),
                const SizedBox(height: Gaps.sm + 4),
                DropdownButtonFormField<String?>(
                  initialValue: _f.state,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'State',
                    prefixIcon: Icon(Icons.map_outlined),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Any state')),
                    for (final e in indianStates.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => _set((f) => f.copyWith(state: v)),
                ),
                const _Section('Language'),
                DropdownButtonFormField<String?>(
                  initialValue: _f.language,
                  isExpanded: true,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.translate_rounded)),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Any language')),
                    for (final e in consultationLanguages.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) => _set((f) => f.copyWith(language: v)),
                ),
                const _Section('Experience'),
                Wrap(
                  spacing: Gaps.sm,
                  runSpacing: Gaps.sm,
                  children: [
                    for (final years in [null, 2, 5, 10, 15, 20])
                      ChoiceChip(
                        label: Text(years == null ? 'Any' : '$years+ years'),
                        selected: _f.minExperience == years,
                        onSelected: (_) => _set((f) => f.copyWith(minExperience: years)),
                      ),
                  ],
                ),
                _Section(
                  'Consultation fee',
                  trailing: '${_feeLabel(fee.start.round())} – ${_feeLabel(fee.end.round())}',
                ),
                RangeSlider(
                  values: fee,
                  max: (_feeSteps.length - 1).toDouble(),
                  divisions: _feeSteps.length - 1,
                  labels: RangeLabels(_feeLabel(fee.start.round()), _feeLabel(fee.end.round())),
                  onChanged: (v) => _set(
                    (f) => f.copyWith(
                      minFee: v.start.round() == 0 ? null : _feeSteps[v.start.round()] * 100,
                      maxFee: v.end.round() == _feeSteps.length - 1
                          ? null
                          : _feeSteps[v.end.round()] * 100,
                    ),
                  ),
                ),
                const _Section('Rating'),
                Wrap(
                  spacing: Gaps.sm,
                  runSpacing: Gaps.sm,
                  children: [
                    for (final r in [null, 3.0, 4.0, 4.5])
                      ChoiceChip(
                        label: Text(r == null ? 'Any' : '${Fmt.rating(r)}+ ★'),
                        selected: _f.minRating == r,
                        onSelected: (_) => _set((f) => f.copyWith(minRating: r)),
                      ),
                  ],
                ),
                const _Section('Availability'),
                Wrap(
                  spacing: Gaps.sm,
                  runSpacing: Gaps.sm,
                  children: [
                    ChoiceChip(
                      label: const Text('Any time'),
                      selected: _f.availableWithinDays == null && _f.availableOn == null,
                      onSelected: (_) =>
                          _set((f) => f.copyWith(availableWithinDays: null, availableOn: null)),
                    ),
                    for (final (days, label) in [
                      (1, 'Within 24 hours'),
                      (3, 'Next 3 days'),
                      (7, 'This week'),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _f.availableWithinDays == days,
                        onSelected: (_) =>
                            _set((f) => f.copyWith(availableWithinDays: days, availableOn: null)),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.event_rounded, size: 18),
                      label: Text(
                        _f.availableOn == null ? 'Pick a date' : Fmt.day(_f.availableOn!),
                      ),
                      onPressed: () async {
                        final now = DateTime.now();
                        final picked = await showDatePicker(
                          context: context,
                          firstDate: DateTime(now.year, now.month, now.day),
                          lastDate: now.add(const Duration(days: 60)),
                          initialDate: _f.availableOn ?? now,
                        );
                        if (picked != null) {
                          _set((f) => f.copyWith(availableOn: picked, availableWithinDays: null));
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Gaps.lg, Gaps.sm, Gaps.lg, Gaps.md),
              child: FilledButton(
                key: const Key('applyFilters'),
                onPressed: () => Navigator.of(context).pop(_f),
                child: const Text('Show lawyers'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, {this.trailing});

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: Gaps.lg, bottom: Gaps.sm + 2),
      child: Row(
        children: [
          Expanded(child: Text(title, style: text.titleSmall)),
          if (trailing != null)
            Text(
              trailing!,
              style: text.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
        ],
      ),
    );
  }
}
