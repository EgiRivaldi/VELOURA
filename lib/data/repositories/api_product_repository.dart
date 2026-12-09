import 'dart:typed_data';
import '../../core/network/api_client.dart';
import '../models/product_model.dart';
import '../models/product_variant_model.dart';
import 'product_repository.dart';

/// Implementasi repository produk dan inventori nyata berbasis Laravel REST API + MariaDB.
/// Tidak pernah fallback ke produk dummy apabila backend gagal dihubungi.
class ApiProductRepository implements ProductRepository {
  final ApiClient apiClient;
  final Map<String, ProductModel> _lastSeenById = {};

  ApiProductRepository({required this.apiClient});

  String _buildQuery(Map<String, String> params) {
    if (params.isEmpty) return '';
    return '?${Uri(queryParameters: params).query}';
  }

  String _normalizeSort(String? sortBy) {
    switch (sortBy) {
      case 'price_asc':
        return 'price_asc';
      case 'price_desc':
        return 'price_desc';
      case 'stock_asc':
        return 'stock_asc';
      case 'stock_desc':
        return 'stock_desc';
      case 'newest':
      case 'latest':
      default:
        return 'latest';
    }
  }

  void _cacheProducts(List<ProductModel> products) {
    for (final product in products) {
      _lastSeenById[product.idProduct] = product;
    }
  }

