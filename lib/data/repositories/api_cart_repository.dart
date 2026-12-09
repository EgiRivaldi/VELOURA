import '../../core/network/api_client.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';
import 'cart_repository.dart';

/// Implementasi keranjang belanja nyata berbasis Laravel REST API + MariaDB.
/// Tidak melakukan fallback ke data mock apabila backend tidak tersedia.
class ApiCartRepository implements CartRepository {
  final ApiClient apiClient;
  List<CartItemModel> _lastLoadedItems = const [];

  ApiCartRepository({required this.apiClient});

  @override
  Future<List<CartItemModel>> getCartItems(String userId) async {
    final response = await apiClient.get('/cart');
    final data = response['data'];
    if (data is! Map<String, dynamic>) {
      _lastLoadedItems = const [];
      return const [];
    }

    final rawItems = data['items'];
    if (rawItems is! List) {
      _lastLoadedItems = const [];
      return const [];
    }

    final parsed = <CartItemModel>[];
    for (final entry in rawItems) {
      if (entry is Map<String, dynamic>) {
        final productMap = entry['product'];
        final product = productMap is Map<String, dynamic>
            ? ProductModel.fromMap(productMap)
            : ProductModel(
                idProduct: entry['id_product']?.toString() ?? '',
                idCategory: '',
                productName: 'Produk tidak tersedia',
                price: (entry['unit_price'] as num?)?.toInt() ?? 0,
                stock: 0,
                sizes: entry['selected_size']?.toString() ?? '',
                colors: entry['selected_color']?.toString() ?? '',
                description: '',
                imageUrl: '',
                isAvailable: false,
                updatedAt: DateTime.now(),
              );
        parsed.add(CartItemModel.fromMap(entry, product: product));
      }
    }

    _lastLoadedItems = parsed;
    return parsed;
  }

  @override
  int getTotalQuantityForProduct(String userId, String idProduct) {
    return _lastLoadedItems
        .where((i) => i.idProduct == idProduct)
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
    final matchedVariant = product.findVariant(
      color: selectedColor,
      size: selectedSize,
    );

    final body = <String, dynamic>{
      'id_product': int.tryParse(product.idProduct) ?? product.idProduct,
      'selected_size': selectedSize,
      'selected_color': selectedColor,
      'quantity': quantity,
    };

    if (matchedVariant != null) {
      final parsedVarId = int.tryParse(matchedVariant.idVariant);
      if (parsedVarId != null) {
        body['id_variant'] = parsedVarId;
      }
    }

    final response = await apiClient.post('/cart/items', body: body);
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      final prodMap = data['product'];
      final freshProduct =
          prodMap is Map<String, dynamic> ? ProductModel.fromMap(prodMap) : product;
      return CartItemModel.fromMap(data, product: freshProduct);
    }

    throw const ApiException(
      statusCode: 500,
      message: 'Respons server saat menambahkan ke keranjang tidak valid.',
    );
  }

  @override
  Future<void> updateQuantity(
    String idCart,
    int newQuantity, {
    String? userId,
  }) async {
    await apiClient.patch(
      '/cart/items/$idCart',
      body: {'quantity': newQuantity},
    );
  }

  @override
  Future<void> removeFromCart(String idCart, {String? userId}) async {
    await apiClient.delete('/cart/items/$idCart');
  }

  @override
  Future<void> clearCart(String userId) async {
    await apiClient.delete('/cart');
    _lastLoadedItems = const [];
  }
}
