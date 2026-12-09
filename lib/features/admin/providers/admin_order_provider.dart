import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/api_order_repository.dart';
import '../../auth/auth_provider.dart';
import '../../customer/providers/order_provider.dart';
import '../../customer/providers/product_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../../super_admin/providers/sa_order_provider.dart';

final adminOrderFilterProvider = StateProvider<String>((ref) => 'all');

final adminOrdersListProvider = FutureProvider<List<OrderModel>>((ref) async {
  final user = ref.watch(currentUserProvider);
  final repo = ref.watch(orderRepositoryProvider);
  final filter = ref.watch(adminOrderFilterProvider);

  if (repo is ApiOrderRepository) {
    if (user == null || (!user.isAdmin && !user.isSuperAdmin)) {
      return const [];
    }
    final statusFilter = switch (filter) {
      'menunggu_pembayaran' => OrderStatus.menungguPembayaran,
      'diproses' => OrderStatus.diproses,
      'siap_diambil' => OrderStatus.siapDiambil,
      'selesai' => OrderStatus.selesai,
      'dibatalkan' => OrderStatus.dibatalkan,
      'kedaluwarsa' => OrderStatus.kedaluwarsa,
      _ => null,
    };
    final result = await repo.getAdminOrdersWithSummary(
      statusFilter: statusFilter,
    );
    if (filter == 'verifikasi') {
      return result.orders
          .where((o) =>
              o.orderStatus == OrderStatus.menungguPembayaran &&
              o.paymentStatus == 'pending_verification')
          .toList(growable: false);
    }
    return result.orders;
  }

  await repo.checkAndExpireOrders();
  final allOrders = await repo.getAllOrders();

  switch (filter) {
    case 'verifikasi':
      return allOrders
          .where((o) =>
              o.orderStatus == OrderStatus.menungguPembayaran &&
              o.paymentStatus == 'pending_verification')
          .toList();
    case 'diproses':
      return allOrders
          .where((o) => o.orderStatus == OrderStatus.diproses)
          .toList();
    case 'siap_diambil':
      return allOrders
          .where((o) => o.orderStatus == OrderStatus.siapDiambil)
          .toList();
    case 'selesai':
      return allOrders
          .where((o) => o.orderStatus == OrderStatus.selesai)
          .toList();
    case 'all':
    default:
      return allOrders;
  }
});

class AdminDashboardStats {
  final int totalOrders;
  final int pesananBaru;
  final int menungguVerifikasi;
  final int diproses;
  final int siapDiambil;
  final int selesai;
  final int totalPenjualanTerverifikasi;
  final int jumlahTransaksiMasuk;
  final int uangMasukHariIni;
  final int sandboxSettledCount;
  final int sandboxSettledRevenue;

  const AdminDashboardStats({
    required this.totalOrders,
    required this.pesananBaru,
    required this.menungguVerifikasi,
    required this.diproses,
    required this.siapDiambil,
    required this.selesai,
    required this.totalPenjualanTerverifikasi,
    this.jumlahTransaksiMasuk = 0,
    this.uangMasukHariIni = 0,
    this.sandboxSettledCount = 0,
    this.sandboxSettledRevenue = 0,
  });

