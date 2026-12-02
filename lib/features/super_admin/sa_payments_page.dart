import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/models/order_model.dart';
import 'providers/sa_order_provider.dart';

class SAPaymentsPage extends ConsumerWidget {
  const SAPaymentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsAsync = ref.watch(saPaymentsListProvider);
    final activeFilter = ref.watch(saPaymentsFilterProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Monitoring Pembayaran'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Filter Chips
          Container(
            height: 50,
            color: AppColors.white,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _buildFilterChip(ref, 'Semua', 'all', activeFilter),
                _buildFilterChip(ref, 'Terverifikasi (Lunas)', 'paid', activeFilter),
                _buildFilterChip(ref, 'Menunggu Verifikasi', 'pending', activeFilter),
                _buildFilterChip(ref, 'Belum Dibayar', 'unpaid', activeFilter),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.grey200),

          // List Pembayaran
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(saPaymentsListProvider);
              },
              child: paymentsAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('Gagal: $err')),
                data: (orders) {
                  if (orders.isEmpty) {
                    return ListView(
                      children: const [
                        SizedBox(height: 60),
                        EmptyState(
                          icon: Icons.payments_outlined,
                          title: 'Belum Ada Transaksi Pembayaran',
                          subtitle:
                              'Data transaksi pembayaran pelanggan akan tercatat di sini.',
                        ),
                      ],
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return _buildPaymentCard(context, order);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
      WidgetRef ref, String label, String value, String current) {
    final isSelected = current == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? AppColors.white : AppColors.darkText,
        ),
        backgroundColor: AppColors.white,
        selectedColor: AppColors.primary,
        checkmarkColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected ? AppColors.primary : AppColors.grey300,
          ),
        ),
        onSelected: (_) {
          ref.read(saPaymentsFilterProvider.notifier).state = value;
        },
      ),
    );
  }

  Widget _buildPaymentCard(BuildContext context, OrderModel order) {
    Color badgeColor;
    Color badgeTextColor;
    String statusLabel;

    switch (order.paymentStatus) {
      case 'paid':
        badgeColor = AppColors.success.withValues(alpha: 0.15);
        badgeTextColor = AppColors.success;
        statusLabel = 'Terverifikasi';
        break;
      case 'pending_verification':
        badgeColor = AppColors.warning.withValues(alpha: 0.15);
        badgeTextColor = const Color(0xFFE65100);
        statusLabel = 'Menunggu Verifikasi';
        break;
      case 'rejected':
        badgeColor = AppColors.error.withValues(alpha: 0.15);
        badgeTextColor = AppColors.error;
        statusLabel = 'Ditolak';
        break;
      case 'expired':
        badgeColor = AppColors.grey300;
        badgeTextColor = AppColors.grey700;
        statusLabel = 'Kedaluwarsa';
        break;
      case 'unpaid':
      default:
        badgeColor = AppColors.primary.withValues(alpha: 0.12);
        badgeTextColor = AppColors.primary;
        statusLabel = 'Belum Bayar';
        break;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        onTap: () {
          context.push('/orders/${order.idOrder}');
        },
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.invoiceNumber,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pelanggan: ${order.customerName}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.grey700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: badgeTextColor,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 18, color: AppColors.grey200),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    order.paymentMethod,
                    style: const TextStyle(fontSize: 12, color: AppColors.grey700),
                  ),
                  Text(
                    order.formattedTotalAmount,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Biaya Admin: ${order.formattedAdminFee}',
                    style: const TextStyle(fontSize: 10, color: AppColors.grey500),
                  ),
                  Text(
                    '${order.orderDate.day}/${order.orderDate.month}/${order.orderDate.year}',
                    style: const TextStyle(fontSize: 10, color: AppColors.grey500),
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