  @override
  Future<List<ProductModel>> getProducts({
    String? categoryId,
    String? query,
    String? sortBy,
    bool? inStockOnly,
    int page = 1,
    int perPage = 24,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'per_page': perPage.clamp(1, 50).toString(),
      'sort_by': _normalizeSort(sortBy),
    };

    if (categoryId != null &&
        categoryId.trim().isNotEmpty &&
        categoryId != 'all' &&
        categoryId != 'Semua') {
      final trimmed = categoryId.trim();
      if (int.tryParse(trimmed) != null) {
        params['category_id'] = trimmed;
      } else {
        params['category'] = trimmed;
      }
    }

    if (query != null && query.trim().isNotEmpty) {
      params['search'] = query.trim();
    }

    if (inStockOnly == true) {
      params['in_stock'] = 'true';
    }

    final response = await apiClient.get('/products${_buildQuery(params)}');
    final rawList = response['data'];
    if (rawList is! List) return const [];

    final products = rawList
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromMap)
        .toList(growable: false);
    _cacheProducts(products);
    return products;
  }

  @override
  Future<ProductModel?> getProductById(String idProduct) async {
    try {
      final response = await apiClient.get('/products/$idProduct');
      final data = response['data'];
      if (data is Map<String, dynamic>) {
        final product = ProductModel.fromMap(data);
        _lastSeenById[product.idProduct] = product;
        return product;
      }
      return null;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<List<ProductModel>> getLatestProducts({int limit = 6}) async {
    return getProducts(sortBy: 'latest', perPage: limit.clamp(1, 50));
  }

  @override
  Future<List<ProductModel>> getRecommendedProducts({int limit = 6}) async {
    // Tanpa fake popularity/rating: tampilkan produk tersedia terbaru dari database nyata
    return getProducts(
      sortBy: 'latest',
      inStockOnly: true,
      perPage: limit.clamp(1, 50),
    );
  }

  @override
  Future<AdminProductsPageResult> getAdminProducts({
    String? categoryId,
    String? query,
    String status = 'all',
    String stockStatus = 'all',
    String sortBy = 'latest',
    int page = 1,
    int perPage = 50,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'per_page': perPage.clamp(1, 50).toString(),
      'status': status,
      'stock_status': stockStatus,
      'sort_by': _normalizeSort(sortBy),
    };

    if (categoryId != null &&
        categoryId.trim().isNotEmpty &&
        categoryId != 'all' &&
        categoryId != 'Semua' &&
        int.tryParse(categoryId.trim()) != null) {
      params['category_id'] = categoryId.trim();
    }

    if (query != null && query.trim().isNotEmpty) {
      params['search'] = query.trim();
    }

    final response =
        await apiClient.get('/admin/products${_buildQuery(params)}');
    final rawList = response['data'];
    final products = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(ProductModel.fromMap)
            .toList(growable: false)
        : const <ProductModel>[];
    _cacheProducts(products);

    final summaryMap = response['summary'];
    final summary = summaryMap is Map<String, dynamic>
        ? AdminInventorySummary.fromMap(summaryMap)
        : AdminInventorySummary(
            totalProducts: products.length,
            activeProducts: products.where((p) => p.isAvailable).length,
            inactiveProducts: products.where((p) => !p.isAvailable).length,
            outOfStockProducts: products
                .where((p) => p.isAvailable && p.effectiveAvailableStock <= 0)
                .length,
          );

    final meta = response['meta'];
    final currentPage = meta is Map<String, dynamic>
        ? ((meta['current_page'] as num?)?.toInt() ?? 1)
        : 1;
    final lastPage = meta is Map<String, dynamic>
        ? ((meta['last_page'] as num?)?.toInt() ?? 1)
        : 1;
    final total = meta is Map<String, dynamic>
        ? ((meta['total'] as num?)?.toInt() ?? products.length)
        : products.length;

    return AdminProductsPageResult(
      products: products,
      summary: summary,
      currentPage: currentPage,
      lastPage: lastPage,
      total: total,
    );
  }

  @override
  Future<ProductModel?> getAdminProductById(String idProduct) async {
    try {
      final response = await apiClient.get('/admin/products/$idProduct');
      final data = response['data'];
      if (data is Map<String, dynamic>) {
        final product = ProductModel.fromMap(data);
        _lastSeenById[product.idProduct] = product;
        return product;
      }
      return null;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Map<String, dynamic> _buildProductPayload(ProductModel product) {
    final parsedCategoryId = int.tryParse(product.idCategory);
    final payload = <String, dynamic>{
      'id_category': parsedCategoryId ?? product.idCategory,
      'product_name': product.productName.trim(),
      'price': product.price,
      'original_price':
          (product.originalPrice != null && product.originalPrice! > product.price)
              ? product.originalPrice
              : null,
      'description': product.description.trim(),
      'is_available': product.isAvailable,
    };

    if (product.imageUrl.trim().isNotEmpty) {
      payload['image_url'] = product.imageUrl.trim();
    }

    if (product.variants.isNotEmpty) {
      payload['variants'] =
          product.variants.map((v) => v.toApiPayload()).toList(growable: false);
    } else {
      payload['stock'] = product.stock;
      payload['sizes'] = product.sizes;
      payload['colors'] = product.colors;
    }

    return payload;
  }

  @override
  Future<ProductModel> addProduct(ProductModel product) async {
    final response = await apiClient.post(
      '/admin/products',
      body: _buildProductPayload(product),
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      final created = ProductModel.fromMap(data);
      _lastSeenById[created.idProduct] = created;
      return created;
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons server saat menyimpan produk tidak valid.',
    );
  }

  @override
  Future<ProductModel> updateProduct(ProductModel product) async {
    final response = await apiClient.put(
      '/admin/products/${product.idProduct}',
      body: _buildProductPayload(product),
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      final updated = ProductModel.fromMap(data);
      _lastSeenById[updated.idProduct] = updated;
      return updated;
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons server saat memperbarui produk tidak valid.',
    );
  }

  @override
  Future<ProductModel> updateProductStatus(
    String idProduct,
    bool isAvailable,
  ) async {
    final response = await apiClient.patch(
      '/admin/products/$idProduct/status',
      body: {'is_available': isAvailable},
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      final updated = ProductModel.fromMap(data);
      _lastSeenById[updated.idProduct] = updated;
      return updated;
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons server saat mengubah status produk tidak valid.',
    );
  }

  @override
  Future<void> deleteProduct(String idProduct) async {
    await apiClient.delete('/admin/products/$idProduct');
  }

  @override
  Future<UploadedProductImageResult> uploadProductImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    final response = await apiClient.postMultipart(
      '/admin/uploads/product-image',
      fieldName: 'image',
      bytes: bytes,
      filename: filename,
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return UploadedProductImageResult(
        filename: data['filename']?.toString() ?? filename,
        path: data['path']?.toString() ?? '',
        imageUrl: data['image_url']?.toString() ?? '',
      );
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons unggah foto produk tidak valid.',
    );
  }

  @override
  Future<ProductVariantModel> adjustVariantStock({
    required String idVariant,
    required int newStock,
    int? expectedStock,
    required String reason,
  }) async {
    final body = <String, dynamic>{
      'new_stock': newStock,
      'reason': reason.trim(),
    };
    if (expectedStock != null) {
      body['expected_stock'] = expectedStock;
    }

    final response = await apiClient.post(
      '/admin/variants/$idVariant/adjust-stock',
      body: body,
    );
    final data = response['data'];
    if (data is Map<String, dynamic> && data['variant'] is Map<String, dynamic>) {
      return ProductVariantModel.fromMap(
        data['variant'] as Map<String, dynamic>,
      );
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons penyesuaian stok tidak valid.',
    );
  }

  // Helpers baca-saja dari snapshot backend; pengurangan/reservasi stok
  // tidak pernah dilakukan di Flutter secara independen pada mode API.
  @override
  int getAvailableStock(String idProduct) =>
      _lastSeenById[idProduct]?.effectiveAvailableStock ?? 0;

  @override
  int getReservedStock(String idProduct) =>
      _lastSeenById[idProduct]?.reservedStock ?? 0;

  @override
  bool reserveStock(String idProduct, int quantity) => false;

  @override
  void releaseReservedStock(String idProduct, int quantity) {}

  @override
  void confirmSoldStock(String idProduct, int quantity) {}
}
