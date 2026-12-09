import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/category_model.dart';
import '../../../data/models/product_model.dart';
import '../../../data/repositories/api_category_repository.dart';
import '../../../data/repositories/api_product_repository.dart';
import '../../../data/repositories/category_repository.dart';
import '../../../data/repositories/product_repository.dart';
import '../../auth/auth_provider.dart';

/// Repository kategori operasional (Laravel REST API + MariaDB).
/// Tidak melakukan fallback ke data dummy.
final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiCategoryRepository(apiClient: apiClient);
});

/// Repository produk & inventori operasional (Laravel REST API + MariaDB).
/// Tidak melakukan fallback ke data dummy.
final productRepositoryProvider = Provider<ProductRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiProductRepository(apiClient: apiClient);
});

final categoriesListProvider = FutureProvider<List<CategoryModel>>((ref) async {
  final repo = ref.watch(categoryRepositoryProvider);
  return repo.getCategories();
});

final selectedCategoryFilterProvider = StateProvider<String>((ref) => 'all');
final searchQueryProvider = StateProvider<String>((ref) => '');
final sortByProvider = StateProvider<String>((ref) => 'latest');
final inStockOnlyFilterProvider = StateProvider<bool>((ref) => false);
final homeSearchQueryProvider = StateProvider<String>((ref) => '');

final homeSearchResultsProvider = FutureProvider<List<ProductModel>>((
  ref,
) async {
  final query = ref.watch(homeSearchQueryProvider).trim();
  if (query.isEmpty) return const [];
  final repo = ref.watch(productRepositoryProvider);
  return repo.getProducts(query: query, sortBy: 'latest');
});

final filteredProductsProvider = FutureProvider<List<ProductModel>>((
  ref,
) async {
  final repo = ref.watch(productRepositoryProvider);
  final category = ref.watch(selectedCategoryFilterProvider);
  final query = ref.watch(searchQueryProvider);
  final sortBy = ref.watch(sortByProvider);
  final inStockOnly = ref.watch(inStockOnlyFilterProvider);

  return repo.getProducts(
    categoryId: category,
    query: query,
    sortBy: sortBy,
    inStockOnly: inStockOnly ? true : null,
  );
});

final latestProductsProvider = FutureProvider<List<ProductModel>>((ref) async {
  final repo = ref.watch(productRepositoryProvider);
  return repo.getLatestProducts(limit: 6);
});

final recommendedProductsProvider = FutureProvider<List<ProductModel>>((
  ref,
) async {
  final repo = ref.watch(productRepositoryProvider);
  return repo.getRecommendedProducts(limit: 6);
});

final productDetailProvider = FutureProvider.family<ProductModel?, String>((
  ref,
  idProduct,
) async {
  final repo = ref.watch(productRepositoryProvider);
  return repo.getProductById(idProduct);
});
