import 'package:flutter/foundation.dart';
import '../models/payment_method_model.dart';
import '../models/payment_model.dart';

abstract class PaymentRepository {
  Future<List<PaymentMethodModel>> getPaymentMethods();
  Future<PaymentMethodModel?> getPaymentMethodById(String idPaymentMethod);
  Future<PaymentModel> createPayment({
    required String idOrder,
    required String idPaymentMethod,
    required int amountToPay,
  });
  Future<PaymentModel?> getPaymentByOrderId(String idOrder);
  Future<PaymentModel?> getPaymentById(String idPayment);
  Future<PaymentModel?> updatePaymentStatus(
    String idPayment,
    String paymentStatus, {
    String? proofImageUrl,
    DateTime? paidAt,
  });
  Future<List<PaymentModel>> getAllPayments();
}

/// Fixture pembayaran khusus automated tests.
/// Mode operasional tidak menjalankan simulasi pembayaran QRIS lokal.
@visibleForTesting
class MockPaymentRepository implements PaymentRepository {
  final List<PaymentMethodModel> _methods = [
    const PaymentMethodModel(
      idPaymentMethod: 'pm_qris',
      methodName: 'QRIS',
      methodType: 'qris',
      adminFee: 0,
      logoUrl: 'qris',
      isActive: true,
    ),
    // Metode lama dinonaktifkan (isActive: false) agar transaksi historis tetap terbaca
    // namun tidak tersedia untuk transaksi baru.
    const PaymentMethodModel(
      idPaymentMethod: 'pm_dana',
      methodName: 'DANA E-Wallet',
      methodType: 'ewallet',
      adminFee: 1000,
      logoUrl: 'dana',
      isActive: false,
    ),
    const PaymentMethodModel(
      idPaymentMethod: 'pm_bca',
      methodName: 'BCA Virtual Account',
      methodType: 'bank_transfer',
      bankCode: 'BCA',
      adminFee: 2500,
      logoUrl: 'bca',
      isActive: false,
    ),
    const PaymentMethodModel(
      idPaymentMethod: 'pm_bri',
      methodName: 'BRI Virtual Account (BRIVA)',
      methodType: 'bank_transfer',
      bankCode: 'BRI',
      adminFee: 2500,
      logoUrl: 'bri',
      isActive: false,
    ),
    const PaymentMethodModel(
      idPaymentMethod: 'pm_bni',
      methodName: 'BNI Virtual Account',
      methodType: 'bank_transfer',
      bankCode: 'BNI',
      adminFee: 2500,
      logoUrl: 'bni',
      isActive: false,
    ),
  ];

  final List<PaymentModel> _payments = [];
  int _counter = 0;

  @override
  Future<List<PaymentMethodModel>> getPaymentMethods() async {
    return _methods.where((m) => m.isActive).toList();
  }

  @override
  Future<PaymentMethodModel?> getPaymentMethodById(String idPaymentMethod) async {
    try {
      return _methods.firstWhere((m) => m.idPaymentMethod == idPaymentMethod);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PaymentModel> createPayment({
    required String idOrder,
    required String idPaymentMethod,
    required int amountToPay,
  }) async {
    final method = await getPaymentMethodById(idPaymentMethod);
    if (method != null && (!method.isActive || method.methodType != 'qris')) {
      throw Exception(
        'Metode pembayaran ${method.methodName} sudah tidak aktif. Transaksi baru hanya mendukung QRIS.',
      );
    }

    _counter++;
    final now = DateTime.now();
    final paymentId = 'pay_${now.millisecondsSinceEpoch}_$_counter';

    final String code = 'NMID-VELOURA-QRIS-$_counter';

    final payment = PaymentModel(
      idPayment: paymentId,
      idOrder: idOrder,
      idPaymentMethod: idPaymentMethod,
      paymentCode: code,
      amountToPay: amountToPay,
      paymentStatus: 'unpaid',
      expiredAt: now.add(const Duration(hours: 24)),
    );

    _payments.insert(0, payment);
    return payment;
  }

  @override
  Future<PaymentModel?> getPaymentByOrderId(String idOrder) async {
    try {
      return _payments.firstWhere((p) => p.idOrder == idOrder);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PaymentModel?> getPaymentById(String idPayment) async {
    try {
      return _payments.firstWhere((p) => p.idPayment == idPayment);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PaymentModel?> updatePaymentStatus(
    String idPayment,
    String paymentStatus, {
    String? proofImageUrl,
    DateTime? paidAt,
  }) async {
    final index = _payments.indexWhere((p) => p.idPayment == idPayment);
    if (index == -1) return null;

    final existing = _payments[index];
    final updated = existing.copyWith(
      paymentStatus: paymentStatus,
      proofImageUrl: proofImageUrl ?? existing.proofImageUrl,
      paidAt: paidAt ?? (paymentStatus == 'paid' ? DateTime.now() : existing.paidAt),
    );

    _payments[index] = updated;
    return updated;
  }

  @override
  Future<List<PaymentModel>> getAllPayments() async {
    return List<PaymentModel>.from(_payments);
  }
}

