import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/payment_method_model.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/repositories/api_payment_repository.dart';
import '../../../data/repositories/payment_repository.dart';
import '../../auth/auth_provider.dart';

/// Repository pembayaran operasional berbasis Laravel + Midtrans Core API QRIS.
/// Tidak melakukan fallback ke MockPaymentRepository.
final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiPaymentRepository(apiClient: apiClient);
});

final paymentMethodsProvider =
    FutureProvider<List<PaymentMethodModel>>((ref) async {
  final repo = ref.watch(paymentRepositoryProvider);
  return repo.getPaymentMethods();
});

final selectedPaymentMethodProvider =
    StateProvider<PaymentMethodModel?>((ref) => null);

final orderPaymentProvider =
    FutureProvider.family<PaymentModel?, String>((ref, idOrder) async {
  final repo = ref.watch(paymentRepositoryProvider);
  return repo.getPaymentByOrderId(idOrder);
});
