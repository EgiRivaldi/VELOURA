import 'package:flutter/foundation.dart';
import '../models/product_model.dart';
import '../models/product_variant_model.dart';

class AdminProductsPageResult {
  final List<ProductModel> products;
  final AdminInventorySummary summary;
  final int currentPage;
  final int lastPage;
  final int total;

  const AdminProductsPageResult({
    required this.products,
    required this.summary,
    this.currentPage = 1,
    this.lastPage = 1,
    this.total = 0,
  });
}

abstract class ProductRepository {
  Future<List<ProductModel>> getProducts({
    String? categoryId,
    String? query,
    String? sortBy, // 'latest', 'price_asc', 'price_desc'
    bool? inStockOnly,
    int page = 1,
    int perPage = 24,
  });
  Future<ProductModel?> getProductById(String idProduct);
  Future<List<ProductModel>> getLatestProducts({int limit = 6});
  Future<List<ProductModel>> getRecommendedProducts({int limit = 6});

  // Admin & Inventory operations
  Future<AdminProductsPageResult> getAdminProducts({
    String? categoryId,
    String? query,
    String status = 'all', // 'all', 'active', 'inactive'
    String stockStatus = 'all', // 'all', 'in_stock', 'out_of_stock', 'low_stock'
    String sortBy = 'latest',
    int page = 1,
    int perPage = 50,
  });
  Future<ProductModel?> getAdminProductById(String idProduct);
  Future<ProductModel> addProduct(ProductModel product);
  Future<ProductModel> updateProduct(ProductModel product);
  Future<ProductModel> updateProductStatus(String idProduct, bool isAvailable);
  Future<void> deleteProduct(String idProduct);
  Future<UploadedProductImageResult> uploadProductImage({
    required Uint8List bytes,
    required String filename,
  });
  Future<ProductVariantModel> adjustVariantStock({
    required String idVariant,
    required int newStock,
    int? expectedStock,
    required String reason,
  });

  // Tahap 3 (legacy local helpers for mock test fixtures; backend manages real stock)
  int getAvailableStock(String idProduct);
  int getReservedStock(String idProduct);
  bool reserveStock(String idProduct, int quantity);
  void releaseReservedStock(String idProduct, int quantity);
  void confirmSoldStock(String idProduct, int quantity);
}

/// Fixture produk khusus untuk automated tests / pengujian terisolasi.
/// Mode operasional menggunakan [ApiProductRepository] terhadap backend Laravel.
@visibleForTesting
class MockProductRepository implements ProductRepository {
  final Map<String, int> _reservedStock = {};

  @override
  int getAvailableStock(String idProduct) {
    final matches = _products.where((p) => p.idProduct == idProduct);
    if (matches.isEmpty) return 0;
    final product = matches.first;
    final reserved = _reservedStock[idProduct] ?? 0;
    final available = product.stock - reserved;
    return available > 0 ? available : 0;
  }

  @override
  int getReservedStock(String idProduct) {
    return _reservedStock[idProduct] ?? 0;
  }

  @override
  bool reserveStock(String idProduct, int quantity) {
    final available = getAvailableStock(idProduct);
    if (available >= quantity) {
      _reservedStock[idProduct] = (_reservedStock[idProduct] ?? 0) + quantity;
      return true;
    }
    return false;
  }

  @override
  void releaseReservedStock(String idProduct, int quantity) {
    final current = _reservedStock[idProduct] ?? 0;
    final updated = current - quantity;
    if (updated <= 0) {
      _reservedStock.remove(idProduct);
    } else {
      _reservedStock[idProduct] = updated;
    }
  }

  @override
  void confirmSoldStock(String idProduct, int quantity) {
    releaseReservedStock(idProduct, quantity);
    final index = _products.indexWhere((p) => p.idProduct == idProduct);
    if (index != -1) {
      final existing = _products[index];
      final newStock = (existing.stock - quantity).clamp(0, 999999);
      _products[index] = existing.copyWith(
        stock: newStock,
        isAvailable: newStock > 0,
      );
    }
  }

