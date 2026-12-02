import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/product_model.dart';
import '../../customer/providers/product_provider.dart';

class AdminProductListNotifier
    extends StateNotifier<AsyncValue<List<ProductModel>>> {
  final Ref _ref;

  AdminProductListNotifier(this._ref) : super(const AsyncValue.loading()) {
    loadProducts();
  }

  Future<void> loadProducts({String? categoryId, String? search}) async {
    try {
      state = const AsyncValue.loading();
      final repo = _ref.read(productRepositoryProvider);
      final products = await repo.getProducts(
        categoryId: categoryId == 'all' ? null : categoryId,
        query: search,
      );
      state = AsyncValue.data(products);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<bool> addProduct(ProductModel product) async {
    try {
      final repo = _ref.read(productRepositoryProvider);
      await repo.addProduct(product);

      // Invalidate customer providers agar sinkron langsung ke pelanggan
      _ref.invalidate(filteredProductsProvider);
      _ref.invalidate(latestProductsProvider);
      _ref.invalidate(recommendedProductsProvider);

      await loadProducts();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateProduct(ProductModel product) async {
    try {
      final repo = _ref.read(productRepositoryProvider);
      await repo.updateProduct(product);

      _ref.invalidate(filteredProductsProvider);
      _ref.invalidate(latestProductsProvider);
      _ref.invalidate(recommendedProductsProvider);

      await loadProducts();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteProduct(String idProduct) async {
    try {
      final repo = _ref.read(productRepositoryProvider);
      await repo.deleteProduct(idProduct);

      _ref.invalidate(filteredProductsProvider);
      _ref.invalidate(latestProductsProvider);
      _ref.invalidate(recommendedProductsProvider);

      await loadProducts();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> updateStock(String idProduct, int newStock) async {
    try {
      final repo = _ref.read(productRepositoryProvider);
      final product = await repo.getProductById(idProduct);
      if (product != null) {
        final updated = product.copyWith(
          stock: newStock,
          isAvailable: newStock > 0,
        );
        await repo.updateProduct(updated);

        _ref.invalidate(filteredProductsProvider);
        _ref.invalidate(latestProductsProvider);
        _ref.invalidate(recommendedProductsProvider);

        await loadProducts();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}

final adminProductListProvider = StateNotifierProvider<AdminProductListNotifier,
    AsyncValue<List<ProductModel>>>((ref) {
  return AdminProductListNotifier(ref);
});

final adminCategoryFilterProvider = StateProvider<String>((ref) => 'all');
final adminProductSearchProvider = StateProvider<String>((ref) => '');

