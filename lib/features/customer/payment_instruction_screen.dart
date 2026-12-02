import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/services/device_image_picker.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import 'package:twinslady_kedaton/core/widgets/primary_button.dart';
import 'package:twinslady_kedaton/core/widgets/product_image_widget.dart';
import '../../../data/models/order_model.dart';
import '../../../data/models/payment_model.dart';
import '../auth/auth_provider.dart';
import 'providers/order_provider.dart';
import 'providers/payment_provider.dart';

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
  String? _proofImageDataUrl;

  Future<void> _pickProofImage() async {
    final picked = await DeviceImagePicker.pickImage();
    if (picked != null && mounted) {
      setState(() => _proofImageDataUrl = picked);
    }
  }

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

  Future<void> _submitVerification(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.verified_outlined, color: AppColors.primary),
            SizedBox(width: 8),
            Text('Verifikasi Pembayaran Demo'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ajukan verifikasi pembayaran demo untuk pesanan:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 6),
            Text(
              order.invoiceNumber,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.4),
                ),
              ),
              child: const Text(
                'Status akan berubah menjadi "Menunggu Verifikasi". Admin toko akan memeriksa dan menyetujui transaksi ini.',
                style: TextStyle(fontSize: 11, color: AppColors.darkText),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: AppColors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ajukan Sekarang'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isActionLoading = true);
    try {
      final ok = await ref
          .read(orderActionProvider.notifier)
          .submitVerification(
            order.idOrder,
            proofUrl: _proofImageDataUrl,
          );

      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pengajuan verifikasi berhasil dikirim ke Admin Toko VELOURA!',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal mengajukan verifikasi pembayaran.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  Future<void> _cancelOrder(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Batalkan Pesanan?'),
        content: Text(
          'Apakah Anda yakin ingin membatalkan pesanan ${order.invoiceNumber}? Stok yang direservasi akan dikembalikan.',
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
            content: Text('Pesanan berhasil dibatalkan.'),
            backgroundColor: AppColors.info,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isActionLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderAsync = ref.watch(orderDetailProvider(widget.idOrder));
    final paymentAsync = ref.watch(orderPaymentProvider(widget.idOrder));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Instruksi Pembayaran'),
        centerTitle: true,
      ),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Gagal memuat pesanan: $err'),
          ),
        ),
        data: (order) {
          if (order == null) {
            return const Center(child: Text('Pesanan tidak ditemukan.'));
          }

          final user = ref.watch(currentUserProvider);
          final currentUserId = user?.id ?? 'usr_cust_01';

          // Isolasi data: jika role customer, pastikan order milik customer yang bersangkutan
          if (user?.role == 'customer' && order.idUser != currentUserId) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.lock_outline, size: 64, color: AppColors.error),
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

          final payment = paymentAsync.valueOrNull;
          final isPending = order.paymentStatus == 'pending_verification';
          final isPaid = order.paymentStatus == 'paid';
          final isUnpaid = order.paymentStatus == 'unpaid';
          final isCancelled = order.orderStatus == OrderStatus.dibatalkan;
          final isExpired = order.orderStatus == OrderStatus.kedaluwarsa;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Status Banner
                _buildStatusBanner(order),
                const SizedBox(height: 16),

                // 2. Kotak Peringatan Simulasi Demo
                _buildDemoDisclaimer(),
                const SizedBox(height: 16),

                // 3. Kartu Pembayaran & Kode Rekening Demo
                _buildPaymentDetailsCard(order, payment),
                const SizedBox(height: 16),

                // 4. Langkah Pembayaran Click & Collect
                _buildPaymentStepsCard(order),
                const SizedBox(height: 24),

                // 5. Upload Bukti Pembayaran & Tombol Aksi
                if (isUnpaid && !isCancelled && !isExpired) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.grey200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.receipt_long_outlined,
                              color: AppColors.primary,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Bukti Pembayaran QRIS',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_proofImageDataUrl != null) ...[
                          SizedBox(
                            height: 120,
                            width: double.infinity,
                            child: ProductImageWidget(
                              imageUrl: _proofImageDataUrl!,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        OutlinedButton.icon(
                          onPressed: _isActionLoading ? null : _pickProofImage,
                          icon: const Icon(Icons.upload_file_rounded, size: 18),
                          label: Text(
                            _proofImageDataUrl == null
                                ? 'Unggah Bukti Pembayaran'
                                : 'Ganti Bukti Pembayaran',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            minimumSize: const Size(double.infinity, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    text: _isActionLoading
                        ? 'Mengirim Verifikasi...'
                        : 'Ajukan Verifikasi Pembayaran',
                    icon: Icons.verified_outlined,
                    isLoading: _isActionLoading,
                    onPressed: () => _submitVerification(order),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed:
                        _isActionLoading ? null : () => _cancelOrder(order),
                    child: const Text('Batalkan Pesanan'),
                  ),
                  const SizedBox(height: 10),
                ] else if (isPending) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.warning),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.hourglass_top_rounded,
                            color: AppColors.warning),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Verifikasi pembayaran sedang ditinjau oleh kasir VELOURA.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ] else if (isPaid) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.success),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.check_circle_rounded,
                            color: AppColors.success),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Pembayaran telah berhasil diverifikasi oleh kasir toko!',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.success,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Tombol Lihat Detail Pesanan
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

  Widget _buildStatusBanner(OrderModel order) {
    Color bg;
    Color fg;
    IconData icon;
    String title;
    String sub;

    switch (order.paymentStatus) {
      case 'paid':
        bg = AppColors.success.withValues(alpha: 0.15);
        fg = AppColors.success;
        icon = Icons.check_circle_rounded;
        title = 'Pembayaran Selesai';
        sub = 'Pesanan Anda kini sedang disiapkan oleh toko VELOURA.';
        break;
      case 'pending_verification':
        bg = AppColors.warning.withValues(alpha: 0.15);
        fg = AppColors.warning;
        icon = Icons.pending_actions_rounded;
        title = 'Menunggu Verifikasi Kasir';
        sub = 'Kasir toko sedang memeriksa pengajuan pembayaran Anda.';
        break;
      case 'rejected':
        bg = AppColors.error.withValues(alpha: 0.15);
        fg = AppColors.error;
        icon = Icons.cancel_outlined;
        title = 'Verifikasi Ditolak';
        sub = 'Pembayaran belum valid. Silakan hubungi kasir toko.';
        break;
      case 'expired':
        bg = AppColors.grey300;
        fg = AppColors.grey700;
        icon = Icons.timer_off_outlined;
        title = 'Tagihan Kedaluwarsa';
        sub = 'Batas waktu pembayaran telah habis. Pesanan dibatalkan.';
        break;
      case 'unpaid':
      default:
        bg = AppColors.primary.withValues(alpha: 0.12);
        fg = AppColors.primary;
        icon = Icons.receipt_long_rounded;
        title = 'Menunggu Pembayaran';
        sub = 'Selesaikan pembayaran sebelum batas waktu berakhir.';
        break;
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
                  style: const TextStyle(fontSize: 11, color: AppColors.darkText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDemoDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1), // Light amber/yellow
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFB300), width: 1.2),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: Color(0xFFF57C00), size: 24),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SIMULASI — BUKAN PEMBAYARAN NYATA',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE65100),
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Ini adalah sistem simulasi untuk demonstrasi Click & Collect VELOURA. Jangan mentransfer uang sungguhan ke rekening demo.',
                  style: TextStyle(fontSize: 11, color: AppColors.darkText, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentDetailsCard(OrderModel order, PaymentModel? payment) {
    final paymentCode = payment?.paymentCode ?? 'NMID-VELOURA-QRIS-DEMO';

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
              InkWell(
                onTap: () =>
                    _copyToClipboard(order.invoiceNumber, 'Nomor Invoice'),
                child: Row(
                  children: [
                    Text(
                      order.invoiceNumber,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.copy_rounded,
                        size: 14, color: AppColors.primary),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: AppColors.grey200),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Metode Pembayaran',
                style: TextStyle(fontSize: 12, color: AppColors.grey500),
              ),
              Text(
                order.paymentMethod,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Placeholder QRIS Simulasi
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_2_rounded,
                        color: AppColors.primary, size: 22),
                    SizedBox(width: 6),
                    Text(
                      'QRIS VELOURA',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  width: 136,
                  height: 136,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.grey300),
                  ),
                  child: const Icon(
                    Icons.qr_code_2_rounded,
                    size: 104,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.warning.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'SIMULASI PEMBAYARAN — BUKAN UNTUK TRANSAKSI NYATA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE65100),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Kode QRIS Pembayaran',
            style: TextStyle(fontSize: 12, color: AppColors.grey500),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.lightPink),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    paymentCode,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_rounded, color: AppColors.primary),
                  tooltip: 'Salin Kode',
                  onPressed: () =>
                      _copyToClipboard(paymentCode, 'Kode Pembayaran'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total yang Harus Dibayar',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkText,
                ),
              ),
              Text(
                order.formattedTotalAmount,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentStepsCard(OrderModel order) {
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
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Cara Memproses Pembayaran Demo',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          SizedBox(height: 10),
          _StepItem(
            num: '1',
            text: 'Lakukan pembayaran QRIS (simulasi), lalu unggah bukti pembayaran dan tekan Ajukan Verifikasi Pembayaran.',
          ),
          _StepItem(
            num: '2',
            text:
                'Klik tombol "Ajukan Verifikasi Demo" untuk mensimulasikan upload bukti bayar.',
          ),
          _StepItem(
            num: '3',
            text:
                'Beralih ke role Admin Toko untuk menyetujui verifikasi pembayaran.',
          ),
          _StepItem(
            num: '4',
            text:
                'Setelah diverifikasi, toko VELOURA akan menyiapkan barang Anda dan menerbitkan kode pickup.',
          ),
        ],
      ),
    );
  }
}

class _StepItem extends StatelessWidget {
  final String num;
  final String text;

  const _StepItem({required this.num, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: AppColors.primary,
            child: Text(
              num,
              style: const TextStyle(
                fontSize: 10,
                color: AppColors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 11, color: AppColors.grey700, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

