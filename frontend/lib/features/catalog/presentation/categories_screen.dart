import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/states.dart';
import '../../client/client_routes.dart';
import '../../lawyers/data/lawyer_filters.dart';
import '../application/catalog_providers.dart';
import '../data/catalog_models.dart';
import 'category_visuals.dart';

/// All legal categories, as configured by admins on the server.
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  void _open(BuildContext context, WidgetRef ref, Category c) {
    ref
        .read(searchFiltersProvider.notifier)
        .set(LawyerFilters(categorySlug: c.slug, categoryName: c.name));
    context.go(ClientRoutes.search);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Legal categories')),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(categoriesProvider.future),
        child: switch (categories) {
          AsyncData(:final value) when value.isEmpty => const _Scrollable(
            child: EmptyState(
              icon: Icons.category_outlined,
              title: 'No categories yet',
              message: 'Legal categories will appear here once they are set up.',
            ),
          ),
          AsyncData(:final value) => ListView.separated(
            padding: const EdgeInsets.all(Gaps.md),
            itemCount: value.length,
            separatorBuilder: (_, _) => const SizedBox(height: Gaps.md - 4),
            itemBuilder: (context, i) => ContentWidth(
              child: _CategoryCard(category: value[i], onOpen: (c) => _open(context, ref, c)),
            ),
          ),
          AsyncError(:final error) => _Scrollable(
            child: ErrorState(error: error, onRetry: () => ref.invalidate(categoriesProvider)),
          ),
          _ => const SkeletonList(count: 6, lines: 2),
        },
      ),
    );
  }
}

/// Lets pull-to-refresh work on non-list states.
class _Scrollable extends StatelessWidget {
  const _Scrollable({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(height: c.maxHeight, child: child),
    ),
  );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.onOpen});

  final Category category;
  final ValueChanged<Category> onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      key: ValueKey('category-card-${category.slug}'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => onOpen(category),
            child: Padding(
              padding: const EdgeInsets.all(Gaps.md),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    child: Icon(categoryIcon(category.slug)),
                  ),
                  const SizedBox(width: Gaps.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(category.name, style: text.titleMedium),
                        if (category.description != null && category.description!.isNotEmpty)
                          Text(
                            category.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
          if (category.children.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(Gaps.md, 0, Gaps.md, Gaps.md),
              child: Wrap(
                spacing: Gaps.sm,
                runSpacing: Gaps.sm,
                children: [
                  for (final child in category.children)
                    ActionChip(label: Text(child.name), onPressed: () => onOpen(child)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