  final List<ProductModel> _products = [
    // === KATEGORI TAS (cat_tas) ===
    ProductModel(
      idProduct: 'prd_tas_01',
      idCategory: 'cat_tas',
      categoryName: 'Tas',
      productName: 'Claire Shoulder Bag Premium',
      price: 249000,
      originalPrice: 320000,
      stock: 12,
      sizes: 'One Size',
      colors: 'Hitam, Pink Salem, Krem, Maroon',
      description:
          'Shoulder bag elegan berbahan synthetic leather premium halus dan tebal. Dilengkapi tali rantai kombinasi kulit yang dapat diatur serta kompartemen luas untuk dompet, ponsel, dan kosmetik.',
      imageUrl: 'assets/images/placeholder_bag.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 1)),
      rating: 4.9,
      reviewCount: 148,
      isPopular: true,
    ),
    ProductModel(
      idProduct: 'prd_tas_02',
      idCategory: 'cat_tas',
      categoryName: 'Tas',
      productName: 'Audrey Tote Bag Minimalist',
      price: 289000,
      originalPrice: 350000,
      stock: 8,
      sizes: 'One Size',
      colors: 'Hitam, Cokelat Moka, Broken White',
      description:
          'Tote bag kapasitas besar cocok untuk bekerja, kuliah, maupun jalan-jalan santai. Muat laptop hingga 14 inch dengan resleting premium yang halus dan anti macet.',
      imageUrl: 'assets/images/placeholder_bag.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 2)),
      rating: 4.8,
      reviewCount: 96,
      isPopular: true,
    ),
    ProductModel(
      idProduct: 'prd_tas_03',
      idCategory: 'cat_tas',
      categoryName: 'Tas',
      productName: 'Bella Quilted Sling Bag',
      price: 199000,
      originalPrice: 249000,
      stock: 15,
      sizes: 'One Size',
      colors: 'Dusty Pink, Hitam Matte, Beige',
      description:
          'Sling bag motif quilted klasik dengan aksen kunci putar emas. Ukuran compact yang pas untuk hangout akhir pekan.',
      imageUrl: 'assets/images/placeholder_bag.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 3)),
      rating: 4.7,
      reviewCount: 82,
      isPopular: false,
    ),
    ProductModel(
      idProduct: 'prd_tas_04',
      idCategory: 'cat_tas',
      categoryName: 'Tas',
      productName: 'Rosie Crossbody Chic (Edisi Terbatas)',
      price: 269000,
      originalPrice: 310000,
      stock: 0, // Stok habis untuk pengujian state stok habis
      sizes: 'One Size',
      colors: 'Rose Gold, Hitam',
      description:
          'Tas selempang edisi terbatas dengan gantungan scarf satin feminin. Sangat dicari dan saat ini kehabisan stok fisik di toko VELOURA.',
      imageUrl: 'assets/images/placeholder_bag.png',
      isAvailable: false,
      updatedAt: DateTime.now().subtract(const Duration(days: 5)),
      rating: 4.9,
      reviewCount: 210,
      isPopular: false,
    ),

    // === KATEGORI SEPATU (cat_sepatu) ===
    ProductModel(
      idProduct: 'prd_spt_01',
      idCategory: 'cat_sepatu',
      categoryName: 'Sepatu',
      productName: 'Selena Pointed Heels 5cm',
      price: 319000,
      originalPrice: 420000,
      stock: 16,
      sizes: '36, 37, 38, 39, 40',
      colors: 'Pink Nude, Hitam Glossy, Broken White',
      description:
          'High heels dengan hak 5cm yang sangat kokoh dan empuk dipakai berjam-jam. Lapisan insole bantal ganda mencegah lecet di bagian tumit.',
      imageUrl: 'assets/images/placeholder_shoes.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 1)),
      rating: 4.9,
      reviewCount: 215,
      isPopular: true,
    ),
    ProductModel(
      idProduct: 'prd_spt_02',
      idCategory: 'cat_sepatu',
      categoryName: 'Sepatu',
      productName: 'Luna Chunky Loafers Korean',
      price: 299000,
      originalPrice: 380000,
      stock: 10,
      sizes: '36, 37, 38, 39, 40',
      colors: 'Hitam Pekat, Off White',
      description:
          'Sepatu loafers bergaya aesthetic Korea dengan sol platform ringan 3.5cm. Paduan sempurna untuk outfit kasual maupun semi-formal.',
      imageUrl: 'assets/images/placeholder_shoes.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 4)),
      rating: 4.8,
      reviewCount: 134,
      isPopular: true,
    ),
    ProductModel(
      idProduct: 'prd_spt_03',
      idCategory: 'cat_sepatu',
      categoryName: 'Sepatu',
      productName: 'Valerie Comfort Ballet Flats',
      price: 189000,
      originalPrice: 229000,
      stock: 22,
      sizes: '36, 37, 38, 39, 40, 41',
      colors: 'Dusty Pink, Krem, Hitam',
      description:
          'Sepatu flat lentur yang dapat ditekuk tanpa rusak. Menggunakan bahan busa lateks empuk yang memanjakan telapak kaki untuk jalan santai.',
      imageUrl: 'assets/images/placeholder_shoes.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 2)),
      rating: 4.7,
      reviewCount: 92,
      isPopular: false,
    ),

    // === KATEGORI SANDAL (cat_sandal) ===
    ProductModel(
      idProduct: 'prd_sdl_01',
      idCategory: 'cat_sandal',
      categoryName: 'Sandal',
      productName: 'Aurelia Strappy Flat Sandals',
      price: 159000,
      originalPrice: 199000,
      stock: 25,
      sizes: '36, 37, 38, 39, 40',
      colors: 'Pink Pastel, Krem Latte, Hitam',
      description:
          'Sandal tali silang bergaya chic kasual dengan sol karet anti licin. Tali lentur tidak membuat kaki kemerahan saat melangkah.',
      imageUrl: 'assets/images/placeholder_sandals.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 3)),
      rating: 4.8,
      reviewCount: 164,
      isPopular: true,
    ),
    ProductModel(
      idProduct: 'prd_sdl_02',
      idCategory: 'cat_sandal',
      categoryName: 'Sandal',
      productName: 'Chloe Mules Slip-On Sandal',
      price: 189000,
      originalPrice: 240000,
      stock: 14,
      sizes: '37, 38, 39, 40',
      colors: 'Maroon, Hitam, Krem Gold',
      description:
          'Sandal mules model tertutup depan berhiaskan aksen buckle emas premium. Cepat digunakan langsung selop, sangat anggun untuk acara santai.',
      imageUrl: 'assets/images/placeholder_sandals.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 5)),
      rating: 4.8,
      reviewCount: 79,
      isPopular: false,
    ),
    ProductModel(
      idProduct: 'prd_sdl_03',
      idCategory: 'cat_sandal',
      categoryName: 'Sandal',
      productName: 'Giselle Platform Wedges 4cm',
      price: 229000,
      originalPrice: 289000,
      stock: 18,
      sizes: '36, 37, 38, 39, 40',
      colors: 'Pink Blush, Cokelat Moka, Putih',
      description:
          'Wedges sandal tinggi 4cm super ringan dengan insole empuk. Memberikan siluet kaki lebih jenjang tanpa rasa pegal.',
      imageUrl: 'assets/images/placeholder_sandals.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 6)),
      rating: 4.9,
      reviewCount: 110,
      isPopular: true,
    ),

    // === KATEGORI DOMPET (cat_dompet) ===
    ProductModel(
      idProduct: 'prd_dmp_01',
      idCategory: 'cat_dompet',
      categoryName: 'Dompet',
      productName: 'Seraphina Long Zip Wallet',
      price: 139000,
      originalPrice: 185000,
      stock: 30,
      sizes: 'One Size',
      colors: 'Rose Pink, Hitam, Burgundy, Sage Green',
      description:
          'Dompet panjang berresleting keliling dengan 12 slot kartu, 3 sekat uang tunai, dan 1 kantong koin berresleting. Kulit sintetis tekstur saffiano anti gores.',
      imageUrl: 'assets/images/placeholder_wallet.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 1)),
      rating: 4.9,
      reviewCount: 230,
      isPopular: true,
    ),
    ProductModel(
      idProduct: 'prd_dmp_02',
      idCategory: 'cat_dompet',
      categoryName: 'Dompet',
      productName: 'Mini Folded Card Wallet',
      price: 89000,
      originalPrice: 120000,
      stock: 20,
      sizes: 'One Size',
      colors: 'Dusty Pink, Lilac, Hitam, Krem',
      description:
          'Dompet lipat mini ringkas berukuran saku. Dilengkapi slot kartu transparan untuk kartu identitas dan penjepit uang tunai praktis.',
      imageUrl: 'assets/images/placeholder_wallet.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 4)),
      rating: 4.7,
      reviewCount: 112,
      isPopular: false,
    ),
    ProductModel(
      idProduct: 'prd_dmp_03',
      idCategory: 'cat_dompet',
      categoryName: 'Dompet',
      productName: 'Clara Quilted Coin & Card Pouch',
      price: 99000,
      originalPrice: 135000,
      stock: 15,
      sizes: 'One Size',
      colors: 'Baby Pink, Hitam, Beige',
      description:
          'Pouch dompet mini motif jahitan quilting yang imut. Cocok untuk menyimpan koin, kunci kendaraan, serta kartu belanja utama.',
      imageUrl: 'assets/images/placeholder_wallet.png',
      isAvailable: true,
      updatedAt: DateTime.now().subtract(const Duration(days: 7)),
      rating: 4.8,
      reviewCount: 65,
      isPopular: false,
    ),
  ];

