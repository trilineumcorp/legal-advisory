import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog_models.dart';
import '../data/catalog_repository.dart';

/// Active categories from the server. Screens watch this instead of using
/// any built-in list, so admins control the catalogue.
final categoriesProvider = FutureProvider<List<Category>>(
  (ref) => ref.watch(catalogRepositoryProvider).categories(),
);

/// Active services of a category (and its subcategories); `null` for all.
final servicesProvider = FutureProvider.family<List<LegalService>, String?>(
  (ref, categoryId) => ref.watch(catalogRepositoryProvider).services(categoryId: categoryId),
);
