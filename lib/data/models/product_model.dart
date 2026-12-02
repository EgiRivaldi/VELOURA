class ProductModel {
  final String idProduct;
  final String idCategory;
  final String productName;
  final int price;
  final int stock;
  final String sizes;
  final String colors;
  final String description;
  final String imageUrl;
  final bool isAvailable;
  final DateTime updatedAt;

  // =========================================================================
  // FIELD TAMBAHAN UNTUK PRESENTASI UI / DEMO DEVELOPMENT:
  // PERHATIAN (Audit Arsitektur): 5 field berikut ini BELUM ADA di skema
  // fisik tabel MySQL 'products' pada db_twinslady:
  // 1. originalPrice  -> simulasi harga coret untuk kalkulasi diskon
  // 2. rating         -> simulasi rating bintang (4.7 - 4.9)
  // 3. reviewCount    -> simulasi jumlah ulasan pembeli
  // 4. isPopular      -> penanda rekomendasi di beranda
  // 5. categoryName   -> nama kategori (diperoleh via JOIN tabel categories)
  // Seluruh data harga, ulasan, dan stok demo ini murni data simulasi
  // dan BUKAN merupakan data inventaris riil toko fisik Twinslady.
  // =========================================================================
  final String? categoryName;
  final int? originalPrice;
  final double rating;
  final int reviewCount;
  final bool isPopular;

  const ProductModel({
    required this.idProduct,
    required this.idCategory,
    required this.productName,
    required this.price,
    required this.stock,
    required this.sizes,
    required this.colors,
    required this.description,
    required this.imageUrl,
    this.isAvailable = true,
    required this.updatedAt,
    this.categoryName,
    this.originalPrice,
    this.rating = 4.8,
    this.reviewCount = 120,
    this.isPopular = false,
  });

  /// Daftar ukuran hasil pemecahan string `sizes`.
  /// Catatan Arsitektur: Database saat ini menyimpan ukuran sebagai string berpemisah koma.
  List<String> get sizeList {
    if (sizes.trim().isEmpty) return ['One Size'];
    final list = sizes
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return list.isEmpty ? ['One Size'] : list;
  }

  /// Daftar warna hasil pemecahan string `colors`.
  /// Catatan Arsitektur: Database saat ini menyimpan warna sebagai string berpemisah koma.
  List<String> get colorList {
    if (colors.trim().isEmpty) return ['Default'];
    final list = colors
        .split(',')
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    return list.isEmpty ? ['Default'] : list;
  }

  /// Status stok habis: apabila stok <= 0 atau flag isAvailable bernilai false.
  /// Catatan Keterbatasan: Stok dicatat secara total per produk, bukan per kombinasi varian warna/ukuran.
  bool get isOutOfStock => stock <= 0 || !isAvailable;

  /// Memeriksa apakah produk sedang memiliki potongan diskon promosi
  bool get hasDiscount => originalPrice != null && originalPrice! > price;

  /// Menghitung persentase diskon
  int get discountPercentage {
    if (!hasDiscount) return 0;
    return (((originalPrice! - price) / originalPrice!) * 100).round();
  }

  /// Format harga Rupiah standar Indonesia
  String get formattedPrice {
    final str = price.toString();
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

  /// Format harga asli (sebelum promo jika ada)
  String? get formattedOriginalPrice {
    if (originalPrice == null || originalPrice! <= price) return null;
    final str = originalPrice.toString();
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

  ProductModel copyWith({
    String? idProduct,
    String? idCategory,
    String? productName,
    int? price,
    int? stock,
    String? sizes,
    String? colors,
    String? description,
    String? imageUrl,
    bool? isAvailable,
    DateTime? updatedAt,
    String? categoryName,
    int? originalPrice,
    double? rating,
    int? reviewCount,
    bool? isPopular,
  }) {
    return ProductModel(
      idProduct: idProduct ?? this.idProduct,
      idCategory: idCategory ?? this.idCategory,
      productName: productName ?? this.productName,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      sizes: sizes ?? this.sizes,
      colors: colors ?? this.colors,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      isAvailable: isAvailable ?? this.isAvailable,
      updatedAt: updatedAt ?? this.updatedAt,
      categoryName: categoryName ?? this.categoryName,
      originalPrice: originalPrice ?? this.originalPrice,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      isPopular: isPopular ?? this.isPopular,
    );
  }

  /// Serialisasi murni ke 11 kolom fisik tabel MySQL 'products'
  Map<String, dynamic> toMap() {
    return {
      'id_product': idProduct,
      'id_category': idCategory,
      'product_name': productName,
      'price': price,
      'stock': stock,
      'sizes': sizes,
      'colors': colors,
      'description': description,
      'image_url': imageUrl,
      'is_available': isAvailable ? 1 : 0,
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  /// Serialisasi demo mencakup field simulasi UI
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
    return ProductModel(
      idProduct: map['id_product'] as String? ?? '',
      idCategory: map['id_category'] as String? ?? '',
      productName: map['product_name'] as String? ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      stock: (map['stock'] as num?)?.toInt() ?? 0,
      sizes: map['sizes'] as String? ?? '',
      colors: map['colors'] as String? ?? '',
      description: map['description'] as String? ?? '',
      imageUrl: map['image_url'] as String? ?? '',
      isAvailable: map['is_available'] == 1 || map['is_available'] == true,
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
