import 'package:flutter/foundation.dart';
import '../../core/network/api_client.dart';
import '../models/product_model.dart';

abstract class WishlistRepository {
  Future<List<ProductModel>> getWishlist();
  Future<void> addToWishlist(String idProduct);
  Future<void> removeFromWishlist(String idProduct);
}

/// Implementasi wishlist nyata berbasis Laravel REST API + MariaDB.
class ApiWishlistRepository implements WishlistRepository {
  final ApiClient apiClient;

  ApiWishlistRepository({required this.apiClient});

  @override
  Future<List<ProductModel>> getWishlist() async {
    final response = await apiClient.get('/wishlist');
    final raw = response['data'];
    if (raw is! List) return const [];

    final products = <ProductModel>[];
    for (final entry in raw) {
      if (entry is Map<String, dynamic>) {
        final productMap = entry['product'];
        if (productMap is Map<String, dynamic>) {
          final parsed = ProductModel.fromMap(productMap);
          final isAvailable = entry['is_available'] == null
              ? parsed.isAvailable
              : (entry['is_available'] == true || entry['is_available'] == 1);
          products.add(parsed.copyWith(isAvailable: isAvailable));
        }
      }
    }
    return products;
  }

  @override
  Future<void> addToWishlist(String idProduct) async {
    final parsedId = int.tryParse(idProduct);
    await apiClient.post(
      '/wishlist',
      body: {'id_product': parsedId ?? idProduct},
    );
  }

  @override
  Future<void> removeFromWishlist(String idProduct) async {
    await apiClient.delete('/wishlist/$idProduct');
  }
}

/// Fixture wishlist khusus automated tests.
@visibleForTesting
class MockWishlistRepository implements WishlistRepository {
  final List<ProductModel> _items = [];

  @override
  Future<List<ProductModel>> getWishlist() async =>
      List<ProductModel>.unmodifiable(_items);

  @override
  Future<void> addToWishlist(String idProduct) async {}

  @override
  Future<void> removeFromWishlist(String idProduct) async {
    _items.removeWhere((p) => p.idProduct == idProduct);
  }
}
