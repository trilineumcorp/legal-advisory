import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/auth/auth_state.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/placeholder_view.dart';
import '../../application/auth_controller.dart';

/// Shown when a step of a verification flow is opened without a flow in
/// progress (for example after the app was restarted) or after the
/// verification expired.
class FlowExpiredView extends ConsumerWidget {
  const FlowExpiredView({super.key, this.restartRoute = AppRoutes.login});

  final String restartRoute;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The flow is cleared on success while the router is leaving this
    // screen; stay blank rather than flash an error.
    if (ref.watch(authControllerProvider) is AuthAuthenticated) return const Scaffold();
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: PlaceholderView(
          icon: Icons.timer_off_outlined,
          title: 'Verification expired',
          message: 'For your security, please verify your mobile number again.',
          action: FilledButton(
            onPressed: () => context.go(restartRoute),
            child: const Text('Start again'),
          ),
        ),
      ),
    );
  }
}
