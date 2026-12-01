import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/pagination/paged.dart';
import 'core/storage/preferences.dart';
import 'features/notifications/push/firebase_push_service.dart';
import 'features/notifications/push/push_service.dart';

/// Run with an environment file, for example:
///
///   flutter run --dart-define-from-file=env/dev.json
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.fromEnvironment();
  final preferences = await SharedPreferences.getInstance();
  final push = await FirebasePushService.initialize(config);

  runApp(
    ProviderScope(
      // Failures are shown with a "Try again" action instead of being retried
      // silently in the background.
      retry: noRetry,
      overrides: [
        appConfigProvider.overrideWithValue(config),
        sharedPreferencesProvider.overrideWithValue(preferences),
        pushServiceProvider.overrideWithValue(push),
      ],
      child: const LegalAdvisoryApp(),
    ),
  );
}
