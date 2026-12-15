import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/app.dart';
import 'package:legal_advisory/core/config/app_config.dart';
import 'package:legal_advisory/core/network/api_client.dart';
import 'package:legal_advisory/core/pagination/paged.dart';
import 'package:legal_advisory/core/storage/preferences.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/chat/realtime/chat_realtime.dart';
import 'package:legal_advisory/features/onboarding/application/onboarding_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_api.dart';

final testConfig = AppConfig.validated(
  environment: AppEnvironment.development,
  apiBaseUrl: 'http://localhost:8080',
);

/// Overrides that run the real app against [api].
Future<List<Override>> testOverrides(
  FakeApi api, {
  TokenStorage? tokens,
  bool onboardingSeen = true,
  AppConfig? config,
  SocketConnector? sockets,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return [
    // Most tests start past the introduction, as if seen earlier this launch.
    if (onboardingSeen) onboardingSeenProvider.overrideWith(_SeenOnboarding.new),
    appConfigProvider.overrideWithValue(config ?? testConfig),
    tokenStorageProvider.overrideWithValue(tokens ?? InMemoryTokenStorage()),
    httpClientAdapterProvider.overrideWithValue(api),
    sharedPreferencesProvider.overrideWithValue(prefs),
    // No real sockets in tests: chat tests pass a FakeSocketServer; others
    // get a connection that never opens.
    socketConnectorProvider.overrideWithValue(sockets ?? (_) => Completer<SocketLink>().future),
  ];
}

class _SeenOnboarding extends OnboardingController {
  @override
  bool build() => true;
}

/// A plain client on [api] for repository tests.
Dio testDio(FakeApi api, {String baseUrl = 'http://localhost:8080/api/v1'}) =>
    Dio(BaseOptions(baseUrl: baseUrl))..httpClientAdapter = api;

/// A container like the app's: no automatic retries.
ProviderContainer testContainer(List<Override> overrides) =>
    ProviderContainer(overrides: overrides, retry: noRetry);

/// Pumps the whole app (router, screens, repositories) against [api].
Future<ProviderContainer> pumpApp(
  WidgetTester tester,
  FakeApi api, {
  TokenStorage? tokens,
  bool onboardingSeen = true,
  List<Override> extra = const [],
  AppConfig? config,
  SocketConnector? sockets,
}) async {
  final container = testContainer([
    ...await testOverrides(
      api,
      tokens: tokens,
      onboardingSeen: onboardingSeen,
      config: config,
      sockets: sockets,
    ),
    ...extra,
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const LegalAdvisoryApp()),
  );
  await tester.pumpAndSettle();
  return container;
}
