import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_error.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/format/formatters.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import '../../../core/pagination/paged.dart';
import '../../catalog/data/catalog_models.dart';
import '../../profile/data/profile_repository.dart';
import 'earnings_models.dart';
import 'lawyer_account_models.dart';

/// The signed-in lawyer's own account: onboarding, profile sections,
/// services and pricing, availability, verification and earnings
/// (`/lawyer/*`). The server validates and authorizes everything.
class LawyerRepository {
  const LawyerRepository(this._dio, this._uploads);

  final Dio _dio;

  /// Plain client for presigned storage uploads (no bearer token).
  final Dio _uploads;

  /// Largest verification document the API accepts.
  static const maxDocumentBytes = 10 * 1024 * 1024;

  // ---- Onboarding and profile --------------------------------------------

  Future<Onboarding> onboarding() => guardApi(() async {
    final res = await _dio.get<Object?>('/lawyer/onboarding');
    return Onboarding.fromJson(unwrapObject(res.data));
  });

  Future<OwnLawyerProfile> profile() => guardApi(() async {
    final res = await _dio.get<Object?>('/lawyer/profile');
    return OwnLawyerProfile.fromJson(unwrapObject(res.data));
  });

  /// Saves one profile section (`PUT /lawyer/profile/{section}`); returns the
  /// updated profile.
  Future<OwnLawyerProfile> saveSection(String section, Map<String, Object?> body) =>
      guardApi(() async {
        final res = await _dio.put<Object?>('/lawyer/profile/$section', data: body);
        return OwnLawyerProfile.fromJson(unwrapObject(res.data));
      });

  // ---- Services and pricing -----------------------------------------------

  Future<List<OwnService>> services() => guardApi(() async {
    final res = await _dio.get<Object?>('/lawyer/services');
    return Paged.fromBody(res.data, OwnService.fromJson).items;
  });

  Future<OwnService> addService({
    required String legalServiceId,
    required ConsultationMode mode,
    required int durationMinutes,
    required int priceAmount,
    String? title,
    String? description,
    bool isActive = true,
  }) => guardApi(() async {
    final res = await _dio.post<Object?>(
      '/lawyer/services',
      data: {
        'legal_service_id': legalServiceId,
        'mode': mode.wire,
        'duration_minutes': durationMinutes,
        'price_amount': priceAmount,
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
        if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
        'is_active': isActive,
      },
    );
    return OwnService.fromJson(unwrapObject(res.data));
  });

  /// Changes a service; only the given fields are sent.
  Future<OwnService> updateService(String id, Map<String, Object?> changes) => guardApi(() async {
    final res = await _dio.patch<Object?>(
      '/lawyer/services/${Uri.encodeComponent(id)}',
      data: changes,
    );
    return OwnService.fromJson(unwrapObject(res.data));
  });

  Future<void> deleteService(String id) => guardApi(() async {
    await _dio.delete<Object?>('/lawyer/services/${Uri.encodeComponent(id)}');
  });

  /// Sets the fee of several services at once.
  Future<List<OwnService>> setPrices(Map<String, int> priceByServiceId) => guardApi(() async {
    final res = await _dio.put<Object?>(
      '/lawyer/pricing',
      data: {
        'items': [
          for (final e in priceByServiceId.entries) {'service_id': e.key, 'price_amount': e.value},
        ],
      },
    );
    return Paged.fromBody(res.data, OwnService.fromJson).items;
  });

  /// What a client pays and the lawyer earns for a fee (server policy).
  Future<LawyerPrice> previewPrice(int priceAmount, {String? legalServiceId}) => guardApi(() async {
    final res = await _dio.post<Object?>(
      '/lawyer/pricing/preview',
      data: {'price_amount': priceAmount, 'legal_service_id': ?legalServiceId},
    );
    return LawyerPrice.fromJson(unwrapObject(res.data));
  });

  // ---- Availability ---------------------------------------------------------

  Future<AvailabilityConfig> availability() => guardApi(() async {
    final res = await _dio.get<Object?>('/lawyer/availability');
    return AvailabilityConfig.fromJson(unwrapObject(res.data));
  });

  Future<AvailabilityConfig> saveAvailabilitySettings({
    required String timezone,
    required int minNoticeMinutes,
    required int bookingHorizonDays,
    required int bufferMinutes,
    required int slotIntervalMinutes,
    required bool observePublicHolidays,
  }) => guardApi(() async {
    final res = await _dio.put<Object?>(
      '/lawyer/availability/settings',
      data: {
        'timezone': timezone,
        'min_notice_minutes': minNoticeMinutes,
        'booking_horizon_days': bookingHorizonDays,
        'buffer_minutes': bufferMinutes,
        'slot_interval_minutes': slotIntervalMinutes,
        'observe_public_holidays': observePublicHolidays,
      },
    );
    return AvailabilityConfig.fromJson(unwrapObject(res.data));
  });

  Future<void> addRule({required int weekday, required String start, required String end}) =>
      guardApi(() async {
        await _dio.post<Object?>(
          '/lawyer/availability/rules',
          data: {'weekday': weekday, 'start': start, 'end': end},
        );
      });

  Future<void> deleteRule(String id) => guardApi(() async {
    await _dio.delete<Object?>('/lawyer/availability/rules/${Uri.encodeComponent(id)}');
  });

