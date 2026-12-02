import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/category_model.dart';
import '../../../data/models/product_model.dart';
import '../../../data/repositories/category_repository.dart';
import '../../../data/repositories/product_repository.dart';

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return MockCategoryRepository();
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return MockProductRepository();
});

final categoriesListProvider = FutureProvider<List<CategoryModel>>((ref) async {
  final repo = ref.watch(categoryRepositoryProvider);
  return repo.getCategories();
});

final selectedCategoryFilterProvider = StateProvider<String>((ref) => 'all');
final searchQueryProvider = StateProvider<String>((ref) => '');
final sortByProvider = StateProvider<String>((ref) => 'popular');
final homeSearchQueryProvider = StateProvider<String>((ref) => '');

final homeSearchResultsProvider = FutureProvider<List<ProductModel>>((
  ref,
) async {
  final query = ref.watch(homeSearchQueryProvider).trim();
  if (query.isEmpty) return const [];
  final repo = ref.watch(productRepositoryProvider);
  return repo.getProducts(query: query, sortBy: 'popular');
});

final filteredProductsProvider = FutureProvider<List<ProductModel>>((
  ref,
) async {
  final repo = ref.watch(productRepositoryProvider);
  final category = ref.watch(selectedCategoryFilterProvider);
  final query = ref.watch(searchQueryProvider);
  final sortBy = ref.watch(sortByProvider);

  return repo.getProducts(categoryId: category, query: query, sortBy: sortBy);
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
