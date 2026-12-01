import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Shared preferences, loaded in `main.dart` before the app starts.
///
/// Only non-sensitive values belong here (for example whether onboarding
/// was shown). Tokens live in secure storage ([TokenStorage]).
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);
