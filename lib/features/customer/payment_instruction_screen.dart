import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import '../../../data/models/order_model.dart';
import '../auth/auth_provider.dart';
import 'providers/order_provider.dart';

class PaymentInstructionScreen extends ConsumerStatefulWidget {
  final String idOrder;

  const PaymentInstructionScreen({
    super.key,
    required this.idOrder,
  });

  @override
  ConsumerState<PaymentInstructionScreen> createState() =>
      _PaymentInstructionScreenState();
}

class _PaymentInstructionScreenState
    extends ConsumerState<PaymentInstructionScreen> {
  bool _isActionLoading = false;

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label berhasil disalin!'),
        backgroundColor: AppColors.primary,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '-';
    final local = dt.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final yyyy = local.year.toString();
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$dd/$mm/$yyyy $hh:$min';
  }

  Future<void> _cancelOrder(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Batalkan Pesanan?'),
        content: Text(
          'Apakah Anda yakin ingin membatalkan pesanan ${order.invoiceNumber}? Reservasi stok akan dilepaskan kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Kembali'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isActionLoading = true);
    try {
      final ok = await ref
          .read(orderActionProvider.notifier)
          .cancelOrder(order.idOrder);

      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pesanan berhasil dibatalkan dan reservasi stok telah dilepaskan.',
            ),
            backgroundColor: AppColors.info,
          ),
        );
      } else {
        final err = ref.read(orderActionProvider.notifier).lastErrorMessage ??
            'Gagal membatalkan pesanan.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderAsync = ref.watch(orderDetailProvider(widget.idOrder));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Pembayaran QRIS'),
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
                  'Gagal memuat pesanan: $err',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () =>
                      ref.invalidate(orderDetailProvider(widget.idOrder)),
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

          final user = ref.watch(currentUserProvider);
          if (user?.isCustomer == true && order.idUser != user!.id) {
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
                      'Instruksi pembayaran ini bukan milik akun Anda.',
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

          final isUnpaid = order.orderStatus == OrderStatus.menungguPembayaran &&
              order.paymentStatus != 'paid';

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Status Banner Pesanan
                _buildStatusBanner(order),
                const SizedBox(height: 16),

                // 2. Pemberitahuan Jujur Status Integrasi QRIS (Tanpa QRIS Palsu)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFFFB300),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.qr_code_2_rounded,
                        color: Color(0xFFE65100),
                        size: 28,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Status Layanan Pembayaran QRIS',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFFE65100),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              order.paymentNotice ??
                                  'Pesanan tersimpan. Layanan pembayaran QRIS sedang dalam tahap integrasi.',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.darkText,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. Ringkasan Tagihan & Reservasi Stok Nyata
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: const [
                      BoxShadow(
                        color: AppColors.cardShadow,
                        blurRadius: 10,
                        offset: Offset(0, 3),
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
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.grey500,
                            ),
                          ),
                          InkWell(
                            onTap: () => _copyToClipboard(
                              order.invoiceNumber,
                              'Nomor Invoice',
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  order.invoiceNumber,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.copy_rounded,
                                  size: 14,
                                  color: AppColors.primary,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 22, color: AppColors.grey200),
                      _infoRow('Metode Pembayaran', 'QRIS'),
                      const SizedBox(height: 8),
                      _infoRow('Status Pesanan', order.orderStatus.label),
                      const SizedBox(height: 8),
                      _infoRow(
                        'Status Pembayaran',
                        _paymentStatusLabel(order.paymentStatus),
                      ),
                      const SizedBox(height: 8),
                      _infoRow(
                        'Status Reservasi Stok',
                        _reservationStatusLabel(order.reservationStatus),
                      ),
                      if (order.reservationExpiresAt != null) ...[
                        const SizedBox(height: 8),
                        _infoRow(
                          'Batas Waktu Reservasi',
                          _formatDateTime(order.reservationExpiresAt),
                        ),
                      ],
                      const Divider(height: 22, color: AppColors.grey200),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Tagihan',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkText,
                            ),
                          ),
                          Text(
                            order.formattedTotalAmount,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // 4. Aksi Pembatalan (Khusus pesanan belum dibayar)
                if (isUnpaid && order.canCancel) ...[
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isActionLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cancel_outlined),
                    label: const Text('Batalkan Pesanan'),
                    onPressed:
                        _isActionLoading ? null : () => _cancelOrder(order),
                  ),
                  const SizedBox(height: 10),
                ],

                // 5. Tombol Detail Pesanan Lengkap
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    minimumSize: const Size(double.infinity, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    context.push('/orders/${order.idOrder}');
                  },
                  child: const Text('Buka Detail Pesanan Lengkap'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _paymentStatusLabel(String status) {
    switch (status) {
      case 'paid':
        return 'Lunas';
      case 'pending':
        return 'Menunggu Konfirmasi Gateway';
      case 'cancelled':
        return 'Dibatalkan';
      case 'expired':
        return 'Kedaluwarsa';
      case 'unpaid':
      default:
        return 'Belum Dibayar';
    }
  }

  String _reservationStatusLabel(String status) {
    switch (status) {
      case 'reserved':
        return 'Stok Direservasi';
      case 'released':
        return 'Reservasi Dilepaskan';
      case 'committed':
        return 'Terkonfirmasi Terjual';
      case 'expired':
        return 'Reservasi Kedaluwarsa';
      default:
        return status;
    }
  }

  Widget _infoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.grey700),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.darkText,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusBanner(OrderModel order) {
    Color bg;
    Color fg;
    IconData icon;
    String title;
    String sub;

    if (order.orderStatus == OrderStatus.dibatalkan) {
      bg = AppColors.error.withValues(alpha: 0.12);
      fg = AppColors.error;
      icon = Icons.cancel_outlined;
      title = 'Pesanan Dibatalkan';
      sub = 'Reservasi stok telah dilepaskan kembali ke inventori.';
    } else if (order.orderStatus == OrderStatus.kedaluwarsa) {
      bg = AppColors.grey300;
      fg = AppColors.grey700;
      icon = Icons.timer_off_outlined;
      title = 'Pesanan Kedaluwarsa';
      sub = 'Batas waktu reservasi berakhir dan stok telah dilepaskan.';
    } else if (order.paymentStatus == 'paid') {
      bg = AppColors.success.withValues(alpha: 0.15);
      fg = AppColors.success;
      icon = Icons.check_circle_rounded;
      title = 'Pembayaran Lunas';
      sub = 'Pesanan Anda sedang diproses oleh toko VELOURA.';
    } else {
      bg = AppColors.primary.withValues(alpha: 0.12);
      fg = AppColors.primary;
      icon = Icons.receipt_long_rounded;
      title = 'Pesanan Tersimpan';
      sub = 'Menunggu integrasi pembayaran QRIS. Stok Anda sedang direservasi.';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fg.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.darkText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
