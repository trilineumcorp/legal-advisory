import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/auth_state.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/errors/error_messages.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/brand_mark.dart';
import '../application/auth_controller.dart';

/// Shown at launch while a stored session is restored. The router moves on
/// as soon as the auth state is known. If the server cannot be reached, the
/// session is kept and the user can retry.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  ErrorDisplay? _error;
  bool _restoring = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_restore);
  }

  Future<void> _restore() async {
    if (_restoring) return;
    setState(() {
      _restoring = true;
      _error = null;
    });
    try {
      await ref.read(authControllerProvider.notifier).restoreSession();
    } on Object catch (e) {
      // The session may already have been ended by the server (the router
      // has moved on); only an unresolved state needs a retry.
      if (mounted && ref.read(authControllerProvider) is AuthUnknown) {
        setState(() => _error = describeError(e));
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final error = _error;
    return Scaffold(
      backgroundColor: AppColors.navyDeep,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.navy, AppColors.navyDeep],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(Gaps.lg),
            child: Column(
              children: [
                const Spacer(flex: 3),
                const BrandMark(size: 96, onDark: true),
                const SizedBox(height: Gaps.lg),
                Text(
                  AppConstants.appName,
                  style: text.headlineMedium?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: Gaps.sm),
                Text(
                  AppConstants.tagline,
                  textAlign: TextAlign.center,
                  style: text.bodyLarge?.copyWith(color: Colors.white.withValues(alpha: 0.75)),
                ),
                const Spacer(flex: 2),
                SizedBox(
                  height: 140,
                  child: error == null
                      ? const Center(
                          child: SizedBox.square(
                            dimension: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.6,
                              color: AppColors.gold,
                            ),
                          ),
                        )
                      : _RestoreError(error: error, retrying: _restoring, onRetry: _restore),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RestoreError extends StatelessWidget {
  const _RestoreError({required this.error, required this.retrying, required this.onRetry});

  final ErrorDisplay error;
  final bool retrying;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(error.title, style: text.titleMedium?.copyWith(color: Colors.white)),
        const SizedBox(height: Gaps.xs),
        Text(
          error.message,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.8)),
        ),
        const SizedBox(height: Gaps.md),
        OutlinedButton.icon(
          onPressed: retrying ? null : onRetry,
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white54),
            minimumSize: const Size(160, 48),
          ),
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Try again'),
        ),
      ],
    );
  }
}
