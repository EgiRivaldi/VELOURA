import 'package:flutter/foundation.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';

abstract class CartRepository {
  Future<List<CartItemModel>> getCartItems(String userId);
  Future<CartItemModel> addToCart({
    required String userId,
    required ProductModel product,
    required String selectedSize,
    required String selectedColor,
    int quantity = 1,
  });
  Future<void> updateQuantity(String idCart, int newQuantity, {String? userId});
  Future<void> removeFromCart(String idCart, {String? userId});
  Future<void> clearCart(String userId);
  int getTotalQuantityForProduct(String userId, String idProduct);
}

/// Fixture keranjang khusus automated tests.
/// Mode operasional menggunakan [ApiCartRepository].
@visibleForTesting
class MockCartRepository implements CartRepository {
  final List<CartItemModel> _items = [];
  int _idCounter = 0;

  @override
  Future<List<CartItemModel>> getCartItems(String userId) async {
    return List<CartItemModel>.from(
      _items.where((item) => item.idUser == userId),
    );
  }

  @override
  int getTotalQuantityForProduct(String userId, String idProduct) {
    return _items
        .where((i) => i.idUser == userId && i.idProduct == idProduct)
        .fold(0, (sum, i) => sum + i.quantity);
  }

  @override
  Future<CartItemModel> addToCart({
    required String userId,
    required ProductModel product,
    required String selectedSize,
    required String selectedColor,
    int quantity = 1,
  }) async {
    // 1. Validasi status stok dasar produk
    if (product.isOutOfStock) {
      throw Exception(
        'Produk ${product.productName} sedang habis dan tidak dapat ditambahkan ke keranjang.',
      );
    }

    // 2. Hitung total kuantitas seluruh varian produk ini yang sudah ada di keranjang user
    final currentTotalForProduct = getTotalQuantityForProduct(userId, product.idProduct);

    // Cari apakah varian (kombinasi produk + ukuran + warna) yang identik sudah ada
    final existingIndex = _items.indexWhere(
      (item) =>
          item.idUser == userId &&
          item.idProduct == product.idProduct &&
          item.selectedSize == selectedSize &&
          item.selectedColor == selectedColor,
    );

    if (existingIndex != -1) {
      final existing = _items[existingIndex];
      // Hitung stok yang tersisa setelah dikurangi varian lain dari produk yang sama
      final otherVariantsQty = currentTotalForProduct - existing.quantity;
      final maxRemainingForProduct = product.stock - otherVariantsQty;

      if (maxRemainingForProduct <= 0 || existing.quantity >= maxRemainingForProduct) {
        throw Exception(
          'Total stok produk "${product.productName}" di keranjang sudah mencapai batas maksimal toko (${product.stock} pcs untuk semua kombinasi varian).',
        );
      }

      final newTotalQty = (existing.quantity + quantity).clamp(1, maxRemainingForProduct);
      final updated = existing.copyWith(quantity: newTotalQty);
      _items[existingIndex] = updated;
      return updated;
    } else {
      // Varian baru untuk produk ini
      final remainingStock = product.stock - currentTotalForProduct;
      if (remainingStock <= 0) {
        throw Exception(
          'Total stok produk "${product.productName}" di keranjang sudah mencapai batas maksimal toko (${product.stock} pcs untuk semua kombinasi varian).',
        );
      }

      final safeQty = quantity.clamp(1, remainingStock);
      final newItem = CartItemModel(
        idCart: 'cart_${++_idCounter}_${DateTime.now().microsecondsSinceEpoch}',
        idUser: userId,
        idProduct: product.idProduct,
        selectedSize: selectedSize,
        selectedColor: selectedColor,
        quantity: safeQty,
        addedAt: DateTime.now(),
        product: product,
      );
      _items.add(newItem);
      return newItem;
    }
  }

  @override
  Future<void> updateQuantity(String idCart, int newQuantity, {String? userId}) async {
    final index = _items.indexWhere(
      (i) => i.idCart == idCart && (userId == null || i.idUser == userId),
    );
    if (index != -1) {
      final item = _items[index];
      // Hitung total varian lain dari produk yang sama
      final otherVariantsQty = _items
          .where(
            (i) =>
                i.idUser == item.idUser &&
                i.idProduct == item.idProduct &&
                i.idCart != idCart,
          )
          .fold(0, (sum, i) => sum + i.quantity);

      final maxAllowed = (item.product.stock - otherVariantsQty).clamp(1, item.product.stock);
      final clamped = newQuantity.clamp(1, maxAllowed);
      _items[index] = item.copyWith(quantity: clamped);
    }
  }

  @override
  Future<void> removeFromCart(String idCart, {String? userId}) async {
    _items.removeWhere(
      (i) => i.idCart == idCart && (userId == null || i.idUser == userId),
    );
  }

  @override
  Future<void> clearCart(String userId) async {
    _items.removeWhere((i) => i.idUser == userId);
  }
}
