import 'package:flutter/material.dart';

import '../errors/app_exception.dart';
import '../errors/error_messages.dart';
import '../theme/app_theme.dart';

/// Centered message for empty results, with an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
    this.compact = false,
  });

  final String title;
  final String message;
  final IconData icon;
  final Widget? action;

  /// Smaller layout for use inside a section rather than a whole screen.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final size = compact ? 56.0 : 88.0;
    return Center(
      child: Padding(
        padding: EdgeInsets.all(compact ? Gaps.md : Gaps.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primaryContainer.withValues(alpha: 0.5),
                ),
                child: Icon(icon, size: size * 0.48, color: scheme.primary),
              ),
              SizedBox(height: compact ? Gaps.sm + 4 : Gaps.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: compact ? text.titleMedium : text.titleLarge,
              ),
              const SizedBox(height: Gaps.sm),
              Text(
                message,
                textAlign: TextAlign.center,
                style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (action != null) ...[const SizedBox(height: Gaps.lg), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Centered failure with a retry button.
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry, this.compact = false});

  final Object error;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final display = describeError(error);
    return EmptyState(
      compact: compact,
      icon: AppException.from(error) is NetworkException
          ? Icons.wifi_off_rounded
          : Icons.error_outline_rounded,
      title: display.title,
      message: display.message,
      action: onRetry == null
          ? null
          : OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(160, 48)),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
    );
  }
}

/// Footer of a paginated list: progress, a retry after a failed page, or
/// nothing at the end.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({super.key, required this.loading, this.error, this.onRetry});

  final bool loading;
  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(Gaps.lg),
        child: Center(
          child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.4)),
        ),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Column(
          children: [
            Text(
              describeError(error!).message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Load more'),
            ),
          ],
        ),
      );
    }
    return const SizedBox(height: Gaps.lg);
  }
}

/// Section header with an optional trailing action ("See all").
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Gaps.sm),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleMedium),
            ),
          ),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}
