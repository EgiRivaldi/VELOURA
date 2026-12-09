import 'product_variant_model.dart';

class ProductModel {
  final String idProduct;
  final String idCategory;
  final String productName;
  final int price;
  final int stock;
  final int reservedStock;
  final int availableStock;
  final String sizes;
  final String colors;
  final String description;
  final String imageUrl;
  final bool isAvailable;
  final DateTime updatedAt;
  final DateTime? createdAt;

  final String? categoryName;
  final int? originalPrice;
  final List<ProductVariantModel> variants;
  final bool hasOrderHistory;
  final List<StockAdjustmentModel> recentStockAdjustments;

  /// Field ulasan opsional: bernilai null pada data katalog operasional nyata
  /// hingga modul ulasan resmi tersedia. Tidak pernah diisi nilai dummy otomatis.
  final double? rating;
  final int? reviewCount;
  final bool isPopular;

  const ProductModel({
    required this.idProduct,
    required this.idCategory,
    required this.productName,
    required this.price,
    required this.stock,
    this.reservedStock = 0,
    int? availableStock,
    required this.sizes,
    required this.colors,
    required this.description,
    required this.imageUrl,
    this.isAvailable = true,
    required this.updatedAt,
    this.createdAt,
    this.categoryName,
    this.originalPrice,
    this.variants = const [],
    this.hasOrderHistory = false,
    this.recentStockAdjustments = const [],
    this.rating,
    this.reviewCount,
    this.isPopular = false,
  }) : availableStock =
            availableStock ?? (stock > reservedStock ? stock - reservedStock : 0);

  List<ProductVariantModel> get activeVariants =>
      variants.where((v) => v.isActive).toList(growable: false);

  bool get hasRealRating => rating != null && rating! > 0;

  /// Daftar ukuran: diprioritaskan dari varian aktif jika tersedia, fallback ke string CSV.
  List<String> get sizeList {
    final active = activeVariants;
    if (active.isNotEmpty) {
      final seen = <String>[];
      for (final v in active) {
        final s = v.size.trim();
        if (s.isNotEmpty && !seen.contains(s)) {
          seen.add(s);
        }
      }
      if (seen.isNotEmpty) return seen;
    }

    if (sizes.trim().isEmpty) return ['One Size'];
    final list = sizes
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return list.isEmpty ? ['One Size'] : list;
  }

  /// Daftar warna: diprioritaskan dari varian aktif jika tersedia, fallback ke string CSV.
  List<String> get colorList {
    final active = activeVariants;
    if (active.isNotEmpty) {
      final seen = <String>[];
      for (final v in active) {
        final c = v.color.trim();
        if (c.isNotEmpty && !seen.contains(c)) {
          seen.add(c);
        }
      }
      if (seen.isNotEmpty) return seen;
    }

    if (colors.trim().isEmpty) return ['Default'];
    final list = colors
        .split(',')
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    return list.isEmpty ? ['Default'] : list;
  }

  /// Cari varian aktif berdasarkan kombinasi warna dan ukuran.
  ProductVariantModel? findVariant({
    required String color,
    required String size,
  }) {
    final targetColor = color.trim().toLowerCase();
    final targetSize = size.trim().toLowerCase();
    for (final v in activeVariants) {
      if (v.color.trim().toLowerCase() == targetColor &&
          v.size.trim().toLowerCase() == targetSize) {
        return v;
      }
    }
    return null;
  }

  /// Stok tersedia efektif: mengikuti varian aktif apabila ada, atau availableStock produk.
  int get effectiveAvailableStock {
    final active = activeVariants;
    if (active.isNotEmpty) {
      return active.fold<int>(0, (sum, v) => sum + v.availableStock);
    }
    return availableStock;
  }

  /// Status stok habis: apabila stok tersedia efektif <= 0 atau produk nonaktif.
  bool get isOutOfStock => effectiveAvailableStock <= 0 || !isAvailable;

  /// Memeriksa apakah produk memiliki harga diskon nyata dari database.
  bool get hasDiscount => originalPrice != null && originalPrice! > price;

  int get discountPercentage {
    if (!hasDiscount) return 0;
    return (((originalPrice! - price) / originalPrice!) * 100).round();
  }

