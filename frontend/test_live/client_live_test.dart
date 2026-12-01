// Live check of the client app's data layer against a running development
// API: every read the client screens make is parsed with the app's own
// models, so a mismatch with the backend shows up here.
//
//   LA_API_LOG=/path/to/api.log flutter test test_live/client_live_test.dart
@Tags(['live'])
library;

import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/config/app_config.dart';
import 'package:legal_advisory/core/errors/app_exception.dart';
import 'package:legal_advisory/core/pagination/paged.dart';
import 'package:legal_advisory/core/storage/token_storage.dart';
import 'package:legal_advisory/features/auth/application/auth_controller.dart';
import 'package:legal_advisory/features/auth/application/auth_flow.dart';
import 'package:legal_advisory/features/auth/data/auth_models.dart';
import 'package:legal_advisory/features/bookings/data/booking_models.dart';
import 'package:legal_advisory/features/bookings/data/bookings_repository.dart';
import 'package:legal_advisory/features/catalog/data/catalog_repository.dart';
import 'package:legal_advisory/features/lawyers/data/lawyer_filters.dart';
import 'package:legal_advisory/features/lawyers/data/lawyers_repository.dart';
import 'package:legal_advisory/features/profile/data/profile_models.dart';
import 'package:legal_advisory/features/profile/data/profile_repository.dart';

final _log = Platform.environment['LA_API_LOG'];

Future<String> _codeFor(String phone, String purpose) async {
  final masked = RegExp(
    'phone=${RegExp.escape(phone.substring(0, 3))}\\*+${phone.substring(phone.length - 4)} ',
  );
  for (var i = 0; i < 50; i++) {
    for (final line in File(_log!).readAsLinesSync().reversed) {
      if (line.contains('purpose=$purpose') && masked.hasMatch(line)) {
        return RegExp(r'dev_otp_code=(\d{6})').firstMatch(line)!.group(1)!;
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw StateError('no code logged');
}

void main() {
  test(
    'client reads and account settings parse against the real API',
    () async {
      final c = ProviderContainer(
        retry: noRetry,
        overrides: [
          appConfigProvider.overrideWithValue(
            AppConfig.validated(
              environment: AppEnvironment.development,
              apiBaseUrl: 'http://localhost:8080',
            ),
          ),
          tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
        ],
      );
      addTearDown(c.dispose);

      // Sign up a client.
      final phone = '+9196${List.generate(8, (_) => Random().nextInt(10)).join()}';
      final flows = c.read(authFlowProvider.notifier);
      await flows.start(purpose: OtpPurpose.register, phone: phone);
      await flows.verify(await _codeFor(phone, 'REGISTER'));
      await c
          .read(authControllerProvider.notifier)
          .register(
            type: AccountType.client,
            verificationToken: flows.token!,
            details: const RegistrationDetails(
              fullName: 'Live Client Screens',
              password: 'Lantern meadow river 51',
              termsVersion: '2026-10',
            ),
          );

      // Catalogue and directory.
      final categories = await c.read(catalogRepositoryProvider).categories();
      final lawyersRepo = c.read(lawyersRepositoryProvider);
      final page = await lawyersRepo.search(const LawyerFilters(sort: LawyerSort.recommended));
      // ignore: avoid_print
      print('categories: ${categories.length}, lawyers on first page: ${page.items.length}');
      if (categories.isNotEmpty) {
        await lawyersRepo.search(LawyerFilters(categorySlug: categories.first.slug, minRating: 4));
      }
      if (page.items.isNotEmpty) {
        final id = page.items.first.id;
        final profile = await lawyersRepo.profile(id);
        expect(profile.id, id);
        final services = await lawyersRepo.services(id);
        await lawyersRepo.reviews(id, limit: 3);
        if (services.isNotEmpty) {
          await lawyersRepo.availability(id, serviceId: services.first.id, from: DateTime.now());
        }
      }

      // Bookings (a new client has none).
      final bookings = c.read(bookingsRepositoryProvider);
      for (final tab in BookingsTab.values) {
        final list = await bookings.list(statuses: tab.statuses, order: tab.order);
        expect(list.items, isEmpty);
      }
      await expectLater(
        bookings.get('00000000-0000-7000-8000-000000000000'),
        throwsA(isA<ApiException>()),
      );

      // Account.
      final profile = c.read(profileRepositoryProvider);
      final me = await profile.me();
      expect(me.me.fullName, 'Live Client Screens');
      expect(me.etag, isNotNull);
      final saved = await profile.update(
        ProfileUpdate(
          fullName: 'Live Client Screens',
          city: 'Pune',
          state: 'Maharashtra',
          locale: me.me.locale,
          timezone: me.me.timezone,
          preferredLanguages: const ['en', 'mr'],
        ),
        etag: me.etag,
      );
      expect(saved.me.profile?.completed, isTrue);
      // The old ETag is now stale.
      await expectLater(
        profile.update(
          const ProfileUpdate(
            fullName: 'Stale',
            city: 'Pune',
            state: 'Maharashtra',
            locale: 'en-IN',
            timezone: 'Asia/Kolkata',
          ),
          etag: me.etag,
        ),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 412)),
      );
      final prefs = await profile.updateNotifications(
        saved.me.notificationPreferences.copyWith(marketing: true),
      );
      expect(prefs.marketing, isTrue);
      final sessions = await profile.sessions();
      expect(sessions.where((s) => s.current), hasLength(1));
    },
    skip: _log == null ? 'set LA_API_LOG to the API log file' : null,
  );
}
