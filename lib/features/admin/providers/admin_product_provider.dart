import 'dart:typed_data';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/product_model.dart';
import '../../../data/models/product_variant_model.dart';
import '../../customer/providers/product_provider.dart';

final adminInventorySummaryProvider = StateProvider<AdminInventorySummary>(
  (ref) => const AdminInventorySummary(),
);

class AdminProductListNotifier
    extends StateNotifier<AsyncValue<List<ProductModel>>> {
  final Ref _ref;
  String? _lastCategoryId;
  String? _lastSearch;
  String _lastStatus = 'all';
  String? _lastErrorMessage;

  String? get lastErrorMessage => _lastErrorMessage;

  AdminProductListNotifier(this._ref) : super(const AsyncValue.loading()) {
    loadProducts();
  }

  void _invalidateCustomerCatalog([String? idProduct]) {
    _ref.invalidate(filteredProductsProvider);
    _ref.invalidate(latestProductsProvider);
    _ref.invalidate(recommendedProductsProvider);
    _ref.invalidate(homeSearchResultsProvider);
    _ref.invalidate(categoriesListProvider);
    if (idProduct != null && idProduct.isNotEmpty) {
      _ref.invalidate(productDetailProvider(idProduct));
    }
  }

  String _extractError(Object error) {
    if (error is ApiException) return error.displayMessage;
    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<void> loadProducts({
    String? categoryId,
    String? search,
    String? status,
  }) async {
    _lastCategoryId = categoryId ?? _lastCategoryId;
    _lastSearch = search ?? _lastSearch;
    if (status != null) {
      _lastStatus = status;
    }

    try {
      state = const AsyncValue.loading();
      final repo = _ref.read(productRepositoryProvider);
      final result = await repo.getAdminProducts(
        categoryId: _lastCategoryId == 'all' ? null : _lastCategoryId,
        query: _lastSearch,
        status: _lastStatus,
      );
      _ref.read(adminInventorySummaryProvider.notifier).state = result.summary;
      state = AsyncValue.data(result.products);
    } catch (e, st) {
      _lastErrorMessage = _extractError(e);
      state = AsyncValue.error(e, st);
    }
  }

  Future<UploadedProductImageResult?> uploadProductImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    _lastErrorMessage = null;
    try {
      final repo = _ref.read(productRepositoryProvider);
      return await repo.uploadProductImage(bytes: bytes, filename: filename);
    } catch (e) {
      _lastErrorMessage = _extractError(e);
      return null;
    }
  }

  Future<bool> addProduct(ProductModel product) async {
    _lastErrorMessage = null;
    try {
      final repo = _ref.read(productRepositoryProvider);
      await repo.addProduct(product);
      _invalidateCustomerCatalog();
      await loadProducts();
      return true;
    } catch (e) {
      _lastErrorMessage = _extractError(e);
      return false;
    }
  }

  Future<bool> updateProduct(ProductModel product) async {
    _lastErrorMessage = null;
    try {
      final repo = _ref.read(productRepositoryProvider);
      await repo.updateProduct(product);
      _invalidateCustomerCatalog(product.idProduct);
      await loadProducts();
      return true;
    } catch (e) {
      _lastErrorMessage = _extractError(e);
      return false;
    }
  }

  Future<bool> toggleProductStatus(String idProduct, bool isAvailable) async {
    _lastErrorMessage = null;
    try {
      final repo = _ref.read(productRepositoryProvider);
      await repo.updateProductStatus(idProduct, isAvailable);
      _invalidateCustomerCatalog(idProduct);
      await loadProducts();
      return true;
    } catch (e) {
      _lastErrorMessage = _extractError(e);
      return false;
    }
  }

  Future<bool> deleteProduct(String idProduct) async {
    _lastErrorMessage = null;
    try {
      final repo = _ref.read(productRepositoryProvider);
      await repo.deleteProduct(idProduct);
      _invalidateCustomerCatalog(idProduct);
      await loadProducts();
      return true;
    } catch (e) {
      _lastErrorMessage = _extractError(e);
      return false;
    }
  }

  Future<bool> adjustVariantStock({
    required String idProduct,
    required String idVariant,
    required int newStock,
    int? expectedStock,
    required String reason,
  }) async {
    _lastErrorMessage = null;
    try {
      final repo = _ref.read(productRepositoryProvider);
      await repo.adjustVariantStock(
        idVariant: idVariant,
        newStock: newStock,
        expectedStock: expectedStock,
        reason: reason,
      );
      _invalidateCustomerCatalog(idProduct);
      await loadProducts();
      return true;
    } catch (e) {
      _lastErrorMessage = _extractError(e);
      return false;
    }
  }

  /// Helper kompatibilitas untuk pengujian: arahkan ke penyesuaian stok varian jika tersedia.
  Future<bool> updateStock(
    String idProduct,
    int newStock, {
    String reason = 'Penyesuaian stok oleh Admin Toko',
  }) async {
    _lastErrorMessage = null;
    try {
      final repo = _ref.read(productRepositoryProvider);
      final product = await repo.getAdminProductById(idProduct);
      if (product == null) {
        _lastErrorMessage = 'Produk tidak ditemukan.';
        return false;
      }

      if (product.variants.isNotEmpty) {
        final primaryVariant = product.activeVariants.isNotEmpty
            ? product.activeVariants.first
            : product.variants.first;
        await repo.adjustVariantStock(
          idVariant: primaryVariant.idVariant,
          newStock: newStock,
          expectedStock: primaryVariant.stock,
          reason: reason,
        );
      } else {
        final updated = product.copyWith(stock: newStock);
        await repo.updateProduct(updated);
      }

      _invalidateCustomerCatalog(idProduct);
      await loadProducts();
      return true;
    } catch (e) {
      _lastErrorMessage = _extractError(e);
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