  /// Replaces one date's hours.
  Future<void> setCustomHours(DateTime date, List<HoursRange> hours, {String? reason}) =>
      guardApi(() async {
        await _dio.put<Object?>(
          '/lawyer/availability/dates/${Fmt.isoDate(date)}',
          data: {
            'hours': [for (final h in hours) h.toJson()],
            if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
          },
        );
      });

  Future<void> blockDate(DateTime date, {String? reason}) => guardApi(() async {
    await _dio.post<Object?>(
      '/lawyer/availability/dates/${Fmt.isoDate(date)}/block',
      data: {if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim()},
    );
  });

  /// Unblocks a date or removes its custom hours.
  Future<void> clearDate(String isoDate) => guardApi(() async {
    await _dio.delete<Object?>('/lawyer/availability/dates/${Uri.encodeComponent(isoDate)}');
  });

  /// Blocks part of a day (times in the lawyer's time zone).
  Future<void> blockSlot({
    required DateTime date,
    required String start,
    required String end,
    String? reason,
  }) => guardApi(() async {
    await _dio.post<Object?>(
      '/lawyer/availability/blocks',
      data: {
        'date': Fmt.isoDate(date),
        'start': start,
        'end': end,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  });

  Future<void> unblockSlot(String id) => guardApi(() async {
    await _dio.delete<Object?>('/lawyer/availability/blocks/${Uri.encodeComponent(id)}');
  });

  // ---- Verification and documents -------------------------------------------

  Future<VerificationInfo> verification() => guardApi(() async {
    final res = await _dio.get<Object?>('/lawyer/verification');
    return VerificationInfo.fromJson(unwrapObject(res.data));
  });

  /// Submits the profile for verification (the declaration is required).
  Future<void> submitVerification() => guardApi(() async {
    await _dio.post<Object?>('/lawyer/verification/submit', data: {'declaration': true});
  });

  Future<List<LawyerDocument>> documents() => guardApi(() async {
    final res = await _dio.get<Object?>('/lawyer/documents');
    return Paged.fromBody(res.data, LawyerDocument.fromJson).items;
  });

  /// Uploads a verification document straight to private storage through a
  /// presigned URL, then asks the server to check and record it.
  Future<LawyerDocument> uploadDocument({
    required DocumentType type,
    required Uint8List bytes,
    required String contentType,
    required String filename,
  }) => guardApi(() async {
    if (bytes.length > maxDocumentBytes) {
      throw ApiException(
        422,
        const ApiError(code: 'INVALID_DOCUMENT', message: 'Choose a file smaller than 10 MB.'),
      );
    }
    final res = await _dio.post<Object?>(
      '/lawyer/documents/upload-url',
      data: {
        'doc_type': type.wire,
        'content_type': contentType,
        'size_bytes': bytes.length,
        'filename': filename,
      },
    );
    final data = unwrapObject(res.data);
    final upload = data['upload'] as Map<String, dynamic>;
    final headers = (upload['headers'] as Map<String, dynamic>? ?? const {}).map(
      (k, v) => MapEntry(k, v.toString()),
    );
    await _uploads.request<void>(
      upload['url'] as String,
      data: Stream.value(bytes),
      options: Options(
        method: upload['method'] as String? ?? 'PUT',
        headers: {...headers, Headers.contentLengthHeader: bytes.length},
        responseType: ResponseType.plain,
      ),
    );
    final done = await _dio.post<Object?>(
      '/lawyer/documents/complete',
      data: {'upload_id': data['upload_id']},
    );
    return LawyerDocument.fromJson(unwrapObject(done.data));
  });

  /// A short-lived link to view one of the lawyer's own documents.
  Future<Uri> documentUrl(String id) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/lawyer/documents/${Uri.encodeComponent(id)}/download-url',
    );
    return Uri.parse(unwrapObject(res.data)['url'] as String);
  });

  Future<void> deleteDocument(String id) => guardApi(() async {
    await _dio.delete<Object?>('/lawyer/documents/${Uri.encodeComponent(id)}');
  });

  // ---- Earnings -------------------------------------------------------------

  /// Balances and totals from the server's ledger; the period is in dates
  /// of the lawyer's time zone (server defaults when omitted).
  Future<EarningsDashboard> earnings({DateTime? from, DateTime? to}) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/lawyer/earnings',
      queryParameters: {
        if (from != null) 'from': Fmt.isoDate(from),
        if (to != null) 'to': Fmt.isoDate(to),
      },
    );
    return EarningsDashboard.fromJson(unwrapObject(res.data));
  });

  /// The statement, newest first, optionally one kind of transaction.
  Future<Paged<LedgerTransaction>> transactions({
    TransactionType? type,
    String? cursor,
    int limit = 20,
  }) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/lawyer/transactions',
      queryParameters: {'limit': limit, 'cursor': ?cursor, if (type != null) 'type': type.code},
    );
    return Paged.fromBody(res.data, LedgerTransaction.fromJson);
  });

  Future<Paged<LawyerPayout>> payouts({String? cursor, int limit = 20}) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/lawyer/payouts',
      queryParameters: {'limit': limit, 'cursor': ?cursor},
    );
    return Paged.fromBody(res.data, LawyerPayout.fromJson);
  });
}

final lawyerRepositoryProvider = Provider<LawyerRepository>(
  (ref) => LawyerRepository(ref.watch(apiClientProvider), ref.watch(avatarUploadClientProvider)),
);