  String _formatRupiah(int amount) {
    final str = amount.toString();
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

  String get formattedPenjualan => _formatRupiah(totalPenjualanTerverifikasi);
  String get formattedUangMasukHariIni => _formatRupiah(uangMasukHariIni);
  String get formattedSandboxRevenue => _formatRupiah(sandboxSettledRevenue);
}

final adminIncomingPaymentsProvider =
    FutureProvider<List<OrderModel>>((ref) async {
  final user = ref.watch(currentUserProvider);
  final repo = ref.watch(orderRepositoryProvider);
  if (repo is ApiOrderRepository) {
    if (user == null || (!user.isAdmin && !user.isSuperAdmin)) {
      return const [];
    }
    final res = await repo.getAdminOrdersWithSummary();
    // Hanya pesanan berstatus paid yang masuk daftar pembayaran masuk
    return res.orders
        .where((o) => o.paymentStatus == 'paid')
        .toList(growable: false);
  }

  await repo.checkAndExpireOrders();
  final all = await repo.getAllOrders();
  final paid = all.where((o) => o.paymentStatus == 'paid').toList();
  paid.sort((a, b) {
    final aTime = a.paidAt ?? a.orderDate;
    final bTime = b.paidAt ?? b.orderDate;
    return bTime.compareTo(aTime);
  });
  return paid;
});

final adminDashboardStatsProvider =
    FutureProvider<AdminDashboardStats>((ref) async {
  final user = ref.watch(currentUserProvider);
  final repo = ref.watch(orderRepositoryProvider);

  if (repo is ApiOrderRepository) {
    if (user == null || (!user.isAdmin && !user.isSuperAdmin)) {
      return const AdminDashboardStats(
        totalOrders: 0,
        pesananBaru: 0,
        menungguVerifikasi: 0,
        diproses: 0,
        siapDiambil: 0,
        selesai: 0,
        totalPenjualanTerverifikasi: 0,
      );
    }
    final res = await repo.getAdminOrdersWithSummary();
    final s = res.summary;
    return AdminDashboardStats(
      totalOrders: s.totalOrders,
      pesananBaru: s.pendingPaymentCount,
      menungguVerifikasi: 0,
      diproses: s.processingCount,
      siapDiambil: s.readyPickupCount,
      selesai: s.completedCount,
      totalPenjualanTerverifikasi: s.verifiedRevenue,
      jumlahTransaksiMasuk: s.paidOrdersCount,
      uangMasukHariIni: 0,
      sandboxSettledCount: s.sandboxSettledCount,
      sandboxSettledRevenue: s.sandboxSettledRevenue,
    );
  }

  await repo.checkAndExpireOrders();
  final all = await repo.getAllOrders();
  final now = DateTime.now();

  int pesananBaru = 0;
  int menungguVerifikasi = 0;
  int diproses = 0;
  int siapDiambil = 0;
  int selesai = 0;
  int revenue = 0;
  int paidCount = 0;
  int todayRevenue = 0;

  for (final o in all) {
    if (o.orderStatus == OrderStatus.menungguPembayaran) {
      pesananBaru++;
      if (o.paymentStatus == 'pending_verification') {
        menungguVerifikasi++;
      }
    } else if (o.orderStatus == OrderStatus.diproses) {
      diproses++;
    } else if (o.orderStatus == OrderStatus.siapDiambil) {
      siapDiambil++;
    } else if (o.orderStatus == OrderStatus.selesai) {
      selesai++;
    }

    if (o.paymentStatus == 'paid') {
      revenue += o.grandTotal;
      paidCount++;
      final paidTime = o.paidAt ?? o.orderDate;
      if (paidTime.year == now.year &&
          paidTime.month == now.month &&
          paidTime.day == now.day) {
        todayRevenue += o.grandTotal;
      }
    }
  }

  return AdminDashboardStats(
    totalOrders: all.length,
    pesananBaru: pesananBaru,
    menungguVerifikasi: menungguVerifikasi,
    diproses: diproses,
    siapDiambil: siapDiambil,
    selesai: selesai,
    totalPenjualanTerverifikasi: revenue,
    jumlahTransaksiMasuk: paidCount,
    uangMasukHariIni: todayRevenue,
  );
});

class AdminOrderController {
  final Ref _ref;
  String? lastErrorMessage;

  AdminOrderController(this._ref);

  Future<bool> verifyPayment(String idOrder, {required bool approve}) async {
    lastErrorMessage =
        'Verifikasi pembayaran manual dinonaktifkan. Status pembayaran QRIS diverifikasi otomatis melalui Midtrans.';
    return false;
  }

