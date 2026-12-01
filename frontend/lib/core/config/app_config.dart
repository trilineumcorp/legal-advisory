import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Deployment environment the app was built for.
enum AppEnvironment {
  development,
  staging,
  production;

  static AppEnvironment parse(String value) => AppEnvironment.values.firstWhere(
    (e) => e.name == value,
    orElse: () => throw ArgumentError.value(value, 'APP_ENV', 'unknown environment'),
  );
}

/// Build-time configuration supplied with `--dart-define-from-file`.
///
/// Example: `flutter run --dart-define-from-file=env/dev.json`.
/// Only non-secret values belong here: anything compiled into a mobile app
/// can be extracted from the binary.
class AppConfig {
  const AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    this.connectTimeout = const Duration(seconds: 10),
    this.receiveTimeout = const Duration(seconds: 20),
    this.supportEmail,
    this.supportPhone,
    this.firebaseApiKey,
    this.firebaseProjectId,
    this.firebaseSenderId,
    this.firebaseAndroidAppId,
    this.firebaseIosAppId,
  });

  /// Reads values compiled in via `--dart-define` and validates them.
  factory AppConfig.fromEnvironment() {
    const env = String.fromEnvironment('APP_ENV', defaultValue: 'development');
    const apiBaseUrl = String.fromEnvironment('API_BASE_URL');
    const supportEmail = String.fromEnvironment('SUPPORT_EMAIL');
    const supportPhone = String.fromEnvironment('SUPPORT_PHONE');
    const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
    const firebaseAndroidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
    const firebaseIosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
    return AppConfig.validated(
      environment: AppEnvironment.parse(env),
      apiBaseUrl: apiBaseUrl,
      supportEmail: supportEmail,
      supportPhone: supportPhone,
      firebaseApiKey: firebaseApiKey,
      firebaseProjectId: firebaseProjectId,
      firebaseSenderId: firebaseSenderId,
      firebaseAndroidAppId: firebaseAndroidAppId,
      firebaseIosAppId: firebaseIosAppId,
    );
  }

  /// Builds a config and enforces safety rules (HTTPS outside development).
  factory AppConfig.validated({
    required AppEnvironment environment,
    required String apiBaseUrl,
    String? supportEmail,
    String? supportPhone,
    String? firebaseApiKey,
    String? firebaseProjectId,
    String? firebaseSenderId,
    String? firebaseAndroidAppId,
    String? firebaseIosAppId,
  }) {
    final uri = Uri.tryParse(apiBaseUrl);
    if (apiBaseUrl.isEmpty || uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError.value(
        apiBaseUrl,
        'API_BASE_URL',
        'must be an absolute URL; run with --dart-define-from-file=env/dev.json',
      );
    }
    if (environment != AppEnvironment.development && uri.scheme != 'https') {
      throw ArgumentError.value(apiBaseUrl, 'API_BASE_URL', 'must use https outside development');
    }
    return AppConfig(
      environment: environment,
      apiBaseUrl: apiBaseUrl.endsWith('/')
          ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
          : apiBaseUrl,
      supportEmail: _optional(supportEmail),
      supportPhone: _optional(supportPhone),
      firebaseApiKey: _optional(firebaseApiKey),
      firebaseProjectId: _optional(firebaseProjectId),
      firebaseSenderId: _optional(firebaseSenderId),
      firebaseAndroidAppId: _optional(firebaseAndroidAppId),
      firebaseIosAppId: _optional(firebaseIosAppId),
    );
  }

  static String? _optional(String? v) => (v == null || v.trim().isEmpty) ? null : v.trim();

  final AppEnvironment environment;

  /// Support contact channels; each is hidden in the app when not configured.
  final String? supportEmail;
  final String? supportPhone;

  /// Firebase client identifiers. They name the project and are not secrets;
  /// the service account key stays on the server. Without them the app runs
  /// without push.
  final String? firebaseApiKey;
  final String? firebaseProjectId;
  final String? firebaseSenderId;
  final String? firebaseAndroidAppId;
  final String? firebaseIosAppId;

  /// Base URL without the version prefix, e.g. `https://api.example.com`.
  final String apiBaseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;

  bool get isProduction => environment == AppEnvironment.production;

  /// Versioned API root used by the HTTP client.
  String get apiV1Url => '$apiBaseUrl/api/v1';
}

/// Overridden in `main.dart` with the validated build configuration.
final appConfigProvider = Provider<AppConfig>(
  (ref) => throw UnimplementedError('appConfigProvider must be overridden'),
);
