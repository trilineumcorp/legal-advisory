import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import '../../../core/pagination/paged.dart';
import 'booking_models.dart';

/// The client's bookings (`/bookings/*`). The server calculates every price
/// and decides every transition; the app only asks.
class BookingsRepository {
  const BookingsRepository(this._dio);

  final Dio _dio;

  /// A page of the caller's bookings.
  Future<Paged<Booking>> list({
    required List<BookingStatus> statuses,
    String order = 'desc',
    DateTime? from,
    DateTime? to,
    int limit = 20,
    String? cursor,
  }) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/bookings',
      queryParameters: {
        'status': statuses.map((s) => s.wire).join(','),
        'order': order,
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
        'limit': limit,
        'cursor': ?cursor,
      },
    );
    return Paged.fromBody(res.data, Booking.fromJson);
  });

  Future<Booking> get(String id) => guardApi(() async {
    final res = await _dio.get<Object?>('/bookings/${Uri.encodeComponent(id)}');
    return Booking.fromJson(unwrapObject(res.data));
  });

  /// Holds a slot for 15 minutes until paid. Repeating the call with the same
  /// [idempotencyKey] returns the same booking, so retries are safe.
  Future<Booking> create({
    required String lawyerServiceId,
    required DateTime startAt,
    required String idempotencyKey,
  }) => guardApi(() async {
    final res = await _dio.post<Object?>(
      '/bookings',
      data: {
        'lawyer_service_id': lawyerServiceId,
        'start_at': startAt.toUtc().toIso8601String(),
        'idempotency_key': idempotencyKey,
      },
    );
    return Booking.fromJson(unwrapObject(res.data));
  });

  /// Cancels; any refund follows the policy agreed at booking.
  Future<Booking> cancel(String id, {String? reason}) => guardApi(() async {
    final trimmed = reason?.trim() ?? '';
    final res = await _dio.post<Object?>(
      '/bookings/${Uri.encodeComponent(id)}/cancel',
      data: {if (trimmed.length >= 5) 'reason': trimmed},
    );
    return Booking.fromJson(unwrapObject(res.data));
  });

  /// Proposes a new time; the lawyer must accept it.
  Future<Booking> proposeReschedule(String id, DateTime startAt, {String? reason}) =>
      guardApi(() async {
        final trimmed = reason?.trim() ?? '';
        final res = await _dio.post<Object?>(
          '/bookings/${Uri.encodeComponent(id)}/reschedule',
          data: {
            'start_at': startAt.toUtc().toIso8601String(),
            if (trimmed.isNotEmpty) 'reason': trimmed,
          },
        );
        return Booking.fromJson(unwrapObject(res.data));
      });

  /// Answers an open reschedule request: `accept`, `decline` or `withdraw`.
  Future<Booking> respondReschedule(String id, String response) => guardApi(() async {
    final res = await _dio.post<Object?>(
      '/bookings/${Uri.encodeComponent(id)}/reschedule',
      data: {'response': response},
    );
    return Booking.fromJson(unwrapObject(res.data));
  });

  /// Lawyer: accepts a paid booking.
  Future<Booking> accept(String id) => _action(id, 'accept');

  /// Lawyer: declines a booking with a reason shown to the client; a paid
  /// booking is refunded in full.
  Future<Booking> reject(String id, String reason) =>
      _action(id, 'reject', {'reason': reason.trim()});

  /// Lawyer: starts the consultation (from 10 minutes before the start).
  Future<Booking> start(String id) => _action(id, 'start');

  /// Lawyer: marks the consultation completed.
  Future<Booking> complete(String id) => _action(id, 'complete');

  Future<Booking> _action(String id, String action, [Map<String, Object?>? body]) =>
      guardApi(() async {
        final res = await _dio.post<Object?>(
          '/bookings/${Uri.encodeComponent(id)}/$action',
          data: body,
        );
        return Booking.fromJson(unwrapObject(res.data));
      });
}

final bookingsRepositoryProvider = Provider<BookingsRepository>(
  (ref) => BookingsRepository(ref.watch(apiClientProvider)),
);
