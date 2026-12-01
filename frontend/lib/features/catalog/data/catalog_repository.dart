import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/envelope.dart';
import 'catalog_models.dart';

/// Loads the catalogue from the API. Every failure is an [AppException].
class CatalogRepository {
  const CatalogRepository(this._dio);

  final Dio _dio;

  /// Active categories as a two-level tree, in display order.
  Future<List<Category>> categories() => _guard(() async {
    final res = await _dio.get<Object?>('/categories');
    return [
      for (final c in _items(res.data))
        if (c is Map<String, dynamic>) Category.fromJson(c),
    ];
  });

  /// Active services, optionally limited to a category and its subcategories.
  Future<List<LegalService>> services({String? categoryId}) => _guard(() async {
    final res = await _dio.get<Object?>('/services', queryParameters: {'category_id': ?categoryId});
    return [
      for (final s in _items(res.data))
        if (s is Map<String, dynamic>) LegalService.fromJson(s),
    ];
  });

  static List<Object?> _items(Object? body) {
    final items = unwrapObject(body)['items'];
    if (items is List) return items;
    throw const UnexpectedException();
  }

  static Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on FormatException {
      throw const UnexpectedException();
    } on TypeError {
      throw const UnexpectedException();
    } catch (e) {
      throw AppException.from(e);
    }
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref.watch(apiClientProvider)),
);
