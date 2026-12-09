import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/cart_item_model.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/order_repository.dart';
import '../../admin/providers/admin_order_provider.dart';
import '../../auth/auth_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import 'cart_provider.dart';
import 'payment_provider.dart';
import 'product_provider.dart';

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  final productRepo = ref.watch(productRepositoryProvider);
  final paymentRepo = ref.watch(paymentRepositoryProvider);
  final notifRepo = ref.watch(notificationRepositoryProvider);
  return MockOrderRepository(
    productRepo: productRepo,
    paymentRepo: paymentRepo,
    notificationRepo: notifRepo,
  );
});

final selectedOrderStatusFilterProvider =
    StateProvider<OrderStatus?>((ref) => null);

final customerOrdersProvider = FutureProvider<List<OrderModel>>((ref) async {
  final repo = ref.watch(orderRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  if (user == null || user.isBackendSynced) {
    // Isolasi data: pengguna nyata tidak menerima riwayat pesanan dummy
    return [];
  }
  final userId = user.id;
  final filter = ref.watch(selectedOrderStatusFilterProvider);

  // Periksa kedaluwarsa sebelum merender
  await repo.checkAndExpireOrders();

  final allUserOrders = await repo.getOrdersByUser(userId);

  if (filter == null) {
    return allUserOrders;
  }
  return allUserOrders.where((o) => o.orderStatus == filter).toList();
});

final orderDetailProvider =
    FutureProvider.family<OrderModel?, String>((ref, idOrder) async {
  final repo = ref.watch(orderRepositoryProvider);
  await repo.checkAndExpireOrders();
  return repo.getOrderById(idOrder);
});

class CheckoutNotifier extends StateNotifier<AsyncValue<OrderModel?>> {
  final OrderRepository _orderRepo;
  final Ref _ref;

  CheckoutNotifier(this._orderRepo, this._ref)
      : super(const AsyncValue.data(null));

  Future<OrderModel?> submitOrder({
    required String customerName,
    required String customerPhone,
    required List<CartItemModel> cartItems,
    required String paymentMethod,
    String? idPaymentMethod,
    int adminFee = 0,
    String notes = '',
  }) async {
    // Prevent double submissions
    if (state.isLoading) return null;

    state = const AsyncValue.loading();
    try {
      final user = _ref.read(currentUserProvider);
      if (user == null) {
        throw StateError(
          'Silakan masuk terlebih dahulu untuk melanjutkan checkout.',
        );
      }
      if (user.isBackendSynced) {
        throw StateError(
          'Integrasi checkout backend belum aktif pada fase ini. Transaksi nyata tidak diproses melalui repository mock.',
        );
      }
      final userId = user.id;

      final createdOrder = await _orderRepo.createOrder(
        idUser: userId,
        customerName: customerName.trim().isNotEmpty
            ? customerName
            : user.name,
        customerPhone: customerPhone.trim().isNotEmpty
            ? customerPhone
            : (user.phone ?? ''),
        cartItems: cartItems,
        paymentMethod: paymentMethod,
        idPaymentMethod: idPaymentMethod,
        adminFee: adminFee,
        notes: notes,
      );

      // Bersihkan keranjang belanja HANYA setelah order berhasil dibuat
      await _ref.read(cartProvider.notifier).clearCart();

      // Refresh data terkait
      _ref.invalidate(customerOrdersProvider);
      _ref.invalidate(userNotificationsProvider);
      _ref.invalidate(unreadNotificationsCountProvider);
      _ref.invalidate(adminNotificationsProvider);
      _ref.invalidate(adminUnreadCountProvider);
      _ref.invalidate(filteredProductsProvider);
      _ref.invalidate(latestProductsProvider);
      _ref.invalidate(recommendedProductsProvider);

      state = AsyncValue.data(createdOrder);
      return createdOrder;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final checkoutProvider =
    StateNotifierProvider<CheckoutNotifier, AsyncValue<OrderModel?>>((ref) {
  final orderRepo = ref.watch(orderRepositoryProvider);
  return CheckoutNotifier(orderRepo, ref);
});

class OrderActionNotifier extends StateNotifier<AsyncValue<void>> {
  final OrderRepository _orderRepo;
  final Ref _ref;

  OrderActionNotifier(this._orderRepo, this._ref)
      : super(const AsyncValue.data(null));

  Future<bool> submitVerification(String idOrder, {String? proofUrl}) async {
    state = const AsyncValue.loading();
    try {
      await _orderRepo.submitPaymentVerification(idOrder, proofUrl: proofUrl);
      _ref.invalidate(orderDetailProvider(idOrder));
      _ref.invalidate(customerOrdersProvider);
      _ref.invalidate(orderPaymentProvider(idOrder));
      _ref.invalidate(userNotificationsProvider);
      _ref.invalidate(adminNotificationsProvider);
      _ref.invalidate(adminOrdersListProvider);
      _ref.invalidate(adminDashboardStatsProvider);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> cancelOrder(String idOrder) async {
    state = const AsyncValue.loading();
    try {
      final user = _ref.read(currentUserProvider);
      if (user == null || user.isBackendSynced) return false;
      final userId = user.id;
      await _orderRepo.cancelOrder(idOrder, userId: userId);
      _ref.invalidate(orderDetailProvider(idOrder));
      _ref.invalidate(customerOrdersProvider);
      _ref.invalidate(userNotificationsProvider);
      _ref.invalidate(filteredProductsProvider);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return false;
    }
  }
}

final orderActionProvider =
    StateNotifierProvider<OrderActionNotifier, AsyncValue<void>>((ref) {
  final repo = ref.watch(orderRepositoryProvider);
  return OrderActionNotifier(repo, ref);
});
