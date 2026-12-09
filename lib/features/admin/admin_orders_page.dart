import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/product_image_widget.dart';
import '../../../data/models/order_model.dart';
import '../../../data/repositories/api_order_repository.dart';
import 'providers/admin_order_provider.dart';

class AdminOrdersPage extends ConsumerStatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  ConsumerState<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends ConsumerState<AdminOrdersPage> {
  final TextEditingController _pickupCodeController = TextEditingController();
  bool _isValidatingCode = false;
  final Set<String> _markingReadyIds = {};

  @override
  void dispose() {
    _pickupCodeController.dispose();
    super.dispose();
  }

  Future<void> _handleValidatePickupCode() async {
    final code = _pickupCodeController.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Masukkan kode pickup terlebih dahulu!'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isValidatingCode = true);
    try {
      final controller = ref.read(adminOrderControllerProvider);
      final validation = await controller.validatePickupCodeDetailed(code);

      if (!mounted) return;

      if (validation == null) {
        final msg = controller.lastErrorMessage ??
            'Kode pickup "$code" tidak ditemukan atau pesanan belum berstatus "Siap Diambil".';
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.error_outline, color: AppColors.error),
                SizedBox(width: 8),
                Text('Validasi Gagal'),
              ],
            ),
            content: Text(msg),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Tutup'),
              ),
            ],
          ),
        );
      } else {
        // Tampilkan dialog verifikasi & konfirmasi penyerahan (validasi saja belum menyelesaikan pesanan)
        _showHandoverConfirmationDialog(validation);
      }
    } finally {
      if (mounted) setState(() => _isValidatingCode = false);
    }
  }

  void _showHandoverConfirmationDialog(PickupValidationResult validation) {
    final order = validation.order;
    bool isCompleting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.grey300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.verified_rounded,
                          color: AppColors.success, size: 26),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Kode Pengambilan Valid',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkText,
                          ),
                        ),
                      ),
                      if (order.isSandbox)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFFFB300)),
                          ),
                          child: const Text(
                            'SANDBOX',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFE65100),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.lightPink),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invoice: ${order.invoiceNumber}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Nama Pelanggan: ${order.customerName}',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.darkText),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Status Pembayaran: ${order.paymentStatus.toUpperCase()} (${order.paymentMethod})',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.success),
                        ),
                        const Divider(height: 14, color: AppColors.grey300),
                        Text(
                          'Total Belanja: ${order.formattedTotalAmount}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Daftar Barang yang Diserahkan:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...order.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          const Icon(Icons.check,
                              size: 16, color: AppColors.success),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${item.quantity}x ${item.productName} (${item.selectedColor}, ${item.selectedSize})',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.success,
                      foregroundColor: AppColors.white,
                      minimumSize: const Size(double.infinity, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: isCompleting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(Icons.handshake_outlined),
                    label: Text(
                      isCompleting
                          ? 'Memproses Penyerahan...'
                          : 'Konfirmasi Penyerahan Barang (Selesai)',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: isCompleting
                        ? null
                        : () async {
                            setModalState(() => isCompleting = true);
                            final controller =
                                ref.read(adminOrderControllerProvider);
                            final ok = await controller.completePickupHandover(
                              idOrder: order.idOrder,
                              pickupCode: validation.normalizedCode,
                              confirmationToken: validation.confirmationToken,
                            );

                            if (!ctx.mounted) return;
                            Navigator.of(ctx).pop();

                            if (!mounted) return;
                            if (ok) {
                              _pickupCodeController.clear();
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Barang untuk ${order.customerName} berhasil diserahkan! Pesanan ${order.invoiceNumber} selesai.',
                                  ),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    controller.lastErrorMessage ??
                                        'Gagal menyelesaikan penyerahan barang.',
                                  ),
                                  backgroundColor: AppColors.error,
                                ),
                              );
                            }
                          },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _markOrderReady(OrderModel order) async {
    if (_markingReadyIds.contains(order.idOrder)) return;

    setState(() => _markingReadyIds.add(order.idOrder));
    try {
      final controller = ref.read(adminOrderControllerProvider);
      final ok = await controller.markOrderReadyForPickup(order.idOrder);

      if (!mounted) return;
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pesanan ${order.invoiceNumber} ditandai Siap Diambil! Kode pengambilan unik telah diterbitkan ke pelanggan.',
            ),
            backgroundColor: const Color(0xFF8E24AA),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              controller.lastErrorMessage ??
                  'Gagal menandai pesanan Siap Diambil.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _markingReadyIds.remove(order.idOrder));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(adminOrdersListProvider);
    final currentFilter = ref.watch(adminOrderFilterProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Kelola Pesanan Toko'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Section Validasi Pickup Code Kasir
          Container(
            padding: const EdgeInsets.all(16),
            color: AppColors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.qr_code_scanner_rounded,
                        color: AppColors.primary, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Validasi Kode Pengambilan (Click & Collect)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pickupCodeController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          hintText: 'Contoh: VLR-7K4P9Q',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          prefixIcon: const Icon(Icons.vpn_key_outlined, size: 20),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onSubmitted: (_) => _handleValidatePickupCode(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isValidatingCode
                          ? null
                          : _handleValidatePickupCode,
                      child: _isValidatingCode
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white,
                              ),
                            )
                          : const Text('Validasi'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.grey200),

          // Horizontal Filter Chips
          Container(
            height: 50,
            color: AppColors.white,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _buildFilterChip('Semua', 'all', currentFilter),
                _buildFilterChip(
                    'Menunggu Pembayaran', 'menunggu_pembayaran', currentFilter),
                _buildFilterChip('Perlu Disiapkan', 'diproses', currentFilter),
                _buildFilterChip('Siap Diambil', 'siap_diambil', currentFilter),
                _buildFilterChip('Selesai', 'selesai', currentFilter),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.grey200),

          // Orders List
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(adminOrdersListProvider);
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
                      children: const [
                        SizedBox(height: 60),
                        EmptyState(
                          icon: Icons.receipt_long_outlined,
                          title: 'Tidak ada pesanan',
                          subtitle:
                              'Tidak ada transaksi yang cocok dengan filter yang dipilih.',
                        ),
                      ],
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: orders.length,
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return _buildAdminOrderCard(context, order);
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

  Widget _buildFilterChip(String label, String value, String current) {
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
          ref.read(adminOrderFilterProvider.notifier).state = value;
        },
      ),
    );
  }

  Widget _buildAdminOrderCard(BuildContext context, OrderModel order) {
    final isNeedPrep = order.canMarkReady ||
        (order.orderStatus == OrderStatus.diproses &&
            order.paymentStatus == 'paid');
    final isReady = order.orderStatus == OrderStatus.siapDiambil;
    final isMarking = _markingReadyIds.contains(order.idOrder);
    final hasReconciliationIssue = order.gatewayPayment?.isReconciling == true;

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

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Invoice & Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              order.invoiceNumber,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.darkText,
                              ),
                            ),
                          ),
                          if (order.isSandbox) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3E0),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: const Color(0xFFFFB300),
                                  width: 0.8,
                                ),
                              ),
                              child: const Text(
                                'SANDBOX',
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFE65100),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pelanggan: ${order.customerName} (${order.customerPhone})',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.grey700),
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
            const Divider(height: 16, color: AppColors.grey200),

            // Items Preview
            ...order.items.take(2).map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: SizedBox(
                            width: 32,
                            height: 32,
                            child: ProductImageWidget(
                              imageUrl: item.imageUrl ?? '',
                              category: item.categoryName ?? 'Fashion',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${item.quantity}x ${item.productName} (${item.selectedColor}, ${item.selectedSize})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        Text(
                          item.formattedSubtotal,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            if (order.items.length > 2)
              Text(
                '+ ${order.items.length - 2} produk lainnya',
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            const SizedBox(height: 8),

            // Total & Payment Method
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${order.paymentMethod} • Status: ${order.paymentStatus.toUpperCase()}',
                  style: const TextStyle(fontSize: 11, color: AppColors.grey500),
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
            const Divider(height: 18, color: AppColors.grey200),

            // Action Buttons (Tanpa tombol approve/reject pembayaran palsu)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (hasReconciliationIssue)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFFB300)),
                    ),
                    child: const Text(
                      'Perlu Rekonsiliasi Gateway',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFE65100),
                      ),
                    ),
                  ),
                if (isNeedPrep && !hasReconciliationIssue)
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
                    icon: isMarking
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.white,
                            ),
                          )
                        : const Icon(Icons.check_circle_outline, size: 16),
                    label: Text(
                      isMarking ? 'Memproses...' : 'Tandai Siap Diambil',
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: isMarking ? null : () => _markOrderReady(order),
                  ),
                if (isReady)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8E24AA).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Siap Diambil • Validasi Kode Pelanggan di Atas',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF8E24AA),
                      ),
                    ),
                  ),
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
      ),
    );
  }
}
