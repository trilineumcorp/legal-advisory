import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/brand_mark.dart';

/// Layout shared by the sign-in screens: an optional back button, the brand
/// mark, a large title and subtitle, then the form on black with white
/// inputs. Scrolls with the keyboard and keeps a readable width on tablets.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.subtitleDetail,
    this.showBrand = true,
    this.centered = false,
    this.footer,
    this.leading,
  });

  final String title;
  final String? subtitle;

  /// Emphasised line under the subtitle, in the accent colour (for example
  /// the number a code was sent to).
  final String? subtitleDetail;
  final Widget child;
  final bool showBrand;

  /// Centres the content vertically when it fits, as on the sign-in screen.
  final bool centered;

  /// Shown below the form (for example "New here? Create an account").
  final Widget? footer;

  /// App bar leading widget; defaults to a back button when the route can pop.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final canPop = Navigator.of(context).canPop();
    final subtitleStyle = text.titleMedium?.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w500,
      color: scheme.onSurfaceVariant,
      height: 1.4,
    );
    return Scaffold(
      appBar: (canPop || leading != null)
          ? AppBar(leading: leading, automaticallyImplyLeading: canPop)
          : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(Gaps.lg - 4, Gaps.md, Gaps.lg - 4, Gaps.lg),
            child: ConstrainedBox(
              // Lets [centered] content sit in the middle of the screen.
              constraints: BoxConstraints(
                minHeight: centered
                    ? (constraints.maxHeight - Gaps.md - Gaps.lg).clamp(0, double.infinity)
                    : 0,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!canPop && leading == null && !centered) const SizedBox(height: Gaps.xl),
                      if (showBrand) ...[
                        const Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: BrandMark(size: 52),
                        ),
                        const SizedBox(height: Gaps.lg),
                      ],
                      Semantics(header: true, child: Text(title, style: text.headlineLarge)),
                      if (subtitle != null) ...[
                        const SizedBox(height: Gaps.md - 4),
                        Text(subtitle!, style: subtitleStyle),
                      ],
                      if (subtitleDetail != null) ...[
                        const SizedBox(height: Gaps.xs),
                        // 19sp bold is large text, so the accent blue meets WCAG AA.
                        Text(
                          subtitleDetail!,
                          style: subtitleStyle?.copyWith(
                            color: AppColors.actionBlue,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      const SizedBox(height: Gaps.xl + Gaps.sm),
                      // White inputs on black, as in the design.
                      Theme(data: AppTheme.lightInputs(theme), child: child),
                      if (footer != null) ...[const SizedBox(height: Gaps.md), footer!],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Question? Action" line under a form.
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.question,
    required this.action,
    required this.onPressed,
  });

  final String question;
  final String action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            question,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        TextButton(onPressed: onPressed, child: Text(action)),
      ],
    );
  }
}
