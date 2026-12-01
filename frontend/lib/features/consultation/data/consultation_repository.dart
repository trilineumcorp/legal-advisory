import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import 'consultation_models.dart';

/// A booking's consultation (`/bookings/{id}/consultation`). The server
/// decides who may join and when, and issues room tokens.
class ConsultationRepository {
  const ConsultationRepository(this._dio);

  final Dio _dio;

  String _path(String bookingId) => '/bookings/${Uri.encodeComponent(bookingId)}/consultation';

  Future<Consultation> get(String bookingId) => guardApi(() async {
    final res = await _dio.get<Object?>(_path(bookingId));
    return Consultation.fromJson(unwrapObject(res.data));
  });

  /// Joins; call it again to reconnect (each call returns a fresh token).
  Future<ConsultationJoin> join(String bookingId) => guardApi(() async {
    final res = await _dio.post<Object?>('${_path(bookingId)}/join');
    return ConsultationJoin.fromJson(unwrapObject(res.data));
  });

  Future<Consultation> leave(String bookingId) => guardApi(() async {
    final res = await _dio.post<Object?>('${_path(bookingId)}/leave');
    return Consultation.fromJson(unwrapObject(res.data));
  });

  /// Lawyer: completes the consultation and closes the room for everyone.
  Future<Consultation> end(String bookingId) => guardApi(() async {
    final res = await _dio.post<Object?>('${_path(bookingId)}/end');
    return Consultation.fromJson(unwrapObject(res.data));
  });
}

final consultationRepositoryProvider = Provider<ConsultationRepository>(
  (ref) => ConsultationRepository(ref.watch(apiClientProvider)),
);
