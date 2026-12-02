import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/cart_item_model.dart';
import '../../../data/models/product_model.dart';
import '../../../data/repositories/cart_repository.dart';
import '../../auth/auth_provider.dart';

final cartRepositoryProvider = Provider<CartRepository>((ref) {
  return MockCartRepository();
});

class CartState {
  final List<CartItemModel> items;
  final bool isLoading;
  final String? errorMessage;

  const CartState({
    this.items = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  int get totalQuantity => items.fold(0, (sum, item) => sum + item.quantity);

  int get subtotal => items.fold(0, (sum, item) => sum + item.totalPrice);

  String get formattedSubtotal {
    final str = subtotal.toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i > 0) {
        buffer.write('.');
      }
    }
    return 'Rp ${buffer.toString().split('').reversed.join()}';
  }

  CartState copyWith({
    List<CartItemModel>? items,
    bool? isLoading,
    String? errorMessage,
  }) {
    return CartState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class CartNotifier extends StateNotifier<CartState> {
  final CartRepository _repository;
  final String _userId;

  CartNotifier(this._repository, this._userId) : super(const CartState()) {
    loadCart();
  }

  Future<void> loadCart() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final items = await _repository.getCartItems(_userId);
      state = state.copyWith(items: items, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat keranjang: $e',
      );
    }
  }

  Future<bool> addToCart({
    required ProductModel product,
    required String selectedSize,
    required String selectedColor,
    int quantity = 1,
  }) async {
    if (product.isOutOfStock) {
      state = state.copyWith(errorMessage: 'Produk sedang habis.');
      return false;
    }

    try {
      await _repository.addToCart(
        userId: _userId,
        product: product,
        selectedSize: selectedSize,
        selectedColor: selectedColor,
        quantity: quantity,
      );
      final updatedItems = await _repository.getCartItems(_userId);
      state = state.copyWith(items: updatedItems, errorMessage: null);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<void> increaseQuantity(String idCart) async {
    final itemIndex = state.items.indexWhere((i) => i.idCart == idCart);
    if (itemIndex == -1) return;

    final item = state.items[itemIndex];
    final totalForProduct =
        _repository.getTotalQuantityForProduct(_userId, item.product.idProduct);
    if (totalForProduct < item.product.stock) {
      await _repository.updateQuantity(idCart, item.quantity + 1,
          userId: _userId);
      final updated = await _repository.getCartItems(_userId);
      state = state.copyWith(items: updated);
    }
  }

  Future<void> decreaseQuantity(String idCart) async {
    final itemIndex = state.items.indexWhere((i) => i.idCart == idCart);
    if (itemIndex == -1) return;

    final item = state.items[itemIndex];
    if (item.quantity > 1) {
      await _repository.updateQuantity(idCart, item.quantity - 1,
          userId: _userId);
      final updated = await _repository.getCartItems(_userId);
      state = state.copyWith(items: updated);
    } else {
      // Jika kuantitas 1 dan dikurangi, hapus dari keranjang
      await removeItem(idCart);
    }
  }

  Future<void> removeItem(String idCart) async {
    await _repository.removeFromCart(idCart, userId: _userId);
    final updated = await _repository.getCartItems(_userId);
    state = state.copyWith(items: updated);
  }

  Future<void> clearCart() async {
    await _repository.clearCart(_userId);
    state = state.copyWith(items: []);
  }
}

final cartProvider = StateNotifierProvider<CartNotifier, CartState>((ref) {
  final repo = ref.watch(cartRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final userId = user?.id ?? 'guest_user';
  return CartNotifier(repo, userId);
});

final cartBadgeCountProvider = Provider<int>((ref) {
  final cartState = ref.watch(cartProvider);
  return cartState.totalQuantity;
});

