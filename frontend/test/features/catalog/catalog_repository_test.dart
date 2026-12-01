import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_advisory/core/errors/app_exception.dart';
import 'package:legal_advisory/features/catalog/application/catalog_providers.dart';
import 'package:legal_advisory/features/catalog/data/catalog_models.dart';
import 'package:legal_advisory/features/catalog/data/catalog_repository.dart';

/// Serves canned JSON per path and records requests.
class CannedAdapter implements HttpClientAdapter {
  CannedAdapter(this.routes);

  final Map<String, (int, Object?)> routes;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? _, Future<void>? _) async {
    requests.add(options);
    final (status, body) = routes[options.path] ?? (404, _error('NOT_FOUND'));
    return ResponseBody.fromString(
      body is String ? body : jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> _ok(Object? data) => {'success': true, 'data': data};

Map<String, Object?> _error(String code) => {
  'success': false,
  'error': {'code': code, 'message': 'Failed.', 'details': <String, Object?>{}},
};

const _categories = {
  'items': [
    {
      'id': 'c1',
      'slug': 'family-law',
      'name': 'Family Law',
      'description': 'Marriage and custody.',
      'children': [
        {'id': 'c2', 'slug': 'divorce', 'name': 'Divorce', 'description': null},
      ],
    },
    {'id': 'c3', 'slug': 'immigration', 'name': 'Immigration', 'description': null},
  ],
};

const _services = {
  'items': [
    {
      'id': 's1',
      'category_id': 'c1',
      'slug': 'family-law-consultation',
      'name': 'Family law consultation',
      'description': null,
      'allowed_modes': ['VIDEO', 'HOLOGRAM', 'IN_PERSON'],
      'allowed_durations': [15, 30],
      'min_price': {'amount': 29900, 'currency': 'INR'},
      'max_price': {'amount': 2500000, 'currency': 'INR'},
    },
  ],
};

(CatalogRepository, CannedAdapter) _repo(Map<String, (int, Object?)> routes) {
  final adapter = CannedAdapter(routes);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api/v1'))
    ..httpClientAdapter = adapter;
  return (CatalogRepository(dio), adapter);
}

void main() {
  test('categories come from the API as a tree', () async {
    final (repo, _) = _repo({'/categories': (200, _ok(_categories))});
    final cats = await repo.categories();
    expect(cats.map((c) => c.name), ['Family Law', 'Immigration']);
    expect(cats.first.children.single.slug, 'divorce');
    expect(cats.last.children, isEmpty);
  });

  test('services are filtered by category and unknown modes are dropped', () async {
    final (repo, adapter) = _repo({'/services': (200, _ok(_services))});
    final list = await repo.services(categoryId: 'c1');
    expect(adapter.requests.single.queryParameters, {'category_id': 'c1'});
    final s = list.single;
    expect(s.allowedModes, [ConsultationMode.video, ConsultationMode.inPerson]);
    expect(s.allowedDurations, [15, 30]);
    expect(s.minPrice.formatted, '₹299');
    expect(s.maxPrice.formatted, '₹25,000');

    await repo.services();
    expect(adapter.requests.last.queryParameters, isEmpty);
  });

  test('API errors become ApiException and malformed bodies UnexpectedException', () async {
    final (failing, _) = _repo({'/categories': (503, _error('SERVICE_UNAVAILABLE'))});
    await expectLater(
      failing.categories(),
      throwsA(isA<ApiException>().having((e) => e.error.code, 'code', 'SERVICE_UNAVAILABLE')),
    );
    final (garbled, _) = _repo({
      '/categories': (200, {'success': true, 'data': 'nope'}),
    });
    await expectLater(garbled.categories(), throwsA(isA<UnexpectedException>()));
    final (broken, _) = _repo({
      '/services': (
        200,
        _ok({
          'items': [
            {'id': 1},
          ],
        }),
      ),
    });
    await expectLater(broken.services(), throwsA(isA<UnexpectedException>()));
  });

  test('providers read through the repository', () async {
    final (repo, _) = _repo({
      '/categories': (200, _ok(_categories)),
      '/services': (200, _ok(_services)),
    });
    final container = ProviderContainer(
      overrides: [catalogRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    expect((await container.read(categoriesProvider.future)).length, 2);
    expect(
      (await container.read(servicesProvider('c1').future)).single.slug,
      'family-law-consultation',
    );
  });

  test('money uses Indian digit grouping', () {
    expect(const Money(amount: 12500000, currency: 'INR').formatted, '₹1,25,000');
    expect(const Money(amount: 1000000000, currency: 'INR').formatted, '₹1,00,00,000');
    expect(const Money(amount: 29950, currency: 'INR').formatted, '₹299.50');
    expect(const Money(amount: 5, currency: 'INR').formatted, '₹0.05');
  });
}