  @override
  Future<List<ProductModel>> getProducts({
    String? categoryId,
    String? query,
    String? sortBy,
    bool? inStockOnly,
    int page = 1,
    int perPage = 24,
  }) async {
    var list = _products.where((p) => p.isAvailable).toList();

    // Filter berdasarkan kategori (bila tidak kosong dan bukan 'all' / 'Semua')
    if (categoryId != null &&
        categoryId.isNotEmpty &&
        categoryId != 'all' &&
        categoryId != 'Semua') {
      list = list.where((p) {
        return p.idCategory.toLowerCase() == categoryId.toLowerCase() ||
            (p.categoryName?.toLowerCase() == categoryId.toLowerCase());
      }).toList();
    }

    if (inStockOnly == true) {
      list = list.where((p) => !p.isOutOfStock).toList();
    }

    // Filter pencarian query
    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list.where((p) {
        final nameMatch = p.productName.toLowerCase().contains(q);
        final catMatch = (p.categoryName?.toLowerCase().contains(q) ?? false);
        final descMatch = p.description.toLowerCase().contains(q);
        return nameMatch || catMatch || descMatch;
      }).toList();
    }

    // Sorting
    if (sortBy == 'price_asc') {
      list.sort((a, b) => a.price.compareTo(b.price));
    } else if (sortBy == 'price_desc') {
      list.sort((a, b) => b.price.compareTo(a.price));
    } else if (sortBy == 'popular') {
      list.sort((a, b) => (b.rating ?? 0).compareTo(a.rating ?? 0));
    } else {
      list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }

