import 'package:flutter/material.dart';

import '../errors/error_messages.dart';
import '../theme/app_theme.dart';

/// Tone of a [MessageBanner].
enum BannerTone { error, info, success }

/// An inline message card: errors, notices and confirmations.
class MessageBanner extends StatelessWidget {
  const MessageBanner({
    super.key,
    required this.title,
    required this.message,
    this.tone = BannerTone.error,
    this.action,
    this.onDismiss,
  });

  /// Banner for a failure, with a retry action when retrying may help.
  factory MessageBanner.error(
    ErrorDisplay error, {
    Key? key,
    VoidCallback? onRetry,
    Widget? action,
  }) => MessageBanner(
    key: key,
    title: error.title,
    message: error.message,
    action:
        action ??
        (error.retryable && onRetry != null
            ? TextButton(onPressed: onRetry, child: const Text('Try again'))
            : null),
  );

  final String title;
  final String message;
  final BannerTone tone;
  final Widget? action;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (bg, fg, icon) = switch (tone) {
      BannerTone.error => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        Icons.error_outline_rounded,
      ),
      BannerTone.info => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
        Icons.info_outline_rounded,
      ),
      BannerTone.success => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
        Icons.check_circle_outline_rounded,
      ),
    };
    final text = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(Gaps.md, Gaps.md, Gaps.sm, Gaps.sm),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppTheme.radius)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: fg, size: 22),
            const SizedBox(width: Gaps.md - 4),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: Gaps.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall?.copyWith(color: fg)),
                    const SizedBox(height: 2),
                    Text(message, style: text.bodyMedium?.copyWith(color: fg)),
                    if (action != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButtonTheme(
                          data: TextButtonThemeData(
                            style: TextButton.styleFrom(
                              foregroundColor: fg,
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 36),
                            ),
                          ),
                          child: action!,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (onDismiss != null)
              IconButton(
                onPressed: onDismiss,
                icon: Icon(Icons.close_rounded, color: fg, size: 20),
                tooltip: 'Dismiss',
                visualDensity: VisualDensity.compact,
              ),
          ],
        ),
      ),
    );
  }
}

/// A full-width primary button that shows progress and ignores taps while
/// [loading].
class LoadingButton extends StatelessWidget {
  const LoadingButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton(
      onPressed: loading ? null : onPressed,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: loading
            ? SizedBox.square(
                key: const ValueKey('loading'),
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: scheme.onPrimary),
              )
            : Row(
                key: const ValueKey('label'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label),
                  if (icon != null) ...[const SizedBox(width: Gaps.sm), Icon(icon, size: 20)],
                ],
              ),
      ),
    );
  }
}
