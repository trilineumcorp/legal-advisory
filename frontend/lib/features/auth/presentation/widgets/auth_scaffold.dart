import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/brand_mark.dart';

/// Layout shared by the sign-in screens: an optional back button, the brand
/// mark, a title and subtitle, then the form. Scrolls with the keyboard and
/// keeps a readable width on tablets.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.showBrand = true,
    this.footer,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final bool showBrand;

  /// Shown below the form (for example "New here? Create an account").
  final Widget? footer;

  /// App bar leading widget; defaults to a back button when the route can pop.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      appBar: (canPop || leading != null)
          ? AppBar(leading: leading, automaticallyImplyLeading: canPop)
          : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(Gaps.lg, Gaps.md, Gaps.lg, Gaps.lg),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!canPop && leading == null) const SizedBox(height: Gaps.xl),
                    if (showBrand) ...[
                      const Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: BrandMark(size: 52),
                      ),
                      const SizedBox(height: Gaps.lg),
                    ],
                    Semantics(header: true, child: Text(title, style: text.headlineMedium)),
                    if (subtitle != null) ...[
                      const SizedBox(height: Gaps.sm),
                      Text(
                        subtitle!,
                        style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: Gaps.xl),
                    child,
                    if (footer != null) ...[const SizedBox(height: Gaps.lg), footer!],
                  ],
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
