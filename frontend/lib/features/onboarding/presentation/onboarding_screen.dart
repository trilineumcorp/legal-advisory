import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_mark.dart';
import '../application/onboarding_controller.dart';

class _Page {
  const _Page(this.icon, this.title, this.body);

  final IconData icon;
  final String title;
  final String body;
}

const _pages = [
  _Page(
    Icons.verified_user_outlined,
    'Lawyers you can trust',
    'Every lawyer is verified against their Bar Council enrolment before they can take a '
        'consultation.',
  ),
  _Page(
    Icons.forum_outlined,
    'Advice your way',
    'Book a video, audio or chat consultation at a time that suits you, with the price shown '
        'upfront.',
  ),
  _Page(
    Icons.lock_outline_rounded,
    'Private by design',
    'Your conversations and documents are shared only with your lawyer and stay protected.',
  ),
];

/// First-launch introduction. Shown once per installation.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLast => _page == _pages.length - 1;

  Future<void> _finish(String route) async {
    await ref.read(onboardingSeenProvider.notifier).complete();
    if (mounted) context.go(route);
  }

  void _next() =>
      _controller.nextPage(duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gaps.lg, Gaps.sm, Gaps.sm, 0),
              child: Row(
                children: [
                  const BrandMark(size: 36),
                  const SizedBox(width: Gaps.sm + 4),
                  Text(AppConstants.appName, style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  AnimatedOpacity(
                    opacity: _isLast ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: TextButton(
                      onPressed: _isLast ? null : () => _finish(AppRoutes.login),
                      child: const Text('Skip'),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) => _PageView(page: _pages[i]),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? scheme.primary : scheme.outlineVariant,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gaps.lg, Gaps.xl, Gaps.lg, Gaps.lg),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _isLast
                      ? Column(
                          key: const ValueKey('last'),
                          children: [
                            FilledButton(
                              onPressed: () => _finish(AppRoutes.register),
                              child: const Text('Create an account'),
                            ),
                            const SizedBox(height: Gaps.sm + 4),
                            OutlinedButton(
                              onPressed: () => _finish(AppRoutes.login),
                              child: const Text('I already have an account'),
                            ),
                          ],
                        )
                      : Column(
                          key: const ValueKey('next'),
                          children: [
                            FilledButton(onPressed: _next, child: const Text('Next')),
                            const SizedBox(height: Gaps.sm + 4),
                            // Keeps the layout steady between the two states.
                            const SizedBox(height: 52),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageView extends StatelessWidget {
  const _PageView({required this.page});

  final _Page page;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: Gaps.xl),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 168,
                height: 168,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primaryContainer.withValues(alpha: 0.6),
                ),
                child: Icon(page.icon, size: 76, color: scheme.primary),
              ),
              const SizedBox(height: Gaps.xl + 8),
              Text(page.title, textAlign: TextAlign.center, style: text.headlineSmall),
              const SizedBox(height: Gaps.md - 4),
              Text(
                page.body,
                textAlign: TextAlign.center,
                style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