  Future<bool> markOrderReadyForPickup(String idOrder) async {
    final repo = _ref.read(orderRepositoryProvider);
    final user = _ref.read(currentUserProvider);
    final adminId = user?.id ?? '';
    lastErrorMessage = null;

    try {
      await repo.markOrderReadyForPickup(idOrder, adminId: adminId);
      _invalidateAll();
      return true;
    } on ApiException catch (e) {
      lastErrorMessage = e.message;
      return false;
    } catch (_) {
      lastErrorMessage =
          'Gagal menandai pesanan Siap Diambil. Periksa koneksi jaringan Anda.';
      return false;
    }
  }

  Future<PickupValidationResult?> validatePickupCodeDetailed(
    String code,
  ) async {
    final repo = _ref.read(orderRepositoryProvider);
    lastErrorMessage = null;

    if (repo is ApiOrderRepository) {
      try {
        return await repo.validatePickupCodeWithToken(code);
      } on ApiException catch (e) {
        lastErrorMessage = e.message;
        return null;
      } catch (_) {
        lastErrorMessage =
            'Gagal menghubungi server saat memvalidasi kode pengambilan.';
        return null;
      }
    }

    final order = await repo.validatePickupCode(code);
    if (order == null) {
      lastErrorMessage = 'Kode pickup tidak valid atau belum siap diambil.';
      return null;
    }
    return PickupValidationResult(
      order: order,
      confirmationToken: 'mock_token',
      normalizedCode: code.trim().toUpperCase(),
    );
  }

  Future<OrderModel?> validatePickupCode(String code) async {
    final res = await validatePickupCodeDetailed(code);
    return res?.order;
  }

  Future<bool> completePickupHandover({
    required String idOrder,
    required String pickupCode,
    required String confirmationToken,
  }) async {
    final repo = _ref.read(orderRepositoryProvider);
    final user = _ref.read(currentUserProvider);
    final adminId = user?.id ?? '';
    lastErrorMessage = null;

    try {
      if (repo is ApiOrderRepository) {
        await repo.completePickupHandover(
          idOrder: idOrder,
          pickupCode: pickupCode,
          confirmationToken: confirmationToken,
        );
      } else {
        await repo.confirmPickupHandover(idOrder, adminId: adminId);
      }
      _invalidateAll();
      return true;
    } on ApiException catch (e) {
      lastErrorMessage = e.message;
      return false;
    } catch (_) {
      lastErrorMessage =
          'Gagal mengonfirmasi penyerahan barang. Periksa koneksi jaringan Anda.';
      return false;
    }
  }

  Future<bool> confirmPickupHandover(String idOrder) async {
    final repo = _ref.read(orderRepositoryProvider);
    final user = _ref.read(currentUserProvider);
    final adminId = user?.id ?? '';
    lastErrorMessage = null;

    try {
      await repo.confirmPickupHandover(idOrder, adminId: adminId);
      _invalidateAll();
      return true;
    } on ApiException catch (e) {
      lastErrorMessage = e.message;
      return false;
    } catch (_) {
      lastErrorMessage = 'Gagal mengonfirmasi penyerahan barang.';
      return false;
    }
  }

  void _invalidateAll() {
    _ref.invalidate(adminOrdersListProvider);
    _ref.invalidate(adminDashboardStatsProvider);
    _ref.invalidate(adminIncomingPaymentsProvider);
    _ref.invalidate(saDashboardStatsProvider);
    _ref.invalidate(saPaymentsListProvider);
    _ref.invalidate(customerOrdersProvider);
    _ref.invalidate(adminNotificationsProvider);
    _ref.invalidate(adminUnreadCountProvider);
    _ref.invalidate(userNotificationsProvider);
    _ref.invalidate(unreadNotificationsCountProvider);
    _ref.invalidate(saNotificationsProvider);
    _ref.invalidate(saUnreadCountProvider);
    _ref.invalidate(filteredProductsProvider);
  }
}

final adminOrderControllerProvider = Provider<AdminOrderController>((ref) {
  return AdminOrderController(ref);
});
