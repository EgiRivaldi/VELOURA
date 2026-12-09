import 'product_model.dart';

class CheckoutStoreInfo {
  final String name;
  final String? address;
  final String? phone;
  final String? hours;
  final bool isConfigured;
  final String statusMessage;

  const CheckoutStoreInfo({
    this.name = 'VELOURA',
    this.address,
    this.phone,
    this.hours,
    this.isConfigured = false,
    this.statusMessage =
        'Konfigurasi alamat dan jam operasional toko belum diatur oleh pengelola.',
  });

  factory CheckoutStoreInfo.fromMap(Map<String, dynamic> map) {
    return CheckoutStoreInfo(
      name: map['name']?.toString() ?? 'VELOURA',
      address: map['address']?.toString(),
      phone: map['phone']?.toString(),
      hours: map['hours']?.toString(),
      isConfigured: map['is_configured'] == true,
      statusMessage: map['status_message']?.toString() ??
          'Konfigurasi alamat dan jam operasional toko belum diatur oleh pengelola.',
    );
  }
}

class CheckoutPreviewModel {
  final bool canCheckout;
  final bool hasPriceChange;
  final List<String> warnings;
  final String paymentMethod;
  final String paymentMethodLabel;
  final bool paymentGatewayReady;
  final int reservationExpirationMinutes;
  final int subtotalPrice;
  final int discountTotal;
  final int adminFee;
  final int grandTotal;
  final CheckoutStoreInfo storeInfo;

  const CheckoutPreviewModel({
    required this.canCheckout,
    required this.hasPriceChange,
    required this.warnings,
    required this.paymentMethod,
    required this.paymentMethodLabel,
    required this.paymentGatewayReady,
    required this.reservationExpirationMinutes,
    required this.subtotalPrice,
    required this.discountTotal,
    required this.adminFee,
    required this.grandTotal,
    required this.storeInfo,
  });

  String get formattedSubtotal => ProductModel.formatRupiah(subtotalPrice);
  String get formattedGrandTotal => ProductModel.formatRupiah(grandTotal);
  String get formattedAdminFee =>
      adminFee <= 0 ? 'Gratis (Rp 0)' : ProductModel.formatRupiah(adminFee);

  factory CheckoutPreviewModel.fromMap(Map<String, dynamic> map) {
    final rawWarnings = map['warnings'];
    final storeMap = map['store_info'];
    return CheckoutPreviewModel(
      canCheckout: map['can_checkout'] == true,
      hasPriceChange: map['has_price_change'] == true,
      warnings: rawWarnings is List
          ? rawWarnings.map((e) => e.toString()).toList(growable: false)
          : const [],
      paymentMethod: map['payment_method']?.toString() ?? 'qris',
      paymentMethodLabel: map['payment_method_label']?.toString() ?? 'QRIS',
      paymentGatewayReady: map['payment_gateway_ready'] == true,
      reservationExpirationMinutes:
          (map['reservation_expiration_minutes'] as num?)?.toInt() ?? 30,
      subtotalPrice: (map['subtotal_price'] as num?)?.toInt() ?? 0,
      discountTotal: (map['discount_total'] as num?)?.toInt() ?? 0,
      adminFee: (map['admin_fee'] as num?)?.toInt() ?? 0,
      grandTotal: (map['grand_total'] as num?)?.toInt() ?? 0,
      storeInfo: storeMap is Map<String, dynamic>
          ? CheckoutStoreInfo.fromMap(storeMap)
          : const CheckoutStoreInfo(),
    );
  }
}

class AdminOrdersSummary {
  final int totalOrders;
  final int pendingPaymentCount;
  final int paidOrdersCount;
  final int processingCount;
  final int readyPickupCount;
  final int completedCount;
  final int cancelledOrExpiredCount;
  final int verifiedRevenue;
  final int sandboxSettledCount;
  final int sandboxSettledRevenue;

  const AdminOrdersSummary({
    this.totalOrders = 0,
    this.pendingPaymentCount = 0,
    this.paidOrdersCount = 0,
    this.processingCount = 0,
    this.readyPickupCount = 0,
    this.completedCount = 0,
    this.cancelledOrExpiredCount = 0,
    this.verifiedRevenue = 0,
    this.sandboxSettledCount = 0,
    this.sandboxSettledRevenue = 0,
  });

  factory AdminOrdersSummary.fromMap(Map<String, dynamic> map) {
    return AdminOrdersSummary(
      totalOrders: (map['total_orders'] as num?)?.toInt() ?? 0,
      pendingPaymentCount: (map['pending_payment_count'] as num?)?.toInt() ?? 0,
      paidOrdersCount: (map['paid_orders_count'] as num?)?.toInt() ?? 0,
      processingCount: (map['processing_count'] as num?)?.toInt() ?? 0,
      readyPickupCount: (map['ready_pickup_count'] as num?)?.toInt() ?? 0,
      completedCount: (map['completed_count'] as num?)?.toInt() ?? 0,
      cancelledOrExpiredCount:
          (map['cancelled_or_expired_count'] as num?)?.toInt() ?? 0,
      verifiedRevenue: (map['verified_revenue'] as num?)?.toInt() ?? 0,
      sandboxSettledCount: (map['sandbox_settled_count'] as num?)?.toInt() ?? 0,
      sandboxSettledRevenue:
          (map['sandbox_settled_revenue'] as num?)?.toInt() ?? 0,
    );
  }
}
