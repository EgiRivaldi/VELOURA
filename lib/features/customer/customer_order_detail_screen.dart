import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/product_image_widget.dart';
import '../../../data/models/order_model.dart';
import '../auth/auth_provider.dart';
import 'providers/order_provider.dart';

class CustomerOrderDetailScreen extends ConsumerWidget {
  final String idOrder;

  const CustomerOrderDetailScreen({
    super.key,
    required this.idOrder,
  });

  void _copyToClipboard(BuildContext context, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label berhasil disalin!'),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderAsync = ref.watch(orderDetailProvider(idOrder));
    final user = ref.watch(currentUserProvider);
    final currentUserId = user?.id ?? 'usr_cust_01';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Detail Pesanan'),
        centerTitle: true,
      ),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.error,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  'Gagal memuat detail pesanan: $err',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () => ref.invalidate(orderDetailProvider(idOrder)),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
        data: (order) {
          if (order == null) {
            return const Center(child: Text('Pesanan tidak ditemukan.'));
          }

          // Isolasi data: customer hanya dapat melihat pesanan miliknya
          if (user?.isCustomer == true && order.idUser != currentUserId) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_outline,
                        size: 64, color: AppColors.error),
                    const SizedBox(height: 12),
                    const Text(
                      'Akses Ditolak',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Anda tidak memiliki izin untuk melihat pesanan pengguna lain.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: AppColors.grey700),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => context.pop(),
                      child: const Text('Kembali'),
                    ),
                  ],
                ),
              ),
            );
          }

          final isReady = order.orderStatus == OrderStatus.siapDiambil;
          final isCompleted = order.orderStatus == OrderStatus.selesai;
          final isUnpaid = order.orderStatus == OrderStatus.menungguPembayaran;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Status Stepper
                _buildTimelineCard(order),
                const SizedBox(height: 16),

                // 2. Banner Pickup Code (HANYA MUNCUL JIKA STATUS SIAP DIAMBIL)
                if (isReady && order.pickupCode != null) ...[
                  _buildPickupCodeBanner(context, order),
                  const SizedBox(height: 16),
                ],

                // 3. Info Invoice & Tanggal
                _buildInvoiceHeaderCard(context, order),
                const SizedBox(height: 16),

                // 4. Daftar Barang Pesanan
                _buildOrderItemsCard(order),
                const SizedBox(height: 16),

                // 5. Lokasi Pengambilan Toko VELOURA
                _buildStoreInfoCard(order),
                const SizedBox(height: 16),

                // 6. Rincian Pembayaran
                _buildPaymentSummaryCard(order),
                const SizedBox(height: 24),

                // 7. Tombol Aksi Kontekstual
                if (isUnpaid) ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.payment_rounded),
                    label: const Text('Buka Instruksi Pembayaran'),
                    onPressed: () {
                      context.push('/payment/${order.idOrder}');
                    },
                  ),
                ] else if (isReady) ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF8E24AA), // Purple accent
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.qr_code_rounded),
                    label: const Text('Buka Tiket Pengambilan (Pickup Code)'),
                    onPressed: () {
                      context.push('/pickup/${order.idOrder}');
                    },
                  ),
                ] else if (isCompleted) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.success),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_rounded,
                            color: AppColors.success, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Diserahkan oleh kasir: ${order.handledByAdminName ?? order.handledByAdmin ?? 'Staf Toko VELOURA'}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTimelineCard(OrderModel order) {
    int activeStep = 0;
    if (order.orderStatus == OrderStatus.menungguPembayaran) {
      activeStep = 0;
    } else if (order.orderStatus == OrderStatus.diproses) {
      activeStep = 1;
    } else if (order.orderStatus == OrderStatus.siapDiambil) {
      activeStep = 2;
    } else if (order.orderStatus == OrderStatus.selesai) {
      activeStep = 3;
    }

    final isCancelled = order.orderStatus == OrderStatus.dibatalkan;
    final isExpired = order.orderStatus == OrderStatus.kedaluwarsa;

    if (isCancelled || isExpired) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.info_outline, color: AppColors.error, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isCancelled ? 'Pesanan Dibatalkan' : 'Pesanan Kedaluwarsa',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppColors.error,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Reservasi barang telah dibatalkan dan dikembalikan ke stok toko.',
                    style: TextStyle(fontSize: 11, color: AppColors.darkText),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Lacak Status Click & Collect',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _buildStepPoint('1', 'Bayar', activeStep >= 0, activeStep == 0),
              _buildStepLine(activeStep >= 1),
              _buildStepPoint('2', 'Disiapkan', activeStep >= 1, activeStep == 1),
              _buildStepLine(activeStep >= 2),
              _buildStepPoint('3', 'Siap', activeStep >= 2, activeStep == 2),
              _buildStepLine(activeStep >= 3),
              _buildStepPoint('4', 'Selesai', activeStep >= 3, activeStep == 3),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepPoint(
      String step, String label, bool isReached, bool isCurrent) {
    return Expanded(
      child: Column(
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor:
                isReached ? AppColors.primary : AppColors.grey300,
            child: Text(
              step,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: isReached ? AppColors.white : AppColors.grey700,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
              color: isCurrent ? AppColors.primary : AppColors.grey700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepLine(bool isActive) {
    return Container(
      width: 24,
      height: 2,
      margin: const EdgeInsets.only(bottom: 16),
      color: isActive ? AppColors.primary : AppColors.grey300,
    );
  }

  Widget _buildPickupCodeBanner(BuildContext context, OrderModel order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF8E24AA), AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.storefront_rounded,
                  color: AppColors.white, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'SIAP DIAMBIL DI TOKO VELOURA',
                  style: const TextStyle(
                    color: AppColors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    letterSpacing: 0.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    order.pickupCode ?? 'TWL-XXXXXX',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2.0,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded,
                        color: AppColors.primary, size: 20),
                    tooltip: 'Salin Kode',
                    onPressed: () => _copyToClipboard(
                      context,
                      order.pickupCode ?? '',
                      'Kode Pickup',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tunjukkan kode ini kepada kasir toko VELOURA',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.white, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceHeaderCard(BuildContext context, OrderModel order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Nomor Invoice',
                style: TextStyle(fontSize: 12, color: AppColors.grey500),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: InkWell(
                  onTap: () =>
                      _copyToClipboard(context, order.invoiceNumber, 'Invoice'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          order.invoiceNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.copy_rounded,
                          size: 14, color: AppColors.primary),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Waktu Pemesanan',
                style: TextStyle(fontSize: 12, color: AppColors.grey500),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${order.orderDate.day}/${order.orderDate.month}/${order.orderDate.year} ${order.orderDate.hour.toString().padLeft(2, '0')}:${order.orderDate.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(fontSize: 12, color: AppColors.darkText),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Divider(height: 16, color: AppColors.grey200),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Status Pesanan',
                style: TextStyle(fontSize: 12, color: AppColors.grey500),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    order.orderStatus.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItemsCard(OrderModel order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Daftar Produk',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkText,
                ),
              ),
              Text(
                '${order.totalItemCount} Item',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const Divider(height: 16, color: AppColors.grey200),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: order.items.length,
            separatorBuilder: (context, index) =>
                const Divider(height: 16, color: AppColors.grey200),
            itemBuilder: (context, index) {
              final item = order.items[index];
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 50,
                      height: 50,
                      child: ProductImageWidget(
                        imageUrl: item.imageUrl ?? '',
                        category: item.categoryName ?? 'Fashion',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Size: ${item.selectedSize} | Warna: ${item.selectedColor}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.grey700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                '${item.quantity} × ${item.formattedPrice}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.grey700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              item.formattedSubtotal,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStoreInfoCard(OrderModel order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.storefront_rounded, color: AppColors.primary, size: 20),
              SizedBox(width: 8),
              Text(
                'Lokasi Toko Fisik',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            order.storeLocation,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.grey700,
              height: 1.3,
            ),
          ),
          if (order.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Catatan: "${order.notes}"',
                style: const TextStyle(fontSize: 11, color: AppColors.darkText),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPaymentSummaryCard(OrderModel order) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Informasi Pembayaran',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          const Divider(height: 16, color: AppColors.grey200),
          _buildInfoRow('Metode Pembayaran', order.paymentMethod),
          const SizedBox(height: 8),
          _buildInfoRow('Status Pembayaran', order.paymentStatus.toUpperCase()),
          const SizedBox(height: 8),
          _buildInfoRow('Subtotal Produk', order.formattedSubtotal),
          const SizedBox(height: 8),
          _buildInfoRow('Biaya Admin', order.formattedAdminFee),
          const Divider(height: 16, color: AppColors.grey200),
          _buildInfoRow(
            'Grand Total',
            order.formattedTotalAmount,
            isBold: true,
            isPrimary: true,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value, {
    bool isBold = false,
    bool isPrimary = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: AppColors.grey700,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14 : 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: isPrimary ? AppColors.primary : AppColors.darkText,
          ),
        ),
      ],
    );
  }
}

