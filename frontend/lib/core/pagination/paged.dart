import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/app_exception.dart';
import '../network/envelope.dart';

/// Riverpod retry policy: never retry automatically. Screens show failures
/// with an explicit "Try again".
Duration? noRetry(int retryCount, Object error) => null;

/// One page from a cursor-paginated endpoint (`{items, next_cursor}`).
class Paged<T> {
  const Paged(this.items, this.nextCursor);

  /// Parses the `data` of a page envelope with [item] for each element.
  factory Paged.fromBody(Object? body, T Function(Map<String, dynamic>) item) {
    final data = unwrapObject(body);
    final raw = data['items'];
    if (raw is! List) throw const UnexpectedException();
    return Paged([
      for (final e in raw)
        if (e is Map<String, dynamic>) item(e),
    ], data['next_cursor'] as String?);
  }

  final List<T> items;
  final String? nextCursor;
}

/// Accumulated pages of a list.
class PagedState<T> {
  const PagedState({
    required this.items,
    required this.nextCursor,
    this.loadingMore = false,
    this.loadMoreError,
  });

  final List<T> items;
  final String? nextCursor;
  final bool loadingMore;

  /// Failure of the last "load more" (the loaded items stay visible).
  final Object? loadMoreError;

  bool get hasMore => nextCursor != null;
  bool get isEmpty => items.isEmpty;

  PagedState<T> copyWith({bool? loadingMore, Object? loadMoreError}) => PagedState(
    items: items,
    nextCursor: nextCursor,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreError: loadMoreError,
  );
}

/// Base for cursor-paginated lists: the first page loads in [build]; screens
/// call [loadMore] near the end of the list and refresh with
/// `ref.refresh(provider.future)`.
abstract class PagedNotifier<T> extends AsyncNotifier<PagedState<T>> {
  /// Loads the page after [cursor] (null for the first page).
  Future<Paged<T>> fetch(String? cursor);

  @override
  Future<PagedState<T>> build() async {
    final page = await fetch(null);
    return PagedState(items: page.items, nextCursor: page.nextCursor);
  }

  /// Appends the next page. Safe to call repeatedly: it does nothing while a
  /// page is loading, after a failure (until [retryLoadMore]) or at the end.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        !current.hasMore ||
        current.loadingMore ||
        current.loadMoreError != null ||
        state.isLoading) {
      return;
    }
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await fetch(current.nextCursor);
      if (!ref.mounted) return;
      state = AsyncData(
        PagedState(items: [...current.items, ...page.items], nextCursor: page.nextCursor),
      );
    } on Object catch (e) {
      if (!ref.mounted) return;
      state = AsyncData(current.copyWith(loadingMore: false, loadMoreError: e));
    }
  }

  /// Retries a failed [loadMore].
  Future<void> retryLoadMore() async {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(loadingMore: false));
    await loadMore();
  }
}