  static String formatRupiah(int amount) {
    final negative = amount < 0;
    final str = amount.abs().toString();
    final buffer = StringBuffer();
    int count = 0;
    for (int i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i > 0) {
        buffer.write('.');
      }
    }
    final formatted = buffer.toString().split('').reversed.join();
    return '${negative ? '-' : ''}Rp $formatted';
  }

  String get formattedPrice => formatRupiah(price);

  String? get formattedOriginalPrice {
    if (originalPrice == null || originalPrice! <= price) return null;
    return formatRupiah(originalPrice!);
  }

  ProductModel copyWith({
    String? idProduct,
    String? idCategory,
    String? productName,
    int? price,
    int? stock,
    int? reservedStock,
    int? availableStock,
    String? sizes,
    String? colors,
    String? description,
    String? imageUrl,
    bool? isAvailable,
    DateTime? updatedAt,
    DateTime? createdAt,
    String? categoryName,
    int? originalPrice,
    bool clearOriginalPrice = false,
    List<ProductVariantModel>? variants,
    bool? hasOrderHistory,
    List<StockAdjustmentModel>? recentStockAdjustments,
    double? rating,
    int? reviewCount,
    bool? isPopular,
  }) {
    final nextStock = stock ?? this.stock;
    final nextReserved = reservedStock ?? this.reservedStock;
    return ProductModel(
      idProduct: idProduct ?? this.idProduct,
      idCategory: idCategory ?? this.idCategory,
      productName: productName ?? this.productName,
      price: price ?? this.price,
      stock: nextStock,
      reservedStock: nextReserved,
      availableStock: availableStock ??
          (nextStock > nextReserved ? nextStock - nextReserved : 0),
      sizes: sizes ?? this.sizes,
      colors: colors ?? this.colors,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      isAvailable: isAvailable ?? this.isAvailable,
      updatedAt: updatedAt ?? this.updatedAt,
      createdAt: createdAt ?? this.createdAt,
      categoryName: categoryName ?? this.categoryName,
      originalPrice:
          clearOriginalPrice ? null : (originalPrice ?? this.originalPrice),
      variants: variants ?? this.variants,
      hasOrderHistory: hasOrderHistory ?? this.hasOrderHistory,
      recentStockAdjustments:
          recentStockAdjustments ?? this.recentStockAdjustments,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      isPopular: isPopular ?? this.isPopular,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_product': idProduct,
      'id_category': idCategory,
      'product_name': productName,
      'price': price,
      'original_price': originalPrice,
      'stock': stock,
      'sizes': sizes,
      'colors': colors,
      'description': description,
      'image_url': imageUrl,
      'is_available': isAvailable ? 1 : 0,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toDemoMap() {
    final map = toMap();
    map.addAll({
      'category_name': categoryName,
      'original_price': originalPrice,
      'rating': rating,
      'review_count': reviewCount,
      'is_popular': isPopular ? 1 : 0,
    });
    return map;
  }

  factory ProductModel.fromMap(Map<String, dynamic> map) {
    final rawVariants = map['variants'];
    final parsedVariants = <ProductVariantModel>[];
    if (rawVariants is List) {
      for (final item in rawVariants) {
        if (item is Map<String, dynamic>) {
          parsedVariants.add(ProductVariantModel.fromMap(item));
        }
      }
    }

    final rawAdjustments = map['recent_stock_adjustments'];
    final parsedAdjustments = <StockAdjustmentModel>[];
    if (rawAdjustments is List) {
      for (final item in rawAdjustments) {
        if (item is Map<String, dynamic>) {
          parsedAdjustments.add(StockAdjustmentModel.fromMap(item));
        }
      }
    }

    final stock = (map['stock'] as num?)?.toInt() ?? 0;
    final reserved = (map['reserved_stock'] as num?)?.toInt() ?? 0;
    final available = (map['available_stock'] as num?)?.toInt() ??
        (stock > reserved ? stock - reserved : 0);

    return ProductModel(
      idProduct: map['id_product']?.toString() ?? '',
      idCategory: map['id_category']?.toString() ?? '',
      categoryName: map['category_name']?.toString(),
      productName: map['product_name']?.toString() ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      originalPrice: (map['original_price'] as num?)?.toInt(),
      stock: stock,
      reservedStock: reserved,
      availableStock: available,
      sizes: map['sizes']?.toString() ?? '',
      colors: map['colors']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      imageUrl: map['image_url']?.toString() ?? '',
      isAvailable: map['is_available'] == 1 || map['is_available'] == true,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      variants: parsedVariants,
      hasOrderHistory:
          map['has_order_history'] == true || map['has_order_history'] == 1,
      recentStockAdjustments: parsedAdjustments,
      rating: (map['rating'] as num?)?.toDouble(),
      reviewCount: (map['review_count'] as num?)?.toInt(),
      isPopular: map['is_popular'] == true || map['is_popular'] == 1,
    );
  }
}
