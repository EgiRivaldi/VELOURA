import '../../core/network/api_client.dart';
import '../models/cart_item_model.dart';
import '../models/checkout_preview_model.dart';
import '../models/order_model.dart';
import 'order_repository.dart';

class AdminOrdersPageData {
  final List<OrderModel> orders;
  final AdminOrdersSummary summary;

  const AdminOrdersPageData({
    required this.orders,
    required this.summary,
  });
}

class PickupValidationResult {
  final OrderModel order;
  final String confirmationToken;
  final String normalizedCode;

  const PickupValidationResult({
    required this.order,
    required this.confirmationToken,
    required this.normalizedCode,
  });
}

/// Implementasi repository pesanan & checkout nyata berbasis Laravel REST API + MariaDB.
/// Tidak melakukan fallback ke MockOrderRepository atau simulasi pembayaran lokal.
class ApiOrderRepository implements OrderRepository {
  final ApiClient apiClient;

  ApiOrderRepository({required this.apiClient});

  Future<CheckoutPreviewModel> previewCheckout({
    List<String>? cartItemIds,
  }) async {
    final body = <String, dynamic>{};
    if (cartItemIds != null && cartItemIds.isNotEmpty) {
      body['cart_item_ids'] = cartItemIds
          .map(int.tryParse)
          .whereType<int>()
          .toList(growable: false);
    }

    final response = await apiClient.post('/checkout/preview', body: body);
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return CheckoutPreviewModel.fromMap(data);
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons pratinjau checkout tidak valid.',
    );
  }

  Future<OrderModel> checkoutWithIdempotency({
    required String idempotencyKey,
    List<String>? cartItemIds,
    String notes = '',
    int? expectedGrandTotal,
  }) async {
    final body = <String, dynamic>{
      'payment_method': 'qris',
      'notes': notes.trim(),
    };
    if (cartItemIds != null && cartItemIds.isNotEmpty) {
      body['cart_item_ids'] = cartItemIds
          .map(int.tryParse)
          .whereType<int>()
          .toList(growable: false);
    }
    if (expectedGrandTotal != null) {
      body['expected_grand_total'] = expectedGrandTotal;
    }

    final response = await apiClient.post(
      '/checkout',
      body: body,
      extraHeaders: {'X-Idempotency-Key': idempotencyKey},
    );

    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return OrderModel.fromMap(data);
    }

    throw const ApiException(
      statusCode: 500,
      message: 'Respons server saat membuat pesanan tidak valid.',
    );
  }

  @override
  Future<OrderModel> createOrder({
    required String idUser,
    required String customerName,
    required String customerPhone,
    required List<CartItemModel> cartItems,
    required String paymentMethod,
    String? idPaymentMethod,
    int adminFee = 0,
    String notes = '',
  }) async {
    final key =
        'chk_${idUser}_${DateTime.now().microsecondsSinceEpoch}';
    return checkoutWithIdempotency(
      idempotencyKey: key,
      cartItemIds: cartItems.map((e) => e.idCart).toList(growable: false),
      notes: notes,
    );
  }

  @override
  Future<List<OrderModel>> getOrdersByUser(
    String idUser, {
    OrderStatus? statusFilter,
    int page = 1,
    int perPage = 30,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'per_page': perPage.clamp(1, 50).toString(),
    };
    if (statusFilter != null) {
      params['status'] = statusFilter.code;
    }

    final query = Uri(queryParameters: params).query;
    final response = await apiClient.get('/orders?$query');
    final raw = response['data'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(OrderModel.fromMap)
        .toList(growable: false);
  }

  @override
  Future<OrderModel?> getOrderById(String idOrder) async {
    try {
      final response = await apiClient.get('/orders/$idOrder');
      final data = response['data'];
      if (data is Map<String, dynamic>) {
        return OrderModel.fromMap(data);
      }
      return null;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<AdminOrdersPageData> getAdminOrdersWithSummary({
    OrderStatus? statusFilter,
    String? search,
    int page = 1,
    int perPage = 30,
  }) async {
    final params = <String, String>{
      'page': page.toString(),
      'per_page': perPage.clamp(1, 50).toString(),
    };
    if (statusFilter != null) {
      params['status'] = statusFilter.code;
    }
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final query = Uri(queryParameters: params).query;
    final response = await apiClient.get('/admin/orders?$query');
    final raw = response['data'];
    final orders = raw is List
        ? raw
            .whereType<Map<String, dynamic>>()
            .map(OrderModel.fromMap)
            .toList(growable: false)
        : const <OrderModel>[];

    final summaryMap = response['summary'];
    final summary = summaryMap is Map<String, dynamic>
        ? AdminOrdersSummary.fromMap(summaryMap)
        : const AdminOrdersSummary();

    return AdminOrdersPageData(orders: orders, summary: summary);
  }

  Future<OrderModel?> getAdminOrderById(String idOrder) async {
    try {
      final response = await apiClient.get('/admin/orders/$idOrder');
      final data = response['data'];
      if (data is Map<String, dynamic>) {
        return OrderModel.fromMap(data);
      }
      return null;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<List<OrderModel>> getAllOrders() async {
    final res = await getAdminOrdersWithSummary();
    return res.orders;
  }

  @override
  Future<OrderModel?> cancelOrder(
    String idOrder, {
    required String userId,
    String reason = 'Dibatalkan oleh pelanggan',
  }) async {
    final response = await apiClient.post(
      '/orders/$idOrder/cancel',
      body: {'reason': reason},
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return OrderModel.fromMap(data);
    }
    return null;
  }

  // Kedaluwarsa pesanan dieksekusi di server (Artisan `veloura:expire-orders`), bukan di Flutter.
  @override
  Future<int> checkAndExpireOrders({DateTime? currentTime}) async => 0;

  // Phase 4: Pembayaran manual/palsu & konfirmasi pickup sebelum pembayaran sah dinonaktifkan.
  @override
  Future<OrderModel?> submitPaymentVerification(
    String idOrder, {
    String? proofUrl,
  }) async {
    throw const ApiException(
      statusCode: 501,
      code: 'payment_gateway_pending',
      message:
          'Layanan pembayaran QRIS sedang dalam tahap integrasi Midtrans (Phase 5). Konfirmasi manual dinonaktifkan.',
    );
  }

  @override
  Future<OrderModel?> verifyPayment(
    String idOrder, {
    required bool approve,
    required String adminId,
  }) async {
    throw const ApiException(
      statusCode: 501,
      code: 'payment_gateway_pending',
      message:
          'Verifikasi pembayaran QRIS akan diproses otomatis melalui webhook Midtrans pada Phase 5.',
    );
  }

  @override
  Future<OrderModel?> markOrderReadyForPickup(
    String idOrder, {
    required String adminId,
  }) async {
    final response = await apiClient.post(
      '/admin/orders/$idOrder/ready-for-pickup',
      body: const <String, dynamic>{},
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return OrderModel.fromMap(data);
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons server saat menandai pesanan Siap Diambil tidak valid.',
    );
  }

  Future<PickupValidationResult> validatePickupCodeWithToken(
    String pickupCode,
  ) async {
    final normalized = pickupCode.trim().toUpperCase();
    final response = await apiClient.post(
      '/admin/pickups/validate',
      body: {'pickup_code': normalized},
    );
    final data = response['data'];
    if (data is Map<String, dynamic> &&
        data['order'] is Map<String, dynamic> &&
        data['confirmation_token'] != null) {
      return PickupValidationResult(
        order: OrderModel.fromMap(data['order'] as Map<String, dynamic>),
        confirmationToken: data['confirmation_token'].toString(),
        normalizedCode: normalized,
      );
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons validasi kode pengambilan tidak valid.',
    );
  }

  Future<OrderModel> completePickupHandover({
    required String idOrder,
    required String pickupCode,
    required String confirmationToken,
  }) async {
    final parsedId = int.tryParse(idOrder);
    final response = await apiClient.post(
      '/admin/pickups/complete',
      body: {
        'id_order': parsedId ?? idOrder,
        'pickup_code': pickupCode.trim().toUpperCase(),
        'confirmation_token': confirmationToken,
      },
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return OrderModel.fromMap(data);
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons konfirmasi penyerahan barang tidak valid.',
    );
  }

  @override
  Future<OrderModel?> validatePickupCode(
    String pickupCode, {
    String? actorRole,
  }) async {
    try {
      final result = await validatePickupCodeWithToken(pickupCode);
      return result.order;
    } on ApiException {
      return null;
    }
  }

  @override
  Future<OrderModel?> confirmPickupHandover(
    String idOrder, {
    required String adminId,
  }) async {
    throw const ApiException(
      statusCode: 422,
      code: 'pickup_validation_required',
      message:
          'Validasi Kode Pengambilan wajib dilakukan terlebih dahulu sebelum konfirmasi penyerahan barang.',
    );
  }

  @override
  Future<OrderModel?> getOrderByPickupCode(String pickupCode) async => null;

  @override
  Future<OrderModel?> updateOrderStatus(
    String idOrder,
    OrderStatus status,
  ) async {
    throw const ApiException(
      statusCode: 501,
      code: 'manual_status_disabled',
      message: 'Perubahan status pesanan secara manual tidak diizinkan.',
    );
  }
}
