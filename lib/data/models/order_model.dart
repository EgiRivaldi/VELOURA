import 'cart_item_model.dart';
import 'gateway_payment_model.dart';

enum OrderStatus {
  menungguPembayaran,
  diproses,
  siapDiambil,
  selesai,
  dibatalkan,
  kedaluwarsa,
}

extension OrderStatusExtension on OrderStatus {
  String get code {
    switch (this) {
      case OrderStatus.menungguPembayaran:
        return 'menunggu_pembayaran';
      case OrderStatus.diproses:
        return 'diproses';
      case OrderStatus.siapDiambil:
        return 'siap_diambil';
      case OrderStatus.selesai:
        return 'selesai';
      case OrderStatus.dibatalkan:
        return 'dibatalkan';
      case OrderStatus.kedaluwarsa:
        return 'kedaluwarsa';
    }
  }

  String get label {
    switch (this) {
      case OrderStatus.menungguPembayaran:
        return 'Menunggu Pembayaran';
      case OrderStatus.diproses:
        return 'Diproses';
      case OrderStatus.siapDiambil:
        return 'Siap Diambil';
      case OrderStatus.selesai:
        return 'Selesai';
      case OrderStatus.dibatalkan:
        return 'Dibatalkan';
      case OrderStatus.kedaluwarsa:
        return 'Kedaluwarsa';
    }
  }

  static OrderStatus fromCode(String? code) {
    switch (code) {
      case 'menunggu_pembayaran':
      case 'Menunggu Pembayaran':
        return OrderStatus.menungguPembayaran;
      case 'dibayar':
      case 'diproses':
      case 'Diproses':
        return OrderStatus.diproses;
      case 'siap_diambil':
      case 'Siap Diambil':
        return OrderStatus.siapDiambil;
      case 'selesai':
      case 'Selesai':
        return OrderStatus.selesai;
      case 'dibatalkan':
      case 'Dibatalkan':
        return OrderStatus.dibatalkan;
      case 'kedaluwarsa':
      case 'Kedaluwarsa':
        return OrderStatus.kedaluwarsa;
      default:
        return OrderStatus.menungguPembayaran;
    }
  }
}

class OrderItemModel {
  // Kolom fisik tabel MySQL `order_items`:
  final String idOrderItem;
  final String idOrder;
  final String idProduct;
  final String selectedSize;
  final String selectedColor;
  final int quantity;
  final int priceAtPurchase;

  // Snapshot data produk untuk kemudahan UI (bukan kolom fisik utama MySQL order_items):
  final String productName;
  final String? categoryName;
  final String? imageUrl;

  const OrderItemModel({
    required this.idOrderItem,
    required this.idOrder,
    required this.idProduct,
    required this.selectedSize,
    required this.selectedColor,
    required this.quantity,
    required this.priceAtPurchase,
    this.productName = '',
    this.categoryName,
    this.imageUrl,
  });

  // Getter kompatibilitas Tahap 1 & 2
  int get price => priceAtPurchase;
  int get subtotal => priceAtPurchase * quantity;

