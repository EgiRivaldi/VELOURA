import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/order_model.dart';
import 'admin_shell.dart';
import '../super_admin/providers/sa_store_admins_provider.dart';
import 'providers/admin_order_provider.dart';

class AdminDashboardPage extends ConsumerWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminDashboardStatsProvider);
    final ordersAsync = ref.watch(adminOrdersListProvider);
    final incomingAsync = ref.watch(adminIncomingPaymentsProvider);
    final opDashAsync = ref.watch(adminOperationalDashboardProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Dashboard Admin Toko'),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(adminDashboardStatsProvider);
          ref.invalidate(adminOrdersListProvider);
          ref.invalidate(adminIncomingPaymentsProvider);
          ref.invalidate(adminOperationalDashboardProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner Identitas Toko
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.accent],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.storefront_rounded,
                        color: AppColors.white, size: 36),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'VELOURA',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Panel Operasional Kasir & Click & Collect',
                            style: TextStyle(
                              color: AppColors.white,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              Text(
                'Ringkasan Transaksi Real-Time',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                    ),
              ),
              const SizedBox(height: 12),

              statsAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (err, _) => Text('Gagal memuat ringkasan: $err'),
                data: (stats) {
                  return Column(
                    children: [
                      // Kartu Saldo / Uang Masuk Toko
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        margin: const EdgeInsets.only(bottom: 14),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.success.withValues(alpha: 0.45),
                            width: 1.4,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: AppColors.cardShadow,
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(alpha: 0.12),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.account_balance_wallet_rounded,
                                color: AppColors.success,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Total Uang Masuk Toko',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.grey700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    stats.formattedPenjualan,
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF2E7D32),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Hari ini: ${stats.formattedUangMasukHariIni} • ${stats.jumlahTransaksiMasuk} transaksi lunas (Production)',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.grey700,
                                    ),
                                  ),
                                  if (stats.sandboxSettledCount > 0) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Sandbox Simulator: ${stats.sandboxSettledCount} transaksi (${stats.formattedSandboxRevenue}) - Bukan uang nyata',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFE65100),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.4,
                        children: [
                          _StatCard(
                            icon: Icons.pending_actions_rounded,
                            label: 'Menunggu Bayar',
                            value: '${stats.pesananBaru}',
                            color: const Color(0xFFE65100),
                            onTap: () {
                              ref.read(adminOrderFilterProvider.notifier).state =
                                  'menunggu_pembayaran';
                              ref.read(adminTabProvider.notifier).state = 2; // Orders tab
                            },
                          ),
                          _StatCard(
                            icon: Icons.inventory_2_outlined,
                            label: 'Sedang Disiapkan',
                            value: '${stats.diproses}',
                            color: AppColors.primary,
                            onTap: () {
                              ref.read(adminOrderFilterProvider.notifier).state =
                                  'diproses';
                              ref.read(adminTabProvider.notifier).state = 2;
                            },
                          ),
                          _StatCard(
                            icon: Icons.storefront_outlined,
                            label: 'Siap Diambil',
                            value: '${stats.siapDiambil}',
                            color: const Color(0xFF8E24AA),
                            onTap: () {
                              ref.read(adminOrderFilterProvider.notifier).state =
                                  'siap_diambil';
                              ref.read(adminTabProvider.notifier).state = 2;
                            },
                          ),
                          _StatCard(
                            icon: Icons.check_circle_outline_rounded,
                            label: 'Pesanan Selesai',
                            value: '${stats.selesai}',
                            color: AppColors.success,
                            onTap: () {
                              ref.read(adminOrderFilterProvider.notifier).state =
                                  'selesai';
                              ref.read(adminTabProvider.notifier).state = 2;
                            },
                          ),
                          _StatCard(
                            icon: Icons.receipt_long_outlined,
                            label: 'Pesanan Baru',
                            value: '${stats.pesananBaru}',
                            color: AppColors.info,
                            onTap: () {
                              ref.read(adminOrderFilterProvider.notifier).state =
                                  'all';
                              ref.read(adminTabProvider.notifier).state = 2;
                            },
                          ),
                          _StatCard(
                            icon: Icons.monetization_on_outlined,
                            label: 'Uang Masuk Hari Ini',
                            value: stats.formattedUangMasukHariIni,
                            color: const Color(0xFF2E7D32),
                            isCurrency: true,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),

              // Ringkasan Produk & Inventori Operasional (Nyata dari MariaDB)
              Text(
                'Ringkasan Produk & Inventori Toko',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                    ),
              ),
              const SizedBox(height: 8),
              opDashAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Text('Gagal memuat inventori: $err'),
                data: (opData) {
                  final prod =
                      opData['products'] as Map<String, dynamic>? ?? {};
                  final lowList = (prod['low_stock_variants'] as List? ?? [])
                      .whereType<Map<String, dynamic>>()
                      .toList();
                  final recentInv =
                      (opData['recent_inventory_activities'] as List? ?? [])
                          .whereType<Map<String, dynamic>>()
                          .toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Card(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _miniOp('Aktif', '${prod['active'] ?? 0}',
                                  AppColors.success),
                              _miniOp('Nonaktif', '${prod['inactive'] ?? 0}',
                                  AppColors.grey700),
                              _miniOp('Habis', '${prod['out_of_stock'] ?? 0}',
                                  AppColors.error),
                              _miniOp(
                                  'Stok Rendah',
                                  '${prod['low_stock_variants_count'] ?? 0}',
                                  const Color(0xFFE65100)),
                            ],
                          ),
                        ),
                      ),
                      if (lowList.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Card(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Varian Stok Rendah',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFE65100),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ...lowList.take(5).map((v) => Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${v['product_name']} (${v['color']}/${v['size']})',
                                              style:
                                                  const TextStyle(fontSize: 11),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            'Tersedia: ${v['available_stock']}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.error,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (recentInv.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Card(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Aktivitas Inventori Terbaru',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ...recentInv.take(5).map((a) => Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: Text(
                                        '${a['product_name']} (${a['variant_label']}): ${a['previous_stock']} -> ${a['new_stock']} (${a['reason']})',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.grey700,
                                        ),
                                      ),
                                    )),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),

              // Riwayat Uang Masuk Terbaru
              Text(
                'Riwayat Uang Masuk Terbaru',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                    ),
              ),
              const SizedBox(height: 8),
              incomingAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Text('Gagal memuat uang masuk: $err'),
                data: (paidOrders) {
                  if (paidOrders.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Text(
                          'Belum ada uang masuk terverifikasi.',
                          style: TextStyle(color: AppColors.grey500),
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: paidOrders.take(5).map((order) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                AppColors.success.withValues(alpha: 0.14),
                            child: const Icon(
                              Icons.arrow_downward_rounded,
                              color: AppColors.success,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            '+${order.formattedTotalAmount}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: Color(0xFF2E7D32),
                            ),
                          ),
                          subtitle: Text(
                            '${order.customerName} • ${order.paymentMethod}\n${order.invoiceNumber}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          isThreeLine: true,
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.success.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'LUNAS',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2E7D32),
                              ),
                            ),
                          ),
                          onTap: () => context.push('/orders/${order.idOrder}'),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 24),

              // Daftar Pesanan Terbaru
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Pesanan Masuk Terbaru',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.darkText,
                        ),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(adminTabProvider.notifier).state = 2;
                    },
                    child: const Text('Lihat Semua'),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              ordersAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Text('Gagal: $err'),
                data: (orders) {
                  if (orders.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Text(
                          'Belum ada pesanan masuk.',
                          style: TextStyle(color: AppColors.grey500),
                        ),
                      ),
                    );
                  }

                  final recent = orders.take(4).toList();
                  return Column(
                    children: recent.map((order) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ListTile(
                          title: Text(
                            order.invoiceNumber,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            '${order.customerName} • ${order.formattedTotalAmount}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              order.orderStatus.label,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          onTap: () {
                            context.push('/orders/${order.idOrder}');
                          },
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
  Widget _miniOp(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.grey700),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool isCurrency;
  final VoidCallback? onTap;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.isCurrency = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  if (onTap != null)
                    const Icon(Icons.arrow_forward_ios_rounded,
                        size: 12, color: AppColors.grey500),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isCurrency ? 14 : 18,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.grey700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
