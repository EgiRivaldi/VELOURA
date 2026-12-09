import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/cart_item_model.dart';
import '../../../data/models/checkout_preview_model.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/api_order_repository.dart';
import '../../../data/repositories/order_repository.dart';
import '../../admin/providers/admin_order_provider.dart';
import '../../auth/auth_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../super_admin/providers/sa_order_provider.dart';
import 'cart_provider.dart';
import 'payment_provider.dart';
import 'product_provider.dart';

/// Repository pesanan & checkout operasional berbasis Laravel REST API + MariaDB.
/// Tidak melakukan fallback ke MockOrderRepository.
final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiOrderRepository(apiClient: apiClient);
});

final selectedOrderStatusFilterProvider =
    StateProvider<OrderStatus?>((ref) => null);

final customerOrdersProvider = FutureProvider<List<OrderModel>>((ref) async {
  final repo = ref.watch(orderRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  if (user == null) return const [];

  final filter = ref.watch(selectedOrderStatusFilterProvider);

  if (repo is ApiOrderRepository) {
    if (!user.isCustomer) return const [];
    return repo.getOrdersByUser(user.id, statusFilter: filter);
  }

  // Jalur test fixture (MockOrderRepository)
  await repo.checkAndExpireOrders();
  final allUserOrders = await repo.getOrdersByUser(user.id);
  if (filter == null) return allUserOrders;
  return allUserOrders.where((o) => o.orderStatus == filter).toList();
});

final orderDetailProvider =
    FutureProvider.family<OrderModel?, String>((ref, idOrder) async {
  final repo = ref.watch(orderRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;

  if (repo is ApiOrderRepository) {
    if (user.isAdmin || user.isSuperAdmin) {
      return repo.getAdminOrderById(idOrder);
    }
    return repo.getOrderById(idOrder);
  }

  await repo.checkAndExpireOrders();
  return repo.getOrderById(idOrder);
});

/// Pratinjau checkout sisi server (menghitung subtotal, total, validasi stok, dan info toko).
final checkoutPreviewProvider =
    FutureProvider.autoDispose<CheckoutPreviewModel?>((ref) async {
  final repo = ref.watch(orderRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final cartState = ref.watch(cartProvider);
  final selectedItems = cartState.selectedItems;

  if (user == null || selectedItems.isEmpty) return null;

  if (repo is ApiOrderRepository) {
    return repo.previewCheckout(
      cartItemIds: selectedItems.map((e) => e.idCart).toList(growable: false),
    );
  }

  // Fallback hanya untuk automated widget tests yang meng-override MockOrderRepository
  final subtotal = selectedItems.fold<int>(0, (s, i) => s + i.totalPrice);
  return CheckoutPreviewModel(
    canCheckout: true,
    hasPriceChange: false,
    warnings: const [],
    paymentMethod: 'qris',
    paymentMethodLabel: 'QRIS',
    paymentGatewayReady: false,
    reservationExpirationMinutes: 30,
    subtotalPrice: subtotal,
    discountTotal: 0,
    adminFee: 0,
    grandTotal: subtotal,
    storeInfo: const CheckoutStoreInfo(),
  );
});

class CheckoutNotifier extends StateNotifier<AsyncValue<OrderModel?>> {
  final OrderRepository _orderRepo;
  final Ref _ref;
  String? _activeAttemptIdempotencyKey;
  String? _lastErrorMessage;

  String? get lastErrorMessage => _lastErrorMessage;

  CheckoutNotifier(this._orderRepo, this._ref)
      : super(const AsyncValue.data(null));

  void resetAttemptKey() {
    _activeAttemptIdempotencyKey = null;
  }

  Future<OrderModel?> submitOrder({
    required String customerName,
    required String customerPhone,
    required List<CartItemModel> cartItems,
    required String paymentMethod,
    String? idPaymentMethod,
    int adminFee = 0,
    String notes = '',
    int? expectedGrandTotal,
    String? idempotencyKey,
  }) async {
    if (state.isLoading) return null;

    _lastErrorMessage = null;
    state = const AsyncValue.loading();
    try {
      final user = _ref.read(currentUserProvider);
      if (user == null) {
        throw StateError(
          'Silakan masuk terlebih dahulu untuk melanjutkan checkout.',
        );
      }

      final OrderModel createdOrder;
      if (_orderRepo is ApiOrderRepository) {
        final stableKey = idempotencyKey ??
            (_activeAttemptIdempotencyKey ??=
                'vlr_chk_${user.id}_${DateTime.now().microsecondsSinceEpoch}');

        createdOrder = await _orderRepo.checkoutWithIdempotency(
          idempotencyKey: stableKey,
          cartItemIds: cartItems.map((e) => e.idCart).toList(growable: false),
          notes: notes,
          expectedGrandTotal: expectedGrandTotal,
        );
        // Reset attempt key setelah checkout sukses
        _activeAttemptIdempotencyKey = null;
        // Muat ulang keranjang nyata dari backend (item yang di-checkout sudah dihapus server)
        await _ref.read(cartProvider.notifier).loadCart();
      } else {
        createdOrder = await _orderRepo.createOrder(
          idUser: user.id,
          customerName:
              customerName.trim().isNotEmpty ? customerName : user.name,
          customerPhone: customerPhone.trim().isNotEmpty
              ? customerPhone
              : (user.phone ?? ''),
          cartItems: cartItems,
          paymentMethod: paymentMethod,
          idPaymentMethod: idPaymentMethod,
          adminFee: 0,
          notes: notes,
        );
        await _ref.read(cartProvider.notifier).clearCart();
      }

      _ref.invalidate(customerOrdersProvider);
      _ref.invalidate(adminOrdersListProvider);
      _ref.invalidate(adminDashboardStatsProvider);
      _ref.invalidate(saDashboardStatsProvider);
      _ref.invalidate(saPaymentsListProvider);
      _ref.invalidate(filteredProductsProvider);
      _ref.invalidate(latestProductsProvider);
      _ref.invalidate(recommendedProductsProvider);

      state = AsyncValue.data(createdOrder);
      return createdOrder;
    } catch (e, st) {
      if (e is ApiException &&
          (e.code == 'price_changed' || e.code == 'idempotency_conflict')) {
        // Wajib buat key baru setelah harga berubah atau konflik payload
        _activeAttemptIdempotencyKey = null;
      }
      _lastErrorMessage =
          e is ApiException ? e.displayMessage : e.toString().replaceFirst('Exception: ', '');
      state = AsyncValue.error(e, st);
      return null;
    }
  }
}

final checkoutProvider =
    StateNotifierProvider<CheckoutNotifier, AsyncValue<OrderModel?>>((ref) {
  final orderRepo = ref.watch(orderRepositoryProvider);
  // Reset state checkout saat user berganti / logout
  ref.watch(currentUserProvider);
  return CheckoutNotifier(orderRepo, ref);
});

class OrderActionNotifier extends StateNotifier<AsyncValue<void>> {
  final OrderRepository _orderRepo;
  final Ref _ref;
  String? _lastErrorMessage;

  String? get lastErrorMessage => _lastErrorMessage;

  OrderActionNotifier(this._orderRepo, this._ref)
      : super(const AsyncValue.data(null));

  Future<bool> submitVerification(String idOrder, {String? proofUrl}) async {
    _lastErrorMessage = null;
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
      _lastErrorMessage =
          e is ApiException ? e.displayMessage : e.toString();
      state = AsyncValue.error(e, st);
      return false;
    }
  }

  Future<bool> cancelOrder(
    String idOrder, {
    String reason = 'Dibatalkan oleh pelanggan',
  }) async {
    _lastErrorMessage = null;
    state = const AsyncValue.loading();
    try {
      final user = _ref.read(currentUserProvider);
      if (user == null) return false;

      if (_orderRepo is ApiOrderRepository) {
        await _orderRepo.cancelOrder(
          idOrder,
          userId: user.id,
          reason: reason,
        );
      } else {
        await _orderRepo.cancelOrder(idOrder, userId: user.id);
      }

      _ref.invalidate(orderDetailProvider(idOrder));
      _ref.invalidate(customerOrdersProvider);
      _ref.invalidate(adminOrdersListProvider);
      _ref.invalidate(adminDashboardStatsProvider);
      _ref.invalidate(saDashboardStatsProvider);
      _ref.invalidate(saPaymentsListProvider);
      _ref.invalidate(filteredProductsProvider);
      _ref.invalidate(latestProductsProvider);
      _ref.invalidate(recommendedProductsProvider);
      state = const AsyncValue.data(null);
      return true;
    } catch (e, st) {
      _lastErrorMessage =
          e is ApiException ? e.displayMessage : e.toString();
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
