class ProductVariantModel {
  final String idVariant;
  final String idProduct;
  final String sku;
  final String size;
  final String color;
  final int stock;
  final int reservedStock;
  final int availableStock;
  final bool isActive;

  const ProductVariantModel({
    required this.idVariant,
    this.idProduct = '',
    this.sku = '',
    required this.size,
    required this.color,
    required this.stock,
    this.reservedStock = 0,
    int? availableStock,
    this.isActive = true,
  }) : availableStock = availableStock ?? (stock > reservedStock ? stock - reservedStock : 0);

  bool get isOutOfStock => !isActive || availableStock <= 0;

  String get displayLabel => '$color / $size';

  ProductVariantModel copyWith({
    String? idVariant,
    String? idProduct,
    String? sku,
    String? size,
    String? color,
    int? stock,
    int? reservedStock,
    int? availableStock,
    bool? isActive,
  }) {
    final nextStock = stock ?? this.stock;
    final nextReserved = reservedStock ?? this.reservedStock;
    return ProductVariantModel(
      idVariant: idVariant ?? this.idVariant,
      idProduct: idProduct ?? this.idProduct,
      sku: sku ?? this.sku,
      size: size ?? this.size,
      color: color ?? this.color,
      stock: nextStock,
      reservedStock: nextReserved,
      availableStock: availableStock ??
          (nextStock > nextReserved ? nextStock - nextReserved : 0),
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toApiPayload() {
    final map = <String, dynamic>{
      'size': size.trim(),
      'color': color.trim(),
      'stock': stock,
      'is_active': isActive,
    };
    final parsedId = int.tryParse(idVariant);
    if (parsedId != null && parsedId > 0) {
      map['id_variant'] = parsedId;
    }
    if (sku.trim().isNotEmpty) {
      map['sku'] = sku.trim();
    }
    return map;
  }

  factory ProductVariantModel.fromMap(Map<String, dynamic> map) {
    final stock = (map['stock'] as num?)?.toInt() ?? 0;
    final reserved = (map['reserved_stock'] as num?)?.toInt() ?? 0;
    final available = (map['available_stock'] as num?)?.toInt() ??
        (stock > reserved ? stock - reserved : 0);
    return ProductVariantModel(
      idVariant: map['id_variant']?.toString() ?? '',
      idProduct: map['id_product']?.toString() ?? '',
      sku: map['sku']?.toString() ?? '',
      size: map['size']?.toString() ?? 'One Size',
      color: map['color']?.toString() ?? 'Default',
      stock: stock,
      reservedStock: reserved,
      availableStock: available,
      isActive: map['is_active'] == null
          ? true
          : (map['is_active'] == true || map['is_active'] == 1),
    );
  }
}

class StockAdjustmentModel {
  final String idAdjustment;
  final String idProduct;
  final String idVariant;
  final String? variantSku;
  final String? variantLabel;
  final String? adjustedByName;
  final int previousStock;
  final int newStock;
  final int delta;
  final String reason;
  final DateTime? createdAt;

  const StockAdjustmentModel({
    required this.idAdjustment,
    required this.idProduct,
    required this.idVariant,
    this.variantSku,
    this.variantLabel,
    this.adjustedByName,
    required this.previousStock,
    required this.newStock,
    required this.delta,
    required this.reason,
    this.createdAt,
  });

  factory StockAdjustmentModel.fromMap(Map<String, dynamic> map) {
    return StockAdjustmentModel(
      idAdjustment: map['id_adjustment']?.toString() ?? '',
      idProduct: map['id_product']?.toString() ?? '',
      idVariant: map['id_variant']?.toString() ?? '',
      variantSku: map['variant_sku']?.toString(),
      variantLabel: map['variant_label']?.toString(),
      adjustedByName: map['adjusted_by_name']?.toString(),
      previousStock: (map['previous_stock'] as num?)?.toInt() ?? 0,
      newStock: (map['new_stock'] as num?)?.toInt() ?? 0,
      delta: (map['delta'] as num?)?.toInt() ?? 0,
      reason: map['reason']?.toString() ?? '',
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
    );
  }
}

class AdminInventorySummary {
  final int totalProducts;
  final int activeProducts;
  final int inactiveProducts;
  final int outOfStockProducts;

  const AdminInventorySummary({
    this.totalProducts = 0,
    this.activeProducts = 0,
    this.inactiveProducts = 0,
    this.outOfStockProducts = 0,
  });

  factory AdminInventorySummary.fromMap(Map<String, dynamic> map) {
    return AdminInventorySummary(
      totalProducts: (map['total_products'] as num?)?.toInt() ?? 0,
      activeProducts: (map['active_products'] as num?)?.toInt() ?? 0,
      inactiveProducts: (map['inactive_products'] as num?)?.toInt() ?? 0,
      outOfStockProducts: (map['out_of_stock_products'] as num?)?.toInt() ?? 0,
    );
  }
}

class UploadedProductImageResult {
  final String filename;
  final String path;
  final String imageUrl;

  const UploadedProductImageResult({
    required this.filename,
    required this.path,
    required this.imageUrl,
  });
}
