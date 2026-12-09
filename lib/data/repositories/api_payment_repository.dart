import 'dart:typed_data';
import '../../core/network/api_client.dart';
import '../models/gateway_payment_model.dart';
import '../models/order_model.dart';
import '../models/payment_method_model.dart';
import '../models/payment_model.dart';
import 'payment_repository.dart';

class OrderPaymentBundle {
  final GatewayPaymentModel? payment;
  final OrderModel? order;

  const OrderPaymentBundle({this.payment, this.order});
}

/// Implementasi repository pembayaran QRIS Midtrans Core API nyata berbasis Laravel REST API.
/// Tidak pernah fallback ke QRIS dummy atau simulasi pembayaran lokal.
class ApiPaymentRepository implements PaymentRepository {
  final ApiClient apiClient;

  ApiPaymentRepository({required this.apiClient});

  Future<OrderPaymentBundle> initiateQrisPayment(
    String idOrder, {
    String? idempotencyKey,
  }) async {
    final response = await apiClient.post(
      '/orders/$idOrder/payment',
      body: const <String, dynamic>{},
      extraHeaders: idempotencyKey != null && idempotencyKey.isNotEmpty
          ? {'X-Idempotency-Key': idempotencyKey}
          : null,
    );
    return _parseBundle(response['data']);
  }

  Future<OrderPaymentBundle> fetchPaymentStatus(String idOrder) async {
    final response = await apiClient.get('/orders/$idOrder/payment');
    return _parseBundle(response['data']);
  }

  Future<OrderPaymentBundle> refreshPaymentStatus(String idOrder) async {
    final response = await apiClient.post('/orders/$idOrder/payment/refresh');
    return _parseBundle(response['data']);
  }

  Future<Uint8List> fetchQrImageBytes(String idOrder) async {
    return apiClient.getBytes('/orders/$idOrder/payment/qr');
  }

  OrderPaymentBundle _parseBundle(dynamic rawData) {
    if (rawData is! Map<String, dynamic>) {
      return const OrderPaymentBundle();
    }
    final payMap = rawData['payment'];
    final orderMap = rawData['order'];
    return OrderPaymentBundle(
      payment: payMap is Map<String, dynamic>
          ? GatewayPaymentModel.fromMap(payMap)
          : null,
      order: orderMap is Map<String, dynamic>
          ? OrderModel.fromMap(orderMap)
          : null,
    );
  }

  // Implementasi kompatibilitas PaymentRepository (QRIS-only, admin_fee = 0)
  @override
  Future<List<PaymentMethodModel>> getPaymentMethods() async {
    return const [
      PaymentMethodModel(
        idPaymentMethod: 'qris',
        methodName: 'QRIS',
        methodType: 'qris',
        adminFee: 0,
        logoUrl: 'qris',
        isActive: true,
      ),
    ];
  }

  @override
  Future<PaymentMethodModel?> getPaymentMethodById(
    String idPaymentMethod,
  ) async {
    final methods = await getPaymentMethods();
    return methods.first;
  }

  @override
  Future<PaymentModel> createPayment({
    required String idOrder,
    required String idPaymentMethod,
    required int amountToPay,
  }) async {
    final bundle = await initiateQrisPayment(idOrder);
    final p = bundle.payment;
    if (p == null) {
      throw const ApiException(
        statusCode: 500,
        message: 'Respons pembuatan pembayaran QRIS tidak valid.',
      );
    }
    return PaymentModel(
      idPayment: p.idPayment,
      idOrder: p.idOrder,
      idPaymentMethod: 'qris',
      paymentCode: p.externalOrderId,
      amountToPay: p.amountToPay,
      paymentStatus: p.paymentStatus,
      paidAt: p.paidAt,
      expiredAt: p.expiredAt ?? DateTime.now().add(const Duration(minutes: 30)),
    );
  }

  @override
  Future<PaymentModel?> getPaymentByOrderId(String idOrder) async {
    try {
      final bundle = await fetchPaymentStatus(idOrder);
      final p = bundle.payment;
      if (p == null) return null;
      return PaymentModel(
        idPayment: p.idPayment,
        idOrder: p.idOrder,
        idPaymentMethod: 'qris',
        paymentCode: p.externalOrderId,
        amountToPay: p.amountToPay,
        paymentStatus: p.paymentStatus,
        paidAt: p.paidAt,
        expiredAt:
            p.expiredAt ?? DateTime.now().add(const Duration(minutes: 30)),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PaymentModel?> getPaymentById(String idPayment) async => null;

  @override
  Future<PaymentModel?> updatePaymentStatus(
    String idPayment,
    String paymentStatus, {
    String? proofImageUrl,
    DateTime? paidAt,
  }) async {
    throw const ApiException(
      statusCode: 403,
      code: 'manual_status_forbidden',
      message: 'Status pembayaran hanya dapat diperbarui melalui verifikasi Midtrans.',
    );
  }

  @override
  Future<List<PaymentModel>> getAllPayments() async => const [];
}
