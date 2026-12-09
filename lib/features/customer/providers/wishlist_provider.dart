import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/product_model.dart';
import '../../../data/repositories/wishlist_repository.dart';
import '../../auth/auth_provider.dart';

/// Repository wishlist operasional berbasis Laravel REST API + MariaDB.
final wishlistRepositoryProvider = Provider<WishlistRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiWishlistRepository(apiClient: apiClient);
});

class WishlistNotifier extends StateNotifier<List<ProductModel>> {
  final WishlistRepository _repository;
  final bool canSync;
  String? _lastError;
  bool _isLoading = false;

  String? get lastError => _lastError;
  bool get isLoading => _isLoading;

  WishlistNotifier(this._repository, {required this.canSync})
      : super(const []) {
    if (canSync) {
      loadWishlist();
    }
  }

  Future<void> loadWishlist() async {
    if (!canSync) {
      state = const [];
      return;
    }
    _isLoading = true;
    _lastError = null;
    try {
      final items = await _repository.getWishlist();
      if (mounted) {
        state = items;
      }
    } catch (e) {
      _lastError = e is ApiException ? e.displayMessage : '$e';
    } finally {
      _isLoading = false;
    }
  }

  bool isInWishlist(String idProduct) {
    return state.any((p) => p.idProduct == idProduct);
  }

  Future<bool> toggleWishlist(ProductModel product) async {
    _lastError = null;
    final alreadyIn = isInWishlist(product.idProduct);

    // Optimistic update lalu sinkronkan ke backend
    final previous = state;
    if (alreadyIn) {
      state = state.where((p) => p.idProduct != product.idProduct).toList();
    } else {
      state = [product, ...state];
    }

    if (!canSync) {
      return true;
    }

    try {
      if (alreadyIn) {
        await _repository.removeFromWishlist(product.idProduct);
      } else {
        await _repository.addToWishlist(product.idProduct);
      }
      return true;
    } catch (e) {
      // Rollback state bila server menolak
      if (mounted) {
        state = previous;
      }
      _lastError = e is ApiException ? e.displayMessage : '$e';
      return false;
    }
  }

  Future<bool> removeFromWishlist(String idProduct) async {
    _lastError = null;
    final previous = state;
    state = state.where((p) => p.idProduct != idProduct).toList();

    if (!canSync) {
      return true;
    }

    try {
      await _repository.removeFromWishlist(idProduct);
      return true;
    } catch (e) {
      if (mounted) {
        state = previous;
      }
      _lastError = e is ApiException ? e.displayMessage : '$e';
      return false;
    }
  }

  void clearWishlist() {
    state = const [];
  }
}

final wishlistProvider =
    StateNotifierProvider<WishlistNotifier, List<ProductModel>>((ref) {
  final repo = ref.watch(wishlistRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  // Reset otomatis saat logout atau berganti akun; hanya Customer yang memiliki wishlist
  final canSync = user != null && user.isCustomer && user.isBackendSynced;
  return WishlistNotifier(repo, canSync: canSync);
});

final isInWishlistProvider =
    Provider.family<bool, String>((ref, idProduct) {
  final wishlist = ref.watch(wishlistProvider);
  return wishlist.any((p) => p.idProduct == idProduct);
});

final wishlistCountProvider = Provider<int>((ref) {
  final wishlist = ref.watch(wishlistProvider);
  return wishlist.length;
});
