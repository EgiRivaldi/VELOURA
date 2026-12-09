import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twinslady_kedaton/core/network/api_client.dart';
import 'package:twinslady_kedaton/core/theme/app_colors.dart';
import '../../../data/models/gateway_payment_model.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/api_payment_repository.dart';
import '../auth/auth_provider.dart';
import 'providers/order_provider.dart';
import 'providers/payment_provider.dart';
import 'providers/product_provider.dart';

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
  static const Duration _pollInterval = Duration(seconds: 12);
  static const int _maxConsecutivePollErrors = 5;

  bool _isActionLoading = false;
  bool _isInitiating = false;
  bool _isRefreshingStatus = false;
  bool _isLoadingQr = false;
  bool _initialLoadTriggered = false;
  bool _isPollingInFlight = false;

  int _consecutivePollErrors = 0;
  Timer? _pollTimer;

  GatewayPaymentModel? _payment;
  String? _loadedQrPaymentId;
  Uint8List? _qrBytes;
  String? _qrErrorMessage;
  String? _paymentErrorMessage;
  String? _statusInfoMessage;

  @override
  void dispose() {
    _stopPolling();
    super.dispose();
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _startPollingIfEligible(OrderModel order) {
    final payment = _payment ?? order.gatewayPayment;
    final repo = ref.read(paymentRepositoryProvider);
    if (repo is! ApiPaymentRepository) {
      _stopPolling();
      return;
    }

    final shouldPoll = order.orderStatus == OrderStatus.menungguPembayaran &&
        order.paymentStatus != 'paid' &&
        payment != null &&
        !payment.isTerminal &&
        _consecutivePollErrors < _maxConsecutivePollErrors;

    if (!shouldPoll) {
      _stopPolling();
      return;
    }

    if (_pollTimer != null && _pollTimer!.isActive) return;

    _pollTimer = Timer.periodic(_pollInterval, (_) {
      _pollPaymentStatusSilently();
    });
  }

  Future<void> _pollPaymentStatusSilently() async {
    if (!mounted || _isPollingInFlight) return;
    final user = ref.read(currentUserProvider);
    if (user == null) {
      _stopPolling();
      return;
    }

    final repo = ref.read(paymentRepositoryProvider);
    if (repo is! ApiPaymentRepository) {
      _stopPolling();
      return;
    }

    _isPollingInFlight = true;
    try {
      final bundle = await repo.refreshPaymentStatus(widget.idOrder);
      if (!mounted) return;

      _consecutivePollErrors = 0;
      _applyBundle(bundle, fromPoll: true);
    } catch (_) {
      if (!mounted) return;
      _consecutivePollErrors++;
      if (_consecutivePollErrors >= _maxConsecutivePollErrors) {
        _stopPolling();
        setState(() {
          _statusInfoMessage =
              'Pembaruan otomatis dijeda karena gangguan jaringan. Tekan "Cek Status Pembayaran" untuk memeriksa manual.';
        });
      }
    } finally {
      _isPollingInFlight = false;
    }
  }

  void _triggerInitialSyncIfNeeded(OrderModel order) {
    if (_initialLoadTriggered) return;
    _initialLoadTriggered = true;

    final repo = ref.read(paymentRepositoryProvider);
    if (repo is! ApiPaymentRepository) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _bootstrapPayment(order);
    });
  }

  Future<void> _bootstrapPayment(OrderModel order) async {
    final repo = ref.read(paymentRepositoryProvider);
    if (repo is! ApiPaymentRepository) return;

    final existing = order.gatewayPayment;
    if (existing != null) {
      setState(() {
        _payment = existing;
      });
      if (existing.hasQrImage && existing.isPending) {
        await _loadQrImage(existing);
      }
      _startPollingIfEligible(order);
      return;
    }

    // Cek apakah sudah ada attempt di server
    try {
      final bundle = await repo.fetchPaymentStatus(widget.idOrder);
      if (!mounted) return;
      if (bundle.payment != null) {
        _applyBundle(bundle);
        return;
      }
    } catch (_) {
      // Lanjutkan ke pengecekan inisiasi di bawah jika gateway siap
    }

    // Jika Midtrans Sandbox aktif dan pesanan masih menunggu pembayaran,
    // buat QRIS dinamis secara otomatis (idempoten di sisi backend).
    final isUnpaid = order.orderStatus == OrderStatus.menungguPembayaran &&
        order.paymentStatus != 'paid';
    if (isUnpaid && order.paymentGatewayReady) {
      await _initiateQrisPayment(order);
    }
  }

  Future<void> _initiateQrisPayment(OrderModel order) async {
    if (_isInitiating) return;
    final repo = ref.read(paymentRepositoryProvider);
    if (repo is! ApiPaymentRepository) return;

    setState(() {
      _isInitiating = true;
      _paymentErrorMessage = null;
      _statusInfoMessage = null;
    });

    try {
      final bundle = await repo.initiateQrisPayment(widget.idOrder);
      if (!mounted) return;
      _consecutivePollErrors = 0;
      _applyBundle(bundle);
      ref.invalidate(orderDetailProvider(widget.idOrder));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _paymentErrorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _paymentErrorMessage =
            'Gagal membuat QRIS pembayaran. Periksa koneksi Anda dan coba lagi.';
      });
    } finally {
      if (mounted) {
        setState(() => _isInitiating = false);
      }
    }
  }

  Future<void> _refreshPaymentStatus(OrderModel order) async {
    if (_isRefreshingStatus) return;
    final repo = ref.read(paymentRepositoryProvider);
    if (repo is! ApiPaymentRepository) return;

    setState(() {
      _isRefreshingStatus = true;
      _paymentErrorMessage = null;
      _statusInfoMessage = null;
    });

    try {
      final bundle = await repo.refreshPaymentStatus(widget.idOrder);
      if (!mounted) return;
      _consecutivePollErrors = 0;
      _applyBundle(bundle);
      ref.invalidate(orderDetailProvider(widget.idOrder));

      final p = bundle.payment;
      if (p != null && p.isSettled) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pembayaran QRIS terverifikasi lunas!'),
            backgroundColor: AppColors.success,
          ),
        );
      } else if (p != null && p.isPending) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Status terbaru: Menunggu pembayaran QRIS.'),
            backgroundColor: AppColors.info,
          ),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _paymentErrorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _paymentErrorMessage =
            'Tidak dapat memeriksa status pembayaran saat ini. Coba lagi nanti.';
      });
    } finally {
      if (mounted) {
        setState(() => _isRefreshingStatus = false);
      }
    }
  }

  void _applyBundle(OrderPaymentBundle bundle, {bool fromPoll = false}) {
    final payment = bundle.payment;
    final updatedOrder = bundle.order;

    setState(() {
      if (payment != null) {
        _payment = payment;
      }
      _paymentErrorMessage = null;
    });

    if (payment != null &&
        payment.hasQrImage &&
        payment.isPending &&
        _loadedQrPaymentId != payment.idPayment) {
      _loadQrImage(payment);
    }

    if (payment != null && payment.isTerminal) {
      _stopPolling();
      ref.invalidate(orderDetailProvider(widget.idOrder));
      ref.invalidate(customerOrdersProvider);
      ref.invalidate(filteredProductsProvider);
      if (fromPoll && payment.isSettled && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pembayaran QRIS berhasil diverifikasi! Pesanan Anda kini diproses.',
            ),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } else if (updatedOrder != null) {
      _startPollingIfEligible(updatedOrder);
    }
  }

  Future<void> _loadQrImage(GatewayPaymentModel payment) async {
    if (_isLoadingQr) return;
    final repo = ref.read(paymentRepositoryProvider);
    if (repo is! ApiPaymentRepository) return;

    setState(() {
      _isLoadingQr = true;
      _qrErrorMessage = null;
    });

    try {
      final bytes = await repo.fetchQrImageBytes(widget.idOrder);
      if (!mounted) return;
      setState(() {
        _qrBytes = bytes;
        _loadedQrPaymentId = payment.idPayment;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _qrErrorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _qrErrorMessage = 'Gagal memuat gambar QRIS dari server.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoadingQr = false);
      }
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

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '-';
    // Konversi eksplisit ke WIB (Asia/Jakarta, UTC+7) agar bebas double conversion
    final wib = dt.toUtc().add(const Duration(hours: 7));
    final dd = wib.day.toString().padLeft(2, '0');
    final mm = wib.month.toString().padLeft(2, '0');
    final yyyy = wib.year.toString();
    final hh = wib.hour.toString().padLeft(2, '0');
    final min = wib.minute.toString().padLeft(2, '0');
    return '$dd/$mm/$yyyy $hh:$min WIB';
  }

  Future<void> _cancelOrder(OrderModel order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Batalkan Pesanan?'),
        content: Text(
          'Apakah Anda yakin ingin membatalkan pesanan ${order.invoiceNumber}? Jika transaksi QRIS sudah dibuat di Midtrans, sistem akan membatalkannya terlebih dahulu sebelum melepaskan reservasi stok.',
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
        _stopPolling();
        ref.invalidate(orderDetailProvider(widget.idOrder));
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
    // Hentikan polling otomatis jika pengguna logout
    ref.listen(currentUserProvider, (prev, next) {
      if (next == null) {
        _stopPolling();
      }
    });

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

          _triggerInitialSyncIfNeeded(order);

          final payment = _payment ?? order.gatewayPayment;
          final isUnpaid = order.orderStatus == OrderStatus.menungguPembayaran &&
              order.paymentStatus != 'paid';
          final isSandboxMode =
              payment?.isSandbox == true || order.isSandbox || order.paymentGatewayReady;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Status Banner Pesanan / Pembayaran
                _buildStatusBanner(order, payment),
                const SizedBox(height: 14),

                // 2. Banner Lingkungan Sandbox (Jujur, non-produksi)
                if (isSandboxMode) ...[
                  _buildSandboxBanner(),
                  const SizedBox(height: 14),
                ],

                // 3. Error / Info Banner
                if (_paymentErrorMessage != null) ...[
                  _buildAlertBanner(
                    icon: Icons.error_outline_rounded,
                    color: AppColors.error,
                    title: 'Kendala Layanan Pembayaran',
                    message: _paymentErrorMessage!,
                  ),
                  const SizedBox(height: 14),
                ],
                if (_statusInfoMessage != null) ...[
                  _buildAlertBanner(
                    icon: Icons.info_outline_rounded,
                    color: const Color(0xFFE65100),
                    title: 'Informasi Pembaruan Status',
                    message: _statusInfoMessage!,
                  ),
                  const SizedBox(height: 14),
                ],

                // 4. Kartu QRIS Midtrans Nyata atau Pemberitahuan Status Gateway
                if (isUnpaid) ...[
                  _buildQrisSection(order, payment),
                  const SizedBox(height: 16),
                ],

                // 5. Ringkasan Tagihan & Reservasi Stok Nyata
                _buildInvoiceSummaryCard(order, payment),
                const SizedBox(height: 18),

                // 6. Tombol Aksi Pembayaran
                if (isUnpaid && payment == null && order.paymentGatewayReady) ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isInitiating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(Icons.qr_code_2_rounded),
                    label: Text(
                      _isInitiating
                          ? 'Membuat QRIS...'
                          : 'Buat QRIS Pembayaran',
                    ),
                    onPressed: _isInitiating
                        ? null
                        : () => _initiateQrisPayment(order),
                  ),
                  const SizedBox(height: 10),
                ],

                if (payment != null && !payment.isSettled) ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _isRefreshingStatus
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      _isRefreshingStatus
                          ? 'Memeriksa Status...'
                          : 'Cek Status Pembayaran',
                    ),
                    onPressed: _isRefreshingStatus
                        ? null
                        : () => _refreshPaymentStatus(order),
                  ),
                  const SizedBox(height: 10),
                ],

                // 7. Aksi Pembatalan (Khusus pesanan belum dibayar)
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

                // 8. Tombol Detail Pesanan Lengkap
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
                const SizedBox(height: 10),

                // 9. Kembali ke Pesanan Saya
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.grey700,
                    minimumSize: const Size(double.infinity, 44),
                  ),
                  onPressed: () => context.go('/orders'),
                  child: const Text('Kembali ke Pesanan Saya'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSandboxBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFB300), width: 1.1),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.science_outlined, color: Color(0xFFE65100), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'MODE SANDBOX: Transaksi QRIS ini menggunakan Midtrans Sandbox Simulator untuk pengujian, bukan pembayaran uang sungguhan.',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFFBF360C),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertBanner({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.darkText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQrisSection(OrderModel order, GatewayPaymentModel? payment) {
    // Jika Midtrans belum diaktifkan di .env (MIDTRANS_ENABLED=false) dan belum ada payment
    if (!order.paymentGatewayReady && payment == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8E1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFB300), width: 1.2),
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
                    'Layanan QRIS Midtrans Sandbox Belum Diaktifkan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE65100),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    order.paymentNotice ??
                        'Pesanan Anda tersimpan dengan reservasi stok aktif. Aktifkan MIDTRANS_ENABLED=true pada backend untuk membuat QRIS Midtrans Sandbox.',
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
      );
    }

    // Sedang membuat charge QRIS ke Midtrans
    if (_isInitiating && payment == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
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
        child: const Column(
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'Menghubungi Midtrans Sandbox untuk membuat QRIS dinamis...',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.grey700),
            ),
          ],
        ),
      );
    }

    // Belum ada attempt namun gateway siap
    if (payment == null) {
      return Container(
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
        child: const Column(
          children: [
            Icon(Icons.qr_code_2_rounded, color: AppColors.primary, size: 48),
            SizedBox(height: 10),
            Text(
              'QRIS Siap Dibuat',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppColors.darkText,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Tekan tombol "Buat QRIS Pembayaran" di bawah untuk mendapatkan kode QRIS dinamis sesuai total pesanan Anda.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.grey700),
            ),
          ],
        ),
      );
    }

    // Status unknown / sedang direkonsiliasi
    if (payment.isReconciling) {
      return _buildAlertBanner(
        icon: Icons.sync_problem_rounded,
        color: const Color(0xFFE65100),
        title: 'Status Pembayaran Memerlukan Rekonsiliasi',
        message:
            'Transaksi QRIS sedang diverifikasi ulang ke Midtrans. Tekan "Cek Status Pembayaran" beberapa saat lagi. Reservasi stok Anda tetap dijaga sampai status pasti.',
      );
    }

    // Status pending dengan QRIS nyata dari Midtrans
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.25),
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.qr_code_scanner_rounded,
                  color: AppColors.primary, size: 22),
              const SizedBox(width: 8),
              const Text(
                'Scan QRIS untuk Membayar',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.darkText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Acquirer: ${payment.acquirer.toUpperCase()} • Midtrans ${payment.isSandbox ? 'Sandbox' : 'Production'}',
            style: const TextStyle(fontSize: 11, color: AppColors.grey500),
          ),
          const SizedBox(height: 16),

          // Area QR PNG dari Authenticated Backend Proxy
          Container(
            width: 236,
            height: 236,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.grey200, width: 1.5),
            ),
            child: _buildQrPreview(payment),
          ),
          const SizedBox(height: 14),

          // Gateway Order ID (untuk Midtrans Sandbox Simulator)
          InkWell(
            onTap: () => _copyToClipboard(
              payment.externalOrderId,
              'Midtrans Order ID',
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'ID Gateway: ${payment.externalOrderId}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.copy_rounded,
                      size: 14, color: AppColors.primary),
                ],
              ),
            ),
          ),
          if (payment.isSandbox &&
              payment.sandboxQrSimulatorUrl != null &&
              payment.sandboxQrSimulatorUrl!.isNotEmpty) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE65100),
                side: const BorderSide(color: Color(0xFFFFB300)),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.link_rounded, size: 16),
              label: const Text(
                'Salin URL QRIS untuk Midtrans Simulator',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
              onPressed: () => _copyToClipboard(
                payment.sandboxQrSimulatorUrl!,
                'URL QRIS Midtrans Simulator',
              ),
            ),
          ],
          const SizedBox(height: 12),

          const Text(
            'Status akan diperbarui otomatis setiap 12 detik atau tekan "Cek Status Pembayaran" setelah menyelesaikan pembayaran di simulator.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.grey700,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQrPreview(GatewayPaymentModel payment) {
    if (_isLoadingQr) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_qrBytes != null && _qrBytes!.isNotEmpty) {
      return Image.memory(
        _qrBytes!,
        fit: BoxFit.contain,
        gaplessPlayback: true,
      );
    }
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.broken_image_outlined,
              color: AppColors.grey500, size: 36),
          const SizedBox(height: 8),
          Text(
            _qrErrorMessage ?? 'Gambar QRIS belum dimuat.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: AppColors.grey700),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => _loadQrImage(payment),
            child: const Text('Muat Ulang QR'),
          ),
        ],
      ),
    );
  }

  Widget _buildInvoiceSummaryCard(
    OrderModel order,
    GatewayPaymentModel? payment,
  ) {
    return Container(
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
                style: TextStyle(fontSize: 12, color: AppColors.grey500),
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
          _infoRow('Metode Pembayaran', 'QRIS (Midtrans Core API)'),
          const SizedBox(height: 8),
          _infoRow('Status Pesanan', order.orderStatus.label),
          const SizedBox(height: 8),
          _infoRow(
            'Status Pembayaran',
            _paymentStatusLabel(payment?.attemptStatus ?? order.paymentStatus),
          ),
          const SizedBox(height: 8),
          _infoRow(
            'Status Reservasi Stok',
            _reservationStatusLabel(order.reservationStatus),
          ),
          if (payment?.expiredAt != null) ...[
            const SizedBox(height: 8),
            _infoRow(
              'Batas Waktu QRIS',
              _formatDateTime(payment!.expiredAt),
            ),
          ] else if (order.reservationExpiresAt != null) ...[
            const SizedBox(height: 8),
            _infoRow(
              'Batas Waktu Reservasi',
              _formatDateTime(order.reservationExpiresAt),
            ),
          ],
          if (payment?.lastStatusCheckedAt != null) ...[
            const SizedBox(height: 8),
            _infoRow(
              'Terakhir Dicek',
              _formatDateTime(payment!.lastStatusCheckedAt),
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
    );
  }

  String _paymentStatusLabel(String status) {
    switch (status) {
      case 'paid':
      case 'settled':
        return 'Lunas (Terverifikasi)';
      case 'pending':
        return 'Menunggu Pembayaran QRIS';
      case 'creating':
        return 'Sedang Membuat QRIS';
      case 'unknown':
      case 'reconciliation_required':
      case 'refund_review':
        return 'Menunggu Rekonsiliasi Gateway';
      case 'cancelled':
        return 'Dibatalkan';
      case 'expired':
        return 'Kedaluwarsa';
      case 'denied':
        return 'Ditolak Gateway';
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

  Widget _buildStatusBanner(OrderModel order, GatewayPaymentModel? payment) {
    Color bg;
    Color fg;
    IconData icon;
    String title;
    String sub;

    if (order.orderStatus == OrderStatus.dibatalkan ||
        payment?.attemptStatus == 'cancelled') {
      bg = AppColors.error.withValues(alpha: 0.12);
      fg = AppColors.error;
      icon = Icons.cancel_outlined;
      title = 'Pesanan Dibatalkan';
      sub = 'Reservasi stok telah dilepaskan kembali ke inventori.';
    } else if (order.orderStatus == OrderStatus.kedaluwarsa ||
        payment?.attemptStatus == 'expired') {
      bg = AppColors.grey300;
      fg = AppColors.grey700;
      icon = Icons.timer_off_outlined;
      title = 'Pesanan Kedaluwarsa';
      sub = 'Batas waktu pembayaran berakhir dan stok telah dilepaskan.';
    } else if (order.paymentStatus == 'paid' || payment?.isSettled == true) {
      bg = AppColors.success.withValues(alpha: 0.15);
      fg = AppColors.success;
      icon = Icons.check_circle_rounded;
      title = 'Pembayaran QRIS Lunas';
      sub = 'Pesanan Anda sedang diproses oleh toko VELOURA untuk Click & Collect.';
    } else if (payment?.isReconciling == true) {
      bg = const Color(0xFFFFF3E0);
      fg = const Color(0xFFE65100);
      icon = Icons.sync_rounded;
      title = 'Verifikasi Sedang Berlangsung';
      sub = 'Sistem sedang memastikan status pembayaran Anda dengan Midtrans.';
    } else if (payment?.isPending == true) {
      bg = AppColors.primary.withValues(alpha: 0.12);
      fg = AppColors.primary;
      icon = Icons.qr_code_2_rounded;
      title = 'Menunggu Pembayaran QRIS';
      sub = 'Scan kode QRIS di bawah sebelum batas waktu berakhir.';
    } else {
      bg = AppColors.primary.withValues(alpha: 0.12);
      fg = AppColors.primary;
      icon = Icons.receipt_long_rounded;
      title = 'Pesanan Tersimpan';
      sub = order.paymentGatewayReady
          ? 'Buat QRIS pembayaran untuk menyelesaikan pesanan Anda.'
          : 'Stok Anda sedang direservasi. Layanan pembayaran QRIS belum diaktifkan.';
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
