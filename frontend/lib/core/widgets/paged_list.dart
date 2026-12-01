import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pagination/paged.dart';
import '../theme/app_theme.dart';
import 'responsive.dart';
import 'skeleton.dart';
import 'states.dart';

/// A cursor-paginated list with pull-to-refresh, infinite scroll, loading
/// skeletons, and empty and error states. On wide screens items flow into
/// columns.
class PagedListView<T> extends StatelessWidget {
  const PagedListView({
    super.key,
    required this.value,
    required this.itemBuilder,
    required this.onRefresh,
    required this.onLoadMore,
    required this.onRetryLoadMore,
    required this.empty,
    this.header,
    this.padding = const EdgeInsets.all(Gaps.md),
    this.skeleton,
    this.gridOnWide = true,
    this.controller,
  });

  final AsyncValue<PagedState<T>> value;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Future<void> Function() onRefresh;
  final VoidCallback onLoadMore;
  final VoidCallback onRetryLoadMore;

  /// Shown when the first page has no items.
  final Widget empty;

  /// Scrolls with the list, above the items (for example active filters).
  final Widget? header;
  final EdgeInsets padding;
  final Widget? skeleton;
  final bool gridOnWide;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = gridOnWide ? Breakpoints.columns(constraints.maxWidth) : 1;
        return RefreshIndicator(
          onRefresh: onRefresh,
          child: CustomScrollView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (header != null) SliverToBoxAdapter(child: header),
              ..._body(context, columns),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, int columns) {
    // Keep showing loaded items while refreshing.
    final data = value.value;
    if (data == null) {
      if (value.hasError) {
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ErrorState(error: value.error!, onRetry: onRefresh),
          ),
        ];
      }
      // The skeleton is itself a scroll view, so it must not be measured
      // for an intrinsic height (hasScrollBody: true).
      return [SliverFillRemaining(child: skeleton ?? SkeletonList(padding: padding))];
    }
    if (data.isEmpty) {
      return [SliverFillRemaining(hasScrollBody: false, child: empty)];
    }
    final rows = (data.items.length / columns).ceil();
    return [
      SliverPadding(
        padding: padding.copyWith(bottom: 0),
        sliver: SliverList.separated(
          itemCount: rows,
          separatorBuilder: (_, _) => const SizedBox(height: Gaps.md - 4),
          itemBuilder: (context, row) {
            // Ask for the next page when the last rows are built.
            if (row >= rows - 2 &&
                data.hasMore &&
                !data.loadingMore &&
                data.loadMoreError == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) => onLoadMore());
            }
            if (columns == 1) return itemBuilder(context, data.items[row]);
            final start = row * columns;
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < columns; i++) ...[
                    if (i > 0) const SizedBox(width: Gaps.md - 4),
                    Expanded(
                      child: start + i < data.items.length
                          ? itemBuilder(context, data.items[start + i])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
      SliverToBoxAdapter(
        child: LoadMoreFooter(
          loading: data.loadingMore,
          error: data.loadMoreError,
          onRetry: onRetryLoadMore,
        ),
      ),
    ];
  }
}
