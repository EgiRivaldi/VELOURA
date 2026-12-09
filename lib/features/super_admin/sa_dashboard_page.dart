import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../notifications/providers/notification_provider.dart';
import 'providers/sa_store_admins_provider.dart';

class SADashboardPage extends ConsumerWidget {
  const SADashboardPage({super.key});

  String _rupiah(int amount) {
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashAsync = ref.watch(superAdminBusinessDashboardProvider);
    final env = ref.watch(saDashboardEnvironmentProvider);
    final unreadAsync = ref.watch(saUnreadCountProvider);
    final unreadCount = unreadAsync.valueOrNull ?? 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Super Admin Dashboard'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: unreadCount > 0
                ? Badge.count(
                    count: unreadCount,
                    backgroundColor: AppColors.accent,
                    child: const Icon(Icons.notifications_outlined),
                  )
                : const Icon(Icons.notifications_outlined),
            tooltip: 'Notifikasi Super Admin',
            onPressed: () {
              context.push('/sa-notifications');
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(superAdminBusinessDashboardProvider);
          ref.invalidate(saUnreadCountProvider);
          try {
            await ref.read(superAdminBusinessDashboardProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            // Header Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF26212B), AppColors.accent],
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Row(
                children: [
                  Icon(Icons.query_stats_rounded,
                      color: AppColors.white, size: 36),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Owner Monitoring Panel VELOURA',
                          style: TextStyle(
                            color: AppColors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Data Nyata MariaDB • Click & Collect Metrics',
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
            const SizedBox(height: 14),

            // Toggle Environment (Sandbox vs Production)
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Sandbox (Simulasi)')),
                    selected: env == 'sandbox',
                    selectedColor: const Color(0xFFFFF3E0),
                    onSelected: (_) => ref
                        .read(saDashboardEnvironmentProvider.notifier)
                        .state = 'sandbox',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('Production (Nyata)')),
                    selected: env == 'production',
                    selectedColor: AppColors.success.withValues(alpha: 0.16),
                    onSelected: (_) => ref
                        .read(saDashboardEnvironmentProvider.notifier)
                        .state = 'production',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            dashAsync.when(
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              ),
              error: (err, _) => Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text('Gagal memuat dashboard: $err',
                          textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () =>
                            ref.invalidate(superAdminBusinessDashboardProvider),
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (data) {
                final lifetime =
                    data['lifetime_metrics'] as Map<String, dynamic>? ?? {};
                final period =
                    data['period_metrics'] as Map<String, dynamic>? ?? {};
                final periodInfo =
                    data['period'] as Map<String, dynamic>? ?? {};

                final prodRev =
                    (period['production_verified_revenue'] as num?)?.toInt() ??
                        0;
                final prodCount =
                    (period['production_verified_count'] as num?)?.toInt() ?? 0;
                final sandboxSales =
                    (period['sandbox_sales_total'] as num?)?.toInt() ?? 0;
                final sandboxCount =
                    (period['sandbox_verified_count'] as num?)?.toInt() ?? 0;
                final reconCount =
                    (lifetime['reconciliation_required_count'] as num?)
                            ?.toInt() ??
                        0;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Production Revenue Card (Selalu terpisah dari Sandbox)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.success.withValues(alpha: 0.45),
                          width: 1.4,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pendapatan Production Terverifikasi (${periodInfo['start_date'] ?? ''} s/d ${periodInfo['end_date'] ?? ''})',
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.grey700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _rupiah(prodRev),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.success,
                            ),
                          ),
                          Text(
                            '$prodCount transaksi Production terverifikasi',
                            style: const TextStyle(
                                fontSize: 11, color: AppColors.grey500),
                          ),
                          const Divider(height: 18),
                          Text(
                            'Penjualan Sandbox (Simulasi): ${_rupiah(sandboxSales)} ($sandboxCount transaksi) - Terisolasi dari Production',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE65100),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (reconCount > 0) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.error),
                        ),
                        child: Text(
                          'Perhatian: Terdapat $reconCount transaksi yang memerlukan rekonsiliasi pembayaran.',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],

                    const Text(
                      'Ringkasan Entitas (Lifetime) & Periode',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.5,
                      children: [
                        _MetricTile(
                          icon: Icons.people_outline,
                          label: 'Total Customer',
                          value: '${lifetime['total_customers'] ?? 0}',
                          color: AppColors.primary,
                        ),
                        _MetricTile(
                          icon: Icons.admin_panel_settings_outlined,
                          label: 'Admin Toko Aktif',
                          value: '${lifetime['active_store_admins'] ?? 0}',
                          color: const Color(0xFF8E24AA),
                        ),
                        _MetricTile(
                          icon: Icons.inventory_2_outlined,
                          label: 'Produk Aktif',
                          value: '${lifetime['active_products'] ?? 0}',
                          color: AppColors.info,
                        ),
                        _MetricTile(
                          icon: Icons.style_outlined,
                          label: 'Total Varian',
                          value: '${lifetime['total_variants'] ?? 0}',
                          color: AppColors.accent,
                        ),
                        _MetricTile(
                          icon: Icons.receipt_long,
                          label: 'Pesanan (Periode)',
                          value: '${period['total_orders'] ?? 0}',
                          color: const Color(0xFFE65100),
                        ),
                        _MetricTile(
                          icon: Icons.check_circle_outline,
                          label: 'Pesanan Selesai',
                          value: '${period['completed_orders'] ?? 0}',
                          color: AppColors.success,
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 22),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: AppColors.grey700),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
