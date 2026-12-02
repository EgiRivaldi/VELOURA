import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/product_image_widget.dart';
import '../../../data/models/order_model.dart';
import 'customer_shell.dart';
import 'providers/order_provider.dart';

class CustomerOrdersPage extends ConsumerWidget {
  const CustomerOrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(customerOrdersProvider);
    final activeFilter = ref.watch(selectedOrderStatusFilterProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Pesanan Saya'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Filter status horizontal tabs
          Container(
            height: 52,
            color: AppColors.white,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _buildFilterChip(
                  context,
                  ref,
                  label: 'Semua',
                  status: null,
                  isSelected: activeFilter == null,
                ),
                _buildFilterChip(
                  context,
                  ref,
                  label: 'Menunggu Bayar',
                  status: OrderStatus.menungguPembayaran,
                  isSelected: activeFilter == OrderStatus.menungguPembayaran,
                ),
                _buildFilterChip(
                  context,
                  ref,
                  label: 'Diproses Toko',
                  status: OrderStatus.diproses,
                  isSelected: activeFilter == OrderStatus.diproses,
                ),
                _buildFilterChip(
                  context,
                  ref,
                  label: 'Siap Diambil 🛍️',
                  status: OrderStatus.siapDiambil,
                  isSelected: activeFilter == OrderStatus.siapDiambil,
                ),
                _buildFilterChip(
                  context,
                  ref,
                  label: 'Selesai',
                  status: OrderStatus.selesai,
                  isSelected: activeFilter == OrderStatus.selesai,
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.grey200),

          // Daftar Pesanan
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(customerOrdersProvider);
              },
              child: ordersAsync.when(
                loading: () =>
                    const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Gagal memuat pesanan: $err'),
                  ),
                ),
                data: (orders) {
                  if (orders.isEmpty) {
                    return ListView(
                      children: [
                        const SizedBox(height: 60),
                        EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: activeFilter == null
                              ? 'Belum ada pesanan'
                              : 'Tidak ada pesanan di kategori ini',
                          subtitle:
                              'Yuk, temukan tas, sepatu, sandal, dan dompet cantik favoritmu di VELOURA!',
                          buttonText: 'Mulai Belanja',
                          onButtonPressed: () {
                            ref.read(customerTabProvider.notifier).state = 0;
                          },
                        ),
                      ],
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return _OrderCard(order: order);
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
    BuildContext context,
    WidgetRef ref, {
    required String label,
    required OrderStatus? status,
    required bool isSelected,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        labelStyle: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? AppColors.white : AppColors.darkText,
        ),
        backgroundColor: AppColors.white,
        selectedColor: AppColors.primary,
        checkmarkColor: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected ? AppColors.primary : AppColors.grey300,
          ),
        ),
        onSelected: (_) {
          ref.read(selectedOrderStatusFilterProvider.notifier).state = status;
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final OrderModel order;

  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    Color badgeColor;
    Color badgeTextColor;
    switch (order.orderStatus) {
      case OrderStatus.siapDiambil:
        badgeColor = const Color(0xFF8E24AA).withValues(alpha: 0.15);
        badgeTextColor = const Color(0xFF8E24AA);
        break;
      case OrderStatus.diproses:
        badgeColor = AppColors.primary.withValues(alpha: 0.12);
        badgeTextColor = AppColors.primary;
        break;
      case OrderStatus.selesai:
        badgeColor = AppColors.success.withValues(alpha: 0.15);
        badgeTextColor = AppColors.success;
        break;
      case OrderStatus.menungguPembayaran:
        badgeColor = AppColors.warning.withValues(alpha: 0.15);
        badgeTextColor = const Color(0xFFE65100);
        break;
      case OrderStatus.dibatalkan:
      case OrderStatus.kedaluwarsa:
        badgeColor = AppColors.grey300;
        badgeTextColor = AppColors.grey700;
        break;
    }

    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final otherCount = order.items.length - 1;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header: Invoice & Status Badge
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
                        '${order.orderDate.day}/${order.orderDate.month}/${order.orderDate.year}',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.grey500),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    order.orderStatus.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: badgeTextColor,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20, color: AppColors.grey200),

            // Item Preview
            if (firstItem != null)
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 50,
                      height: 50,
                      child: ProductImageWidget(
                        imageUrl: firstItem.imageUrl ?? '',
                        category: firstItem.categoryName ?? 'Fashion',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          firstItem.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${firstItem.quantity} pcs (${firstItem.selectedColor}, ${firstItem.selectedSize})',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.grey700,
                          ),
                        ),
                        if (otherCount > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '+ $otherCount produk lainnya',
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 14),

            // Bottom: Grand Total & Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Belanja:',
                      style: TextStyle(fontSize: 11, color: AppColors.grey500),
                    ),
                    Text(
                      order.formattedTotalAmount,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    if (order.orderStatus == OrderStatus.siapDiambil) ...[
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF8E24AA),
                          foregroundColor: AppColors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.qr_code_rounded, size: 16),
                        label: const Text(
                          'Kode Pickup',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          context.push('/pickup/${order.idOrder}');
                        },
                      ),
                      const SizedBox(width: 8),
                    ] else if (order.orderStatus ==
                        OrderStatus.menungguPembayaran) ...[
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: AppColors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Bayar',
                          style: TextStyle(fontSize: 11),
                        ),
                        onPressed: () {
                          context.push('/payment/${order.idOrder}');
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.darkText,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Detail', style: TextStyle(fontSize: 11)),
                      onPressed: () {
                        context.push('/orders/${order.idOrder}');
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
