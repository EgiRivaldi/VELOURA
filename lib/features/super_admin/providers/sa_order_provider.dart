import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/order_model.dart';
import '../../auth/auth_provider.dart';
import '../../customer/providers/order_provider.dart';

class SADashboardStats {
  final int totalPesanan;
  final int pembayaranBerhasil;
  final int menungguVerifikasi;
  final int siapDiambil;
  final int pesananSelesai;
  final int totalNominalTerverifikasi;

  const SADashboardStats({
    required this.totalPesanan,
    required this.pembayaranBerhasil,
    required this.menungguVerifikasi,
    required this.siapDiambil,
    required this.pesananSelesai,
    required this.totalNominalTerverifikasi,
  });

  String get formattedRevenue {
    final str = totalNominalTerverifikasi.toString();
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
}

final saDashboardStatsProvider = FutureProvider<SADashboardStats>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user != null && user.isBackendSynced) {
    // Isolasi data: Super Admin nyata tidak menerima statistik transaksi dummy
    return const SADashboardStats(
      totalPesanan: 0,
      pembayaranBerhasil: 0,
      menungguVerifikasi: 0,
      siapDiambil: 0,
      pesananSelesai: 0,
      totalNominalTerverifikasi: 0,
    );
  }
  final repo = ref.watch(orderRepositoryProvider);
  await repo.checkAndExpireOrders();
  final all = await repo.getAllOrders();

  int pembayaranBerhasil = 0;
  int menungguVerifikasi = 0;
  int siapDiambil = 0;
  int pesananSelesai = 0;
  int totalNominalTerverifikasi = 0;

  for (final o in all) {
    if (o.paymentStatus == 'paid') {
      pembayaranBerhasil++;
      totalNominalTerverifikasi += o.grandTotal;
    } else if (o.paymentStatus == 'pending_verification') {
      menungguVerifikasi++;
    }

    if (o.orderStatus == OrderStatus.siapDiambil) {
      siapDiambil++;
    } else if (o.orderStatus == OrderStatus.selesai) {
      pesananSelesai++;
    }
  }

  return SADashboardStats(
    totalPesanan: all.length,
    pembayaranBerhasil: pembayaranBerhasil,
    menungguVerifikasi: menungguVerifikasi,
    siapDiambil: siapDiambil,
    pesananSelesai: pesananSelesai,
    totalNominalTerverifikasi: totalNominalTerverifikasi,
  );
});

final saPaymentsFilterProvider = StateProvider<String>((ref) => 'all');

final saPaymentsListProvider = FutureProvider<List<OrderModel>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user != null && user.isBackendSynced) {
    return [];
  }
  final repo = ref.watch(orderRepositoryProvider);
  await repo.checkAndExpireOrders();
  final all = await repo.getAllOrders();
  final filter = ref.watch(saPaymentsFilterProvider);

  switch (filter) {
    case 'paid':
      return all.where((o) => o.paymentStatus == 'paid').toList();
    case 'pending':
      return all
          .where((o) => o.paymentStatus == 'pending_verification')
          .toList();
    case 'unpaid':
      return all.where((o) => o.paymentStatus == 'unpaid').toList();
    case 'all':
    default:
      return all;
  }
});

