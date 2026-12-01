import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/application/token_refresher.dart';
import '../auth/auth_state.dart';
import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'auth_interceptor.dart';

/// HTTP transport override. Null in the app (Dio's default); tests install a
/// fake transport here so the real repositories, interceptor and parsing run.
final httpClientAdapterProvider = Provider<HttpClientAdapter?>((ref) => null);

BaseOptions _options(AppConfig config) => BaseOptions(
  baseUrl: config.apiV1Url,
  connectTimeout: config.connectTimeout,
  receiveTimeout: config.receiveTimeout,
  sendTimeout: config.receiveTimeout,
  responseType: ResponseType.json,
  headers: const {'Accept': 'application/json'},
);

void _addLogging(Dio dio) {
  if (kDebugMode) {
    // Log method, URL and status only: headers and bodies can carry tokens,
    // passwords, OTPs and legal information.
    dio.interceptors.add(
      LogInterceptor(
        request: true,
        requestHeader: false,
        requestBody: false,
        responseHeader: false,
        responseBody: false,
        error: true,
        logPrint: (line) => debugPrint('[api] $line'),
      ),
    );
  }
}

/// Builds a [Dio] client for the versioned API with bearer tokens and
/// automatic refresh.
Dio buildApiClient({
  required AppConfig config,
  required TokenStorage tokens,
  required SessionRefresher refresher,
  void Function(SessionEndReason reason)? onSessionEnded,
  HttpClientAdapter? adapter,
}) {
  final options = _options(config);
  final dio = Dio(options);
  // A separate client without the auth interceptor is used for the single
  // retry after a refresh, so a failing retry cannot loop.
  final retryClient = Dio(options);
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
    retryClient.httpClientAdapter = adapter;
  }
  dio.interceptors.add(
    AuthInterceptor(
      tokens: tokens,
      refresher: refresher,
      retryClient: retryClient,
      onSessionEnded: onSessionEnded,
    ),
  );
  _addLogging(dio);
  return dio;
}

/// Builds a client without authentication (token refresh only).
Dio buildPublicApiClient({required AppConfig config, HttpClientAdapter? adapter}) {
  final dio = Dio(_options(config));
  if (adapter != null) dio.httpClientAdapter = adapter;
  _addLogging(dio);
  return dio;
}

/// Client without the auth interceptor.
final publicApiClientProvider = Provider<Dio>((ref) {
  final dio = buildPublicApiClient(
    config: ref.watch(appConfigProvider),
    adapter: ref.watch(httpClientAdapterProvider),
  );
  ref.onDispose(dio.close);
  return dio;
});

/// The client every feature uses.
final apiClientProvider = Provider<Dio>((ref) {
  final dio = buildApiClient(
    config: ref.watch(appConfigProvider),
    tokens: ref.watch(tokenStorageProvider),
    refresher: ref.watch(sessionRefresherProvider),
    onSessionEnded: (reason) => ref.read(authControllerProvider.notifier).sessionEnded(reason),
    adapter: ref.watch(httpClientAdapterProvider),
  );
  ref.onDispose(dio.close);
  return dio;
});
