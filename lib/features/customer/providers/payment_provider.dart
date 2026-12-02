import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/payment_method_model.dart';
import '../../../data/models/payment_model.dart';
import '../../../data/repositories/payment_repository.dart';

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return MockPaymentRepository();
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

