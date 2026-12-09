import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/product_model.dart';
import '../../auth/auth_provider.dart';
import 'product_provider.dart';

class WishlistNotifier extends StateNotifier<List<ProductModel>> {
  final Ref _ref;

  WishlistNotifier(this._ref, {bool seedDemo = false}) : super([]) {
    if (seedDemo) {
      _initDemoWishlist();
    }
  }

  Future<void> _initDemoWishlist() async {
    // Muat produk awal ke wishlist sebagai sampel
    final repo = _ref.read(productRepositoryProvider);
    final products = await repo.getProducts();
    if (products.isNotEmpty) {
      // Ambil 2 produk teratas sebagai item demo wishlist
      state = products.take(2).toList();
    }
  }

  bool isInWishlist(String idProduct) {
    return state.any((p) => p.idProduct == idProduct);
  }

  void toggleWishlist(ProductModel product) {
    if (isInWishlist(product.idProduct)) {
      state = state.where((p) => p.idProduct != product.idProduct).toList();
    } else {
      state = [...state, product];
    }
  }

  void removeFromWishlist(String idProduct) {
    state = state.where((p) => p.idProduct != idProduct).toList();
  }

  void clearWishlist() {
    state = [];
  }
}

final wishlistProvider =
    StateNotifierProvider<WishlistNotifier, List<ProductModel>>((ref) {
  final user = ref.watch(currentUserProvider);
  // Isolasi data: pengguna nyata mulai dengan wishlist kosong hingga API wishlist tersedia
  final useDemoFixture = user != null && !user.isBackendSynced;
  return WishlistNotifier(ref, seedDemo: useDemoFixture);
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