  String get formattedPrice {
    final str = priceAtPurchase.toString();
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

  String get formattedSubtotal {
    final str = subtotal.toString();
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

  /// Mapping 7 kolom fisik MySQL tabel `order_items`
  Map<String, dynamic> toMap() {
    return {
      'id_order_item': idOrderItem,
      'id_order': idOrder,
      'id_product': idProduct,
      'selected_size': selectedSize,
      'selected_color': selectedColor,
      'quantity': quantity,
      'price_at_purchase': priceAtPurchase,
    };
  }

  /// Snapshot lengkap untuk kebutuhan demo in-memory
  Map<String, dynamic> toDemoMap() {
    return {
      ...toMap(),
      'product_name': productName,
      'category_name': categoryName,
      'image_url': imageUrl,
      'price': price,
      'subtotal': subtotal,
    };
  }

  factory OrderItemModel.fromCartItem({
    required String idOrderItem,
    required String idOrder,
    required CartItemModel cartItem,
  }) {
    return OrderItemModel(
      idOrderItem: idOrderItem,
      idOrder: idOrder,
      idProduct: cartItem.idProduct,
      productName: cartItem.product.productName,
      selectedSize: cartItem.selectedSize,
      selectedColor: cartItem.selectedColor,
      priceAtPurchase: cartItem.product.price,
      quantity: cartItem.quantity,
      categoryName: cartItem.product.categoryName,
      imageUrl: cartItem.product.imageUrl,
    );
  }

  factory OrderItemModel.fromMap(Map<String, dynamic> map) {
    final priceVal = map['price_at_purchase'] ?? map['price'] ?? 0;
    final qtyVal = map['quantity'] ?? 1;
    return OrderItemModel(
      idOrderItem: map['id_order_item']?.toString() ?? '',
      idOrder: map['id_order']?.toString() ?? '',
      idProduct: map['id_product']?.toString() ?? '',
      selectedSize: map['selected_size']?.toString() ?? 'One Size',
      selectedColor: map['selected_color']?.toString() ?? 'Default',
      quantity: qtyVal is int ? qtyVal : int.tryParse(qtyVal.toString()) ?? 1,
      priceAtPurchase: priceVal is int
          ? priceVal
          : int.tryParse(priceVal.toString()) ?? 0,
      productName: map['product_name']?.toString() ?? '',
      categoryName: map['category_name']?.toString(),
      imageUrl: map['image_url']?.toString(),
    );
  }
}

class OrderModel {
  // Kolom fisik tabel MySQL `orders`:
  final String idOrder;
  final String invoiceNumber;
  final String idUser;
  final int subtotalPrice;
  final int adminFee;
  final int grandTotal;
  final String? pickupCode;
  final OrderStatus orderStatus;
  final String? handledByAdmin;
  final DateTime orderDate;
  final DateTime? pickedUpAt;

  // Metadata transaksi Click & Collect & reservasi Phase 4:
  final String customerName;
  final String customerPhone;
  final String paymentMethod;
  final String paymentStatus; // 'unpaid', 'pending', 'paid', 'cancelled', 'expired'
  final String reservationStatus; // 'reserved', 'released', 'committed', 'expired'
  final DateTime? reservationExpiresAt;
  final String storeLocation;
  final String notes;
  final String? cancelReason;
  final DateTime? paidAt;
  final DateTime? readyAt;
  final DateTime? cancelledAt;
  final DateTime? expiredAt;
  final bool paymentGatewayReady;
  final String? paymentNotice;
  final bool canCancel;
  final bool canMarkReady;
  final bool pickupCodeRedeemed;
  final String? handledByAdminName;
  final bool isSandbox;
  final GatewayPaymentModel? gatewayPayment;
  final List<OrderItemModel> items;

  const OrderModel({
    required this.idOrder,
    required this.invoiceNumber,
    required this.idUser,
    required this.subtotalPrice,
    this.adminFee = 0,
    required this.grandTotal,
    this.pickupCode,
    required this.orderStatus,
    this.handledByAdmin,
    required this.orderDate,
    this.pickedUpAt,
    this.customerName = '',
    this.customerPhone = '',
    this.paymentMethod = 'QRIS',
    this.paymentStatus = 'unpaid',
    this.reservationStatus = 'reserved',
    this.reservationExpiresAt,
    this.storeLocation =
        'Konfigurasi alamat dan jam operasional toko belum diatur oleh pengelola.',
    this.notes = '',
    this.cancelReason,
    this.paidAt,
    this.readyAt,
    this.cancelledAt,
    this.expiredAt,
    this.paymentGatewayReady = false,
    this.paymentNotice,
    this.canCancel = false,
    this.canMarkReady = false,
    this.pickupCodeRedeemed = false,
    this.handledByAdminName,
    this.isSandbox = false,
    this.gatewayPayment,
    this.items = const [],
  });

  // Backward-compatibility getters
  String get orderNumber => invoiceNumber;
  int get totalAmount => grandTotal;
  OrderStatus get status => orderStatus;
  DateTime get createdAt => orderDate;
  DateTime? get completedAt => pickedUpAt;
  int get totalItemCount => items.fold(0, (sum, i) => sum + i.quantity);

  String get formattedSubtotal {
    final str = subtotalPrice.toString();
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

  String get formattedAdminFee {
    if (adminFee <= 0) return 'Gratis';
    final str = adminFee.toString();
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

  String get formattedTotalAmount {
    final str = grandTotal.toString();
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

  OrderModel copyWith({
    String? idOrder,
    String? invoiceNumber,
    String? idUser,
    int? subtotalPrice,
    int? adminFee,
    int? grandTotal,
    String? pickupCode,
    OrderStatus? orderStatus,
    String? handledByAdmin,
    DateTime? orderDate,
    DateTime? pickedUpAt,
    String? customerName,
    String? customerPhone,
    String? paymentMethod,
    String? paymentStatus,
    String? storeLocation,
    String? notes,
    DateTime? paidAt,
    DateTime? readyAt,
    List<OrderItemModel>? items,
    // Compatibility parameters
    String? orderNumber,
    int? totalAmount,
    OrderStatus? status,
    DateTime? createdAt,
    DateTime? completedAt,
  }) {
    return OrderModel(
      idOrder: idOrder ?? this.idOrder,
      invoiceNumber: invoiceNumber ?? orderNumber ?? this.invoiceNumber,
      idUser: idUser ?? this.idUser,
      subtotalPrice: subtotalPrice ?? this.subtotalPrice,
      adminFee: adminFee ?? this.adminFee,
      grandTotal: grandTotal ?? totalAmount ?? this.grandTotal,
      pickupCode: pickupCode ?? this.pickupCode,
      orderStatus: orderStatus ?? status ?? this.orderStatus,
      handledByAdmin: handledByAdmin ?? this.handledByAdmin,
      orderDate: orderDate ?? createdAt ?? this.orderDate,
      pickedUpAt: pickedUpAt ?? completedAt ?? this.pickedUpAt,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      storeLocation: storeLocation ?? this.storeLocation,
      notes: notes ?? this.notes,
      paidAt: paidAt ?? this.paidAt,
      readyAt: readyAt ?? this.readyAt,
      items: items ?? this.items,
    );
  }

  /// Mapping 11 kolom fisik MySQL tabel `orders`
  Map<String, dynamic> toMap() {
    return {
      'id_order': idOrder,
      'invoice_number': invoiceNumber,
      'id_user': idUser,
      'subtotal_price': subtotalPrice,
      'admin_fee': adminFee,
      'grand_total': grandTotal,
      'pickup_code': pickupCode,
      'order_status': orderStatus.code,
      'handled_by_admin': handledByAdmin,
      'order_date': orderDate.toIso8601String(),
      'picked_up_at': pickedUpAt?.toIso8601String(),
    };
  }

  /// Mapping lengkap untuk demo/client state
  Map<String, dynamic> toDemoMap() {
    return {
      ...toMap(),
      'customer_name': customerName,
      'customer_phone': customerPhone,
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
      'store_location': storeLocation,
      'notes': notes,
      'paid_at': paidAt?.toIso8601String(),
      'ready_at': readyAt?.toIso8601String(),
      'items': items.map((i) => i.toDemoMap()).toList(),
      // Legacy compatibility
      'order_number': invoiceNumber,
      'total_amount': grandTotal,
      'status': orderStatus.code,
      'created_at': orderDate.toIso8601String(),
      'completed_at': pickedUpAt?.toIso8601String(),
    };
  }

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    final subtotalVal = map['subtotal_price'] ?? map['total_amount'] ?? 0;
    final adminFeeVal = map['admin_fee'] ?? 0;
    final grandTotalVal = map['grand_total'] ?? map['total_amount'] ?? 0;

    final itemsRaw = map['items'] as List<dynamic>? ?? [];
    final itemsList = itemsRaw
        .map((i) => OrderItemModel.fromMap(i as Map<String, dynamic>))
        .toList();

    return OrderModel(
      idOrder: map['id_order']?.toString() ?? '',
      invoiceNumber:
          map['invoice_number']?.toString() ?? map['order_number']?.toString() ?? '',
      idUser: map['id_user']?.toString() ?? '',
      subtotalPrice: subtotalVal is int
          ? subtotalVal
          : int.tryParse(subtotalVal.toString()) ?? 0,
      adminFee: adminFeeVal is int
          ? adminFeeVal
          : int.tryParse(adminFeeVal.toString()) ?? 0,
      grandTotal: grandTotalVal is int
          ? grandTotalVal
          : int.tryParse(grandTotalVal.toString()) ?? 0,
      pickupCode: map['pickup_code']?.toString(),
      orderStatus: OrderStatusExtension.fromCode(
        map['order_status']?.toString() ?? map['status']?.toString(),
      ),
      handledByAdmin: map['handled_by_admin']?.toString(),
      orderDate: map['order_date'] != null
          ? DateTime.tryParse(map['order_date'].toString()) ?? DateTime.now()
          : (map['created_at'] != null
              ? DateTime.tryParse(map['created_at'].toString()) ?? DateTime.now()
              : DateTime.now()),
      pickedUpAt: map['picked_up_at'] != null
          ? DateTime.tryParse(map['picked_up_at'].toString())
          : (map['completed_at'] != null
              ? DateTime.tryParse(map['completed_at'].toString())
              : null),
      customerName: map['customer_name']?.toString() ?? '',
      customerPhone: map['customer_phone']?.toString() ?? '',
      paymentMethod: map['payment_method']?.toString() ?? 'QRIS',
      paymentStatus: map['payment_status']?.toString() ?? 'unpaid',
      reservationStatus: map['reservation_status']?.toString() ?? 'reserved',
      reservationExpiresAt: map['reservation_expires_at'] != null
          ? DateTime.tryParse(map['reservation_expires_at'].toString())
          : null,
      storeLocation: map['store_location']?.toString() ??
          'Konfigurasi alamat dan jam operasional toko belum diatur oleh pengelola.',
      notes: map['notes']?.toString() ?? '',
      cancelReason: map['cancel_reason']?.toString(),
      paidAt: map['paid_at'] != null
          ? DateTime.tryParse(map['paid_at'].toString())
          : null,
      readyAt: map['ready_at'] != null
          ? DateTime.tryParse(map['ready_at'].toString())
          : null,
      cancelledAt: map['cancelled_at'] != null
          ? DateTime.tryParse(map['cancelled_at'].toString())
          : null,
      expiredAt: map['expired_at'] != null
          ? DateTime.tryParse(map['expired_at'].toString())
          : null,
      paymentGatewayReady: map['payment_gateway_ready'] == true,
      paymentNotice: map['payment_notice']?.toString(),
      canCancel: map['can_cancel'] == true ||
          (OrderStatusExtension.fromCode(
                  map['order_status']?.toString() ?? map['status']?.toString()) ==
              OrderStatus.menungguPembayaran &&
              (map['payment_status']?.toString() ?? 'unpaid') != 'paid'),
      canMarkReady: map['can_mark_ready'] == true || map['can_mark_ready'] == 1,
      pickupCodeRedeemed: map['pickup_code_redeemed'] == true ||
          map['pickup_code_redeemed'] == 1,
      handledByAdminName: map['handled_by_admin_name']?.toString(),
      isSandbox: map['is_sandbox'] == true || map['is_sandbox'] == 1,
      gatewayPayment: map['payment'] is Map<String, dynamic>
          ? GatewayPaymentModel.fromMap(map['payment'] as Map<String, dynamic>)
          : null,
      items: itemsList,
    );
  }
}
