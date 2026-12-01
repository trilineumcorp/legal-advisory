import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import '../../../core/network/guard.dart';
import '../../../core/pagination/paged.dart';
import 'notification_models.dart';

/// The inbox, push devices and push preferences.
class NotificationsRepository {
  const NotificationsRepository(this._dio);

  final Dio _dio;

  Future<Paged<AppNotification>> list({String? cursor, int limit = 20}) => guardApi(() async {
    final res = await _dio.get<Object?>(
      '/notifications',
      queryParameters: {'limit': limit, 'cursor': ?cursor},
    );
    return Paged.fromBody(res.data, AppNotification.fromJson);
  });

  Future<int> unreadCount() => guardApi(() async {
    final res = await _dio.get<Object?>('/notifications/unread-count');
    return (unwrapObject(res.data)['count'] as num?)?.toInt() ?? 0;
  });

  Future<void> markRead(List<String> ids) => guardApi(() async {
    await _dio.post<Object?>('/notifications/read', data: {'ids': ids});
  });

  Future<void> markAllRead() => guardApi(() async {
    await _dio.post<Object?>('/notifications/read', data: {'all': true});
  });

  Future<List<CategoryPreference>> categories() => guardApi(() async {
    final res = await _dio.get<Object?>('/notifications/preferences');
    return _categories(unwrapObject(res.data));
  });

  Future<List<CategoryPreference>> setCategory(String category, {required bool push}) =>
      guardApi(() async {
        final res = await _dio.put<Object?>(
          '/notifications/preferences',
          data: {
            'categories': [
              {'category': category, 'push': push},
            ],
          },
        );
        return _categories(unwrapObject(res.data));
      });

  List<CategoryPreference> _categories(Map<String, dynamic> data) => [
    for (final c in (data['categories'] as List<Object?>? ?? const []))
      CategoryPreference.fromJson(c! as Map<String, dynamic>),
  ];

  /// Registers or refreshes this install's push token.
  Future<void> registerDevice({
    required String platform,
    required String token,
    required String deviceId,
  }) => guardApi(() async {
    await _dio.post<Object?>(
      '/devices',
      data: {'platform': platform, 'fcm_token': token, 'device_id': deviceId},
    );
  });
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);
