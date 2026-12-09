import 'product_model.dart';

class CartItemModel {
  final String idCart;
  final String idUser;
  final String idProduct;
  final String? idVariant;
  final String selectedSize;
  final String selectedColor;
  final int quantity;
  final int? availableStock;
  final bool isAvailable;
  final bool priceChanged;
  final int? previousUnitPrice;
  final List<String> issues;
  final DateTime addedAt;

  // Embedded product model untuk presentasi UI
  final ProductModel product;

  const CartItemModel({
    required this.idCart,
    required this.idUser,
    required this.idProduct,
    this.idVariant,
    required this.selectedSize,
    required this.selectedColor,
    required this.quantity,
    this.availableStock,
    this.isAvailable = true,
    this.priceChanged = false,
    this.previousUnitPrice,
    this.issues = const [],
    required this.addedAt,
    required this.product,
  });

  int get effectiveAvailableStock =>
      availableStock ?? product.effectiveAvailableStock;

  int get totalPrice => product.price * quantity;

  String get formattedTotalPrice => ProductModel.formatRupiah(totalPrice);

  CartItemModel copyWith({
    String? idCart,
    String? idUser,
    String? idProduct,
    String? idVariant,
    String? selectedSize,
    String? selectedColor,
    int? quantity,
    int? availableStock,
    bool? isAvailable,
    bool? priceChanged,
    int? previousUnitPrice,
    List<String>? issues,
    DateTime? addedAt,
    ProductModel? product,
  }) {
    return CartItemModel(
      idCart: idCart ?? this.idCart,
      idUser: idUser ?? this.idUser,
      idProduct: idProduct ?? this.idProduct,
      idVariant: idVariant ?? this.idVariant,
      selectedSize: selectedSize ?? this.selectedSize,
      selectedColor: selectedColor ?? this.selectedColor,
      quantity: quantity ?? this.quantity,
      availableStock: availableStock ?? this.availableStock,
      isAvailable: isAvailable ?? this.isAvailable,
      priceChanged: priceChanged ?? this.priceChanged,
      previousUnitPrice: previousUnitPrice ?? this.previousUnitPrice,
      issues: issues ?? this.issues,
      addedAt: addedAt ?? this.addedAt,
      product: product ?? this.product,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_cart': idCart,
      'id_user': idUser,
      'id_product': idProduct,
      if (idVariant != null) 'id_variant': idVariant,
      'selected_size': selectedSize,
      'selected_color': selectedColor,
      'quantity': quantity,
      'added_at': addedAt.toIso8601String(),
    };
  }

  factory CartItemModel.fromMap(
    Map<String, dynamic> map, {
    required ProductModel product,
  }) {
    final rawIssues = map['issues'];
    final parsedIssues = rawIssues is List
        ? rawIssues.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    return CartItemModel(
      idCart: map['id_cart']?.toString() ?? '',
      idUser: map['id_user']?.toString() ?? '',
      idProduct: map['id_product']?.toString() ?? '',
      idVariant: map['id_variant']?.toString(),
      selectedSize: map['selected_size']?.toString() ?? '',
      selectedColor: map['selected_color']?.toString() ?? '',
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      availableStock: (map['available_stock'] as num?)?.toInt(),
      isAvailable: map['is_available'] == null
          ? true
          : (map['is_available'] == true || map['is_available'] == 1),
      priceChanged: map['price_changed'] == true || map['price_changed'] == 1,
      previousUnitPrice: (map['previous_unit_price'] as num?)?.toInt(),
      issues: parsedIssues,
      addedAt: map['added_at'] != null
          ? DateTime.tryParse(map['added_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      product: product,
    );
  }
}