    return list;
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
    var list = List<ProductModel>.from(_products);

    if (categoryId != null &&
        categoryId.isNotEmpty &&
        categoryId != 'all' &&
        categoryId != 'Semua') {
      list = list.where((p) {
        return p.idCategory.toLowerCase() == categoryId.toLowerCase() ||
            (p.categoryName?.toLowerCase() == categoryId.toLowerCase());
      }).toList();
    }

    if (status == 'active') {
      list = list.where((p) => p.isAvailable).toList();
    } else if (status == 'inactive') {
      list = list.where((p) => !p.isAvailable).toList();
    }

    if (stockStatus == 'out_of_stock') {
      list = list.where((p) => p.effectiveAvailableStock <= 0).toList();
    } else if (stockStatus == 'in_stock') {
      list = list.where((p) => p.effectiveAvailableStock > 0).toList();
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      list = list.where((p) {
        return p.productName.toLowerCase().contains(q) ||
            (p.categoryName?.toLowerCase().contains(q) ?? false);
      }).toList();
    }

    final total = _products.length;
    final active = _products.where((p) => p.isAvailable).length;
    final inactive = total - active;
    final outOfStock = _products
        .where((p) => p.isAvailable && p.effectiveAvailableStock <= 0)
        .length;

    return AdminProductsPageResult(
      products: list,
      summary: AdminInventorySummary(
        totalProducts: total,
        activeProducts: active,
        inactiveProducts: inactive,
        outOfStockProducts: outOfStock,
      ),
      currentPage: 1,
      lastPage: 1,
      total: list.length,
    );
  }

  @override
  Future<ProductModel?> getAdminProductById(String idProduct) async {
    return getProductById(idProduct);
  }

  @override
  Future<ProductModel?> getProductById(String idProduct) async {
    try {
      return _products.firstWhere((p) => p.idProduct == idProduct);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<ProductModel>> getLatestProducts({int limit = 6}) async {
    final sorted = _products.where((p) => p.isAvailable).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return sorted.take(limit).toList();
  }

  @override
  Future<List<ProductModel>> getRecommendedProducts({int limit = 6}) async {
    return _products
        .where((p) => p.isAvailable && p.isPopular)
        .take(limit)
        .toList();
  }

  @override
  Future<ProductModel> addProduct(ProductModel product) async {
    _products.insert(0, product);
    return product;
  }

  @override
  Future<ProductModel> updateProduct(ProductModel product) async {
    final index = _products.indexWhere((p) => p.idProduct == product.idProduct);
    if (index != -1) {
      _products[index] = product;
    }
    return product;
  }

  @override
  Future<ProductModel> updateProductStatus(
    String idProduct,
    bool isAvailable,
  ) async {
    final index = _products.indexWhere((p) => p.idProduct == idProduct);
    if (index == -1) {
      throw StateError('Produk tidak ditemukan');
    }
    final updated = _products[index].copyWith(isAvailable: isAvailable);
    _products[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteProduct(String idProduct) async {
    final index = _products.indexWhere((p) => p.idProduct == idProduct);
    if (index != -1) {
      _products[index] = _products[index].copyWith(isAvailable: false);
    }
  }

  @override
  Future<UploadedProductImageResult> uploadProductImage({
    required Uint8List bytes,
    required String filename,
  }) async {
    return UploadedProductImageResult(
      filename: filename,
      path: '/api/v1/media/products/$filename',
      imageUrl: 'assets/images/placeholder_bag.png',
    );
  }

  @override
  Future<ProductVariantModel> adjustVariantStock({
    required String idVariant,
    required int newStock,
    int? expectedStock,
    required String reason,
  }) async {
    for (int i = 0; i < _products.length; i++) {
      final p = _products[i];
      final vIdx = p.variants.indexWhere((v) => v.idVariant == idVariant);
      if (vIdx != -1) {
        final updatedVariant = p.variants[vIdx].copyWith(stock: newStock);
        final nextVariants = List<ProductVariantModel>.from(p.variants);
        nextVariants[vIdx] = updatedVariant;
        final totalStock = nextVariants
            .where((v) => v.isActive)
            .fold<int>(0, (sum, v) => sum + v.stock);
        _products[i] = p.copyWith(stock: totalStock, variants: nextVariants);
        return updatedVariant;
      }
    }
    throw StateError('Varian tidak ditemukan');
  }
}
