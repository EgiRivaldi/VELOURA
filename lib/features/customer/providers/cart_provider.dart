import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/cart_item_model.dart';
import '../../../data/models/product_model.dart';
import '../../../data/repositories/api_cart_repository.dart';
import '../../../data/repositories/cart_repository.dart';
import '../../auth/auth_provider.dart';

/// Repository keranjang operasional berbasis Laravel REST API + MariaDB.
/// Tidak melakukan fallback ke MockCartRepository apabila backend tidak tersedia.
final cartRepositoryProvider = Provider<CartRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiCartRepository(apiClient: apiClient);
});

class CartState {
  final List<CartItemModel> items;
  final Set<String> selectedIds;
  final bool isLoading;
  final String? errorMessage;

  const CartState({
    this.items = const [],
    this.selectedIds = const {},
    this.isLoading = false,
    this.errorMessage,
  });

  List<CartItemModel> get selectedItems {
    if (selectedIds.isEmpty) {
      return items.where((i) => i.isAvailable).toList(growable: false);
    }
    return items
        .where((i) => i.isAvailable && selectedIds.contains(i.idCart))
        .toList(growable: false);
  }

  int get totalQuantity => items.fold(0, (sum, item) => sum + item.quantity);

  int get subtotal => items.fold(0, (sum, item) => sum + item.totalPrice);

  int get selectedSubtotal =>
      selectedItems.fold(0, (sum, item) => sum + item.totalPrice);

  String get formattedSubtotal => ProductModel.formatRupiah(subtotal);

  String get formattedSelectedSubtotal =>
      ProductModel.formatRupiah(selectedSubtotal);

  CartState copyWith({
    List<CartItemModel>? items,
    Set<String>? selectedIds,
    bool? isLoading,
    String? errorMessage,
  }) {
    return CartState(
      items: items ?? this.items,
      selectedIds: selectedIds ?? this.selectedIds,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

class CartNotifier extends StateNotifier<CartState> {
  final CartRepository _repository;
  final String _userId;
  final bool shouldLoadFromRepo;

  CartNotifier(
    this._repository,
    this._userId, {
    this.shouldLoadFromRepo = true,
  }) : super(const CartState()) {
    if (shouldLoadFromRepo) {
      loadCart();
    }
  }

  String _formatError(Object e) {
    if (e is ApiException) return e.displayMessage;
    return e.toString().replaceFirst('Exception: ', '');
  }

  Set<String> _syncSelection(List<CartItemModel> nextItems) {
    final availableIds = nextItems
        .where((i) => i.isAvailable)
        .map((i) => i.idCart)
        .toSet();
    if (state.selectedIds.isEmpty) {
      return availableIds;
    }
    final intersection = state.selectedIds.intersection(availableIds);
    return intersection.isEmpty ? availableIds : intersection;
  }

  void toggleSelectItem(String idCart) {
    final next = Set<String>.from(state.selectedIds);
    if (next.contains(idCart)) {
      next.remove(idCart);
    } else {
      next.add(idCart);
    }
    state = state.copyWith(selectedIds: next);
  }

  void toggleSelectAll(bool selectAll) {
    if (!selectAll) {
      state = state.copyWith(selectedIds: const {});
      return;
    }
    final allAvailable = state.items
        .where((i) => i.isAvailable)
        .map((i) => i.idCart)
        .toSet();
    state = state.copyWith(selectedIds: allAvailable);
  }

  Future<void> loadCart() async {
    if (!shouldLoadFromRepo) {
      state = const CartState();
      return;
    }
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final items = await _repository.getCartItems(_userId);
      state = state.copyWith(
        items: items,
        selectedIds: _syncSelection(items),
        isLoading: false,
        errorMessage: null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _formatError(e),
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
      final created = await _repository.addToCart(
        userId: _userId,
        product: product,
        selectedSize: selectedSize,
        selectedColor: selectedColor,
        quantity: quantity,
      );
      final updatedItems = await _repository.getCartItems(_userId);
      final nextSelection = Set<String>.from(_syncSelection(updatedItems))
        ..add(created.idCart);
      state = state.copyWith(
        items: updatedItems,
        selectedIds: nextSelection,
        errorMessage: null,
      );
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: _formatError(e));
      return false;
    }
  }

  Future<void> increaseQuantity(String idCart) async {
    final itemIndex = state.items.indexWhere((i) => i.idCart == idCart);
    if (itemIndex == -1) return;

    final item = state.items[itemIndex];
    if (item.quantity >= item.effectiveAvailableStock) {
      state = state.copyWith(
        errorMessage:
            'Jumlah maksimal untuk varian ini adalah ${item.effectiveAvailableStock} pcs.',
      );
      return;
    }

    try {
      await _repository.updateQuantity(
        idCart,
        item.quantity + 1,
        userId: _userId,
      );
      final updated = await _repository.getCartItems(_userId);
      state = state.copyWith(
        items: updated,
        selectedIds: _syncSelection(updated),
        errorMessage: null,
      );
    } catch (e) {
      state = state.copyWith(errorMessage: _formatError(e));
    }
  }

  Future<void> decreaseQuantity(String idCart) async {
    final itemIndex = state.items.indexWhere((i) => i.idCart == idCart);
    if (itemIndex == -1) return;

    final item = state.items[itemIndex];
    if (item.quantity > 1) {
      try {
        await _repository.updateQuantity(
          idCart,
          item.quantity - 1,
          userId: _userId,
        );
        final updated = await _repository.getCartItems(_userId);
        state = state.copyWith(
          items: updated,
          selectedIds: _syncSelection(updated),
          errorMessage: null,
        );
      } catch (e) {
        state = state.copyWith(errorMessage: _formatError(e));
      }
    } else {
      await removeItem(idCart);
    }
  }

  Future<void> removeItem(String idCart) async {
    try {
      await _repository.removeFromCart(idCart, userId: _userId);
      final updated = await _repository.getCartItems(_userId);
      final nextSelected = Set<String>.from(state.selectedIds)..remove(idCart);
      state = state.copyWith(
        items: updated,
        selectedIds: nextSelected.isEmpty ? _syncSelection(updated) : nextSelected,
        errorMessage: null,
      );
    } catch (e) {
      state = state.copyWith(errorMessage: _formatError(e));
    }
  }

  Future<void> clearCart() async {
    try {
      if (shouldLoadFromRepo) {
        await _repository.clearCart(_userId);
      }
      state = const CartState();
    } catch (e) {
      state = state.copyWith(errorMessage: _formatError(e));
    }
  }
}

final cartProvider = StateNotifierProvider<CartNotifier, CartState>((ref) {
  final repo = ref.watch(cartRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  // Saat logout atau bukan Customer (Admin/Super Admin), keranjang kosong & terisolasi
  final isApiRepo = repo is ApiCartRepository;
  final shouldLoad = isApiRepo
      ? (user != null && user.isCustomer)
      : true;
  final userId = user?.id ?? 'guest_user';
  return CartNotifier(repo, userId, shouldLoadFromRepo: shouldLoad);
});

final cartBadgeCountProvider = Provider<int>((ref) {
  final cartState = ref.watch(cartProvider);
  return cartState.totalQuantity;
});
