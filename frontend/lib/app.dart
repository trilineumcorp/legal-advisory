import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/app_config.dart';
import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/application/auth_controller.dart';
import 'features/notifications/application/notification_providers.dart';

/// Root widget.
class LegalAdvisoryApp extends ConsumerStatefulWidget {
  const LegalAdvisoryApp({super.key});

  @override
  ConsumerState<LegalAdvisoryApp> createState() => _LegalAdvisoryAppState();
}

class _LegalAdvisoryAppState extends ConsumerState<LegalAdvisoryApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back in the foreground: re-check the session with the server, so an
    // expired, revoked or suspended session signs out promptly.
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(authControllerProvider.notifier).refreshUser(),
    );
    ref.read(pushCoordinatorProvider).start();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: !config.isProduction,
      scaffoldMessengerKey: ref.watch(messengerKeyProvider),
      // One look everywhere: black with a blue accent, whatever the system mode.
      theme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: ref.watch(appRouterProvider),
      // Light status-bar icons on screens without an app bar.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemBars,
        child: child ?? const SizedBox.shrink(),
      ),
    );
  }
}
