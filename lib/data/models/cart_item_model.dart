import 'product_model.dart';

class CartItemModel {
  final String idCart;
  final String idUser;
  final String idProduct;
  final String selectedSize;
  final String selectedColor;
  final int quantity;
  final DateTime addedAt;

  // Embedded product model untuk kemudahan presentasi UI
  final ProductModel product;

  const CartItemModel({
    required this.idCart,
    required this.idUser,
    required this.idProduct,
    required this.selectedSize,
    required this.selectedColor,
    required this.quantity,
    required this.addedAt,
    required this.product,
  });

  int get totalPrice => product.price * quantity;

  String get formattedTotalPrice {
    final str = totalPrice.toString();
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

  CartItemModel copyWith({
    String? idCart,
    String? idUser,
    String? idProduct,
    String? selectedSize,
    String? selectedColor,
    int? quantity,
    DateTime? addedAt,
    ProductModel? product,
  }) {
    return CartItemModel(
      idCart: idCart ?? this.idCart,
      idUser: idUser ?? this.idUser,
      idProduct: idProduct ?? this.idProduct,
      selectedSize: selectedSize ?? this.selectedSize,
      selectedColor: selectedColor ?? this.selectedColor,
      quantity: quantity ?? this.quantity,
      addedAt: addedAt ?? this.addedAt,
      product: product ?? this.product,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id_cart': idCart,
      'id_user': idUser,
      'id_product': idProduct,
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
    return CartItemModel(
      idCart: map['id_cart'] as String? ?? '',
      idUser: map['id_user'] as String? ?? '',
      idProduct: map['id_product'] as String? ?? '',
      selectedSize: map['selected_size'] as String? ?? '',
      selectedColor: map['selected_color'] as String? ?? '',
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      addedAt: map['added_at'] != null
          ? DateTime.tryParse(map['added_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      product: product,
    );
  }
}
