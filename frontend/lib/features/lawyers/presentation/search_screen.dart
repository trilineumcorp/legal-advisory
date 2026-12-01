import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/formatters.dart';
import '../../../core/reference/india.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/paged_list.dart';
import '../../../core/widgets/states.dart';
import '../../client/client_routes.dart';
import '../application/lawyer_providers.dart';
import '../data/lawyer_filters.dart';
import 'filters_sheet.dart';
import 'widgets/lawyer_widgets.dart';

/// Lawyer search: free text, filters and sort, with paginated results.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final _query = TextEditingController(text: ref.read(searchFiltersProvider).query);
  final _focus = FocusNode();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if (ref.read(searchFocusRequestProvider) > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _applyQuery(value));
  }

  void _applyQuery(String value) {
    _debounce?.cancel();
    final filters = ref.read(searchFiltersProvider);
    final q = value.trim().isEmpty ? null : value.trim();
    if (q == filters.query) return;
    // A text search ranks by relevance unless the user chose a sort.
    final keepSort = filters.sort == LawyerSort.relevance && q == null ? null : filters.sort;
    ref.read(searchFiltersProvider.notifier).set(filters.copyWith(query: q, sort: keepSort));
  }

  Future<void> _openFilters() async {
    final next = await showLawyerFilters(context, ref.read(searchFiltersProvider));
    if (next != null) ref.read(searchFiltersProvider.notifier).set(next);
  }

  @override
  Widget build(BuildContext context) {
    // Keep the field in step when filters are set from elsewhere (home, categories).
    ref.listen(searchFiltersProvider, (prev, next) {
      if (next.query != _query.text.trim() && !_focus.hasFocus) {
        _query.text = next.query ?? '';
      }
      if (prev != next && _scroll.hasClients) _scroll.jumpTo(0);
    });
    ref.listen(searchFocusRequestProvider, (_, _) => _focus.requestFocus());

    final filters = ref.watch(searchFiltersProvider);
    final results = ref.watch(lawyerSearchProvider(filters));
    final notifier = ref.read(lawyerSearchProvider(filters).notifier);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: Gaps.md,
        title: TextField(
          key: const Key('searchField'),
          controller: _query,
          focusNode: _focus,
          textInputAction: TextInputAction.search,
          onChanged: _onQueryChanged,
          onSubmitted: _applyQuery,
          decoration: InputDecoration(
            hintText: 'Name, legal issue or city',
            prefixIcon: const Icon(Icons.search_rounded),
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
              borderSide: BorderSide.none,
            ),
            suffixIcon: _query.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _query.clear();
                      _applyQuery('');
                      setState(() {});
                    },
                  ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: Gaps.sm),
            child: Badge(
              isLabelVisible: filters.refinementCount > 0,
              label: Text('${filters.refinementCount}'),
              child: IconButton.filledTonal(
                key: const Key('openFilters'),
                tooltip: 'Filters',
                onPressed: _openFilters,
                icon: const Icon(Icons.tune_rounded),
              ),
            ),
          ),
        ],
      ),
      body: PagedListView(
        controller: _scroll,
        value: results,
        header: _ActiveFilters(filters: filters, onEdit: _openFilters),
        onRefresh: () => ref.refresh(lawyerSearchProvider(filters).future),
        onLoadMore: notifier.loadMore,
        onRetryLoadMore: notifier.retryLoadMore,
        itemBuilder: (context, lawyer) =>
            LawyerCard(lawyer: lawyer, onTap: () => context.push(ClientRoutes.lawyer(lawyer.id))),
        empty: EmptyState(
          icon: Icons.person_search_outlined,
          title: filters.isEmpty ? 'No lawyers available yet' : 'No lawyers match',
          message: filters.isEmpty
              ? 'Verified lawyers will appear here as they join.'
              : 'Try removing a filter or searching for something broader.',
          action: filters.isEmpty
              ? null
              : OutlinedButton(
                  onPressed: () {
                    _query.clear();
                    ref.read(searchFiltersProvider.notifier).set(const LawyerFilters());
                  },
                  child: const Text('Clear search'),
                ),
        ),
      ),
      backgroundColor: scheme.surface,
    );
  }
}

/// Chips for the applied filters; tapping one removes it.
class _ActiveFilters extends ConsumerWidget {
  const _ActiveFilters({required this.filters, required this.onEdit});

  final LawyerFilters filters;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void update(LawyerFilters Function(LawyerFilters) f) =>
        ref.read(searchFiltersProvider.notifier).update(f);
    final chips = <(String, VoidCallback)>[
      if (filters.categoryName != null)
        (
          filters.categoryName!,
          () => update(
            (f) => f.copyWith(
              categorySlug: null,
              categoryName: null,
              serviceSlug: null,
              serviceName: null,
            ),
          ),
        ),
      if (filters.serviceName != null)
        (
          filters.serviceName!,
          () => update((f) => f.copyWith(serviceSlug: null, serviceName: null)),
        ),
      if (filters.mode != null) (filters.mode!.label, () => update((f) => f.copyWith(mode: null))),
      if (filters.city != null) (filters.city!, () => update((f) => f.copyWith(city: null))),
      if (filters.state != null)
        (stateName(filters.state), () => update((f) => f.copyWith(state: null))),
      if (filters.language != null)
        (languageName(filters.language!), () => update((f) => f.copyWith(language: null))),
      if (filters.minExperience != null)
        ('${filters.minExperience}+ years', () => update((f) => f.copyWith(minExperience: null))),
      if (filters.minFee != null || filters.maxFee != null)
        (
          [
            if (filters.minFee != null) 'from ${Fmt.money(filters.minFee!)}',
            if (filters.maxFee != null) 'up to ${Fmt.money(filters.maxFee!)}',
          ].join(' '),
          () => update((f) => f.copyWith(minFee: null, maxFee: null)),
        ),
      if (filters.minRating != null)
        ('${Fmt.rating(filters.minRating!)}+ ★', () => update((f) => f.copyWith(minRating: null))),
      if (filters.availableOn != null)
        (
          'Free on ${Fmt.day(filters.availableOn!)}',
          () => update((f) => f.copyWith(availableOn: null)),
        ),
      if (filters.availableWithinDays != null)
        (
          filters.availableWithinDays == 1
              ? 'Free within 24 hours'
              : 'Free in ${filters.availableWithinDays} days',
          () => update((f) => f.copyWith(availableWithinDays: null)),
        ),
    ];
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.sm, Gaps.md, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (chips.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (label, remove) in chips)
                    Padding(
                      padding: const EdgeInsets.only(right: Gaps.sm),
                      child: InputChip(
                        label: Text(label),
                        onDeleted: remove,
                        deleteButtonTooltipMessage: 'Remove filter',
                      ),
                    ),
                ],
              ),
            ),
          Row(
            children: [
              Text(
                'Sorted by ${filters.effectiveSort.label.toLowerCase()}',
                style: text.labelMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.swap_vert_rounded, size: 18),
                label: const Text('Sort & filter'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
