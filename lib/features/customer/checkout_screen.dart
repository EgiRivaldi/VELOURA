import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/product_image_widget.dart';
import '../../../data/models/payment_method_model.dart';
import '../auth/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/order_provider.dart';
import 'providers/payment_provider.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    final user = ref.read(currentUserProvider);
    _nameController.text = user?.name ?? 'Sobat VELOURA';
    _phoneController.text = user?.phone ?? '08123456789';
  }

  @override
  void dispose() {
    _notesController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleCheckout(PaymentMethodModel selectedMethod) async {
    if (_isSubmitting) return;

    final cartState = ref.read(cartProvider);
    if (cartState.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Keranjang belanja kosong!'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final order = await ref.read(checkoutProvider.notifier).submitOrder(
            customerName: _nameController.text.trim(),
            customerPhone: _phoneController.text.trim(),
            cartItems: cartState.items,
            paymentMethod: selectedMethod.methodName,
            idPaymentMethod: selectedMethod.idPaymentMethod,
            adminFee: selectedMethod.adminFee,
            notes: _notesController.text.trim(),
          );

      if (!mounted) return;

      if (order != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Pesanan ${order.invoiceNumber} berhasil dibuat! Silakan selesaikan pembayaran.',
            ),
            backgroundColor: AppColors.success,
          ),
        );
        // Arahkan ke instruksi pembayaran
        context.pushReplacement('/payment/${order.idOrder}');
      } else {
        final checkoutState = ref.read(checkoutProvider);
        String errMsg = 'Gagal membuat pesanan. Silakan periksa kembali.';
        if (checkoutState.hasError) {
          errMsg = checkoutState.error.toString().replaceAll('Exception: ', '');
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errMsg),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartState = ref.watch(cartProvider);
    final paymentMethodsAsync = ref.watch(paymentMethodsProvider);
    final selectedMethod = ref.watch(selectedPaymentMethodProvider);

    final subtotal = cartState.subtotal;
    final adminFee = selectedMethod?.adminFee ?? 0;
    final grandTotal = subtotal + adminFee;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Checkout Click & Collect'),
        centerTitle: true,
      ),
      body: cartState.items.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.remove_shopping_cart_outlined,
                    size: 64,
                    color: AppColors.grey500,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Keranjang Belanja Kosong',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.pop(),
                    child: const Text('Kembali ke Belanja'),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Informasi Lokasi Pengambilan Toko VELOURA
                  _buildStoreLocationCard(),
                  const SizedBox(height: 16),

                  // 2. Data Pelanggan
                  _buildCustomerDataCard(),
                  const SizedBox(height: 16),

                  // 3. Ringkasan Produk Pesanan
                  _buildProductsSummaryCard(cartState),
                  const SizedBox(height: 16),

                  // 4. Pilihan Metode Pembayaran
                  _buildPaymentMethodsCard(
                    paymentMethodsAsync,
                    selectedMethod,
                  ),
                  const SizedBox(height: 16),

                  // 5. Catatan Pesanan
                  _buildNotesCard(),
                  const SizedBox(height: 16),

                  // 6. Rincian Biaya
                  _buildCostSummaryCard(subtotal, adminFee, grandTotal),
                ],
              ),
            ),
      bottomSheet: cartState.items.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.white,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.cardShadow,
                    blurRadius: 10,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Total Pembayaran',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.grey700,
                              ),
                            ),
                            Text(
                              'Termasuk Biaya Admin',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppColors.grey500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _formatRupiah(grandTotal),
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      text: _isSubmitting
                          ? 'Memproses Pesanan...'
                          : 'Buat Pesanan (Click & Collect)',
                      icon: Icons.check_circle_outline,
                      isLoading: _isSubmitting,
                      onPressed: selectedMethod == null || _isSubmitting
                          ? null
                          : () => _handleCheckout(selectedMethod),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildStoreLocationCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lightPink, width: 1.2),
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
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.lightPink.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lokasi Pengambilan Barang',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkText,
                      ),
                    ),
                    Text(
                      'Click & Collect — Bebas Ongkir',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 20, color: AppColors.grey200),
          const Text(
            'Toko VELOURA',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung\n(Dekat Mall Boemi Kedaton)',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.grey700,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          const Row(
            children: [
              Icon(Icons.access_time_rounded, size: 14, color: AppColors.grey500),
              SizedBox(width: 4),
              Flexible(
                child: Text(
                  'Jam Operasional: 09.00 - 21.00 WIB',
                  style: TextStyle(fontSize: 11, color: AppColors.grey700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerDataCard() {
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
            'Informasi Pemesan',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Nama Lengkap',
              prefixIcon: Icon(Icons.person_outline),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Nomor WhatsApp / Telepon',
              prefixIcon: Icon(Icons.phone_outlined),
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductsSummaryCard(CartState cartState) {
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
              const Flexible(
                child: Text(
                  'Ringkasan Produk',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${cartState.totalQuantity} Item',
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
            itemCount: cartState.items.length,
            separatorBuilder: (context, index) =>
                const Divider(height: 16, color: AppColors.grey200),
            itemBuilder: (context, index) {
              final item = cartState.items[index];
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: ProductImageWidget(
                        imageUrl: item.product.imageUrl,
                        category: item.product.categoryName ?? 'Fashion',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.product.productName,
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
                          'Varian: ${item.selectedColor} | Size: ${item.selectedSize}',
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
                                '${item.quantity} × ${item.product.formattedPrice}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.grey700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              item.formattedTotalPrice,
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

  Widget _buildPaymentMethodsCard(
    AsyncValue<List<PaymentMethodModel>> paymentMethodsAsync,
    PaymentMethodModel? selectedMethod,
  ) {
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
              Icon(Icons.payment_rounded, color: AppColors.primary, size: 20),
              SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Metode Pembayaran Online',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkText,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Pembayaran menggunakan QRIS (mendukung semua e-wallet & mobile banking).',
            style: TextStyle(fontSize: 11, color: AppColors.grey500),
          ),
          const Divider(height: 16, color: AppColors.grey200),
          paymentMethodsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Text(
              'Gagal memuat metode pembayaran: $err',
              style: const TextStyle(color: AppColors.error),
            ),
            data: (methods) {
              if (selectedMethod == null && methods.isNotEmpty) {
                // Set default metode pertama jika belum ada yang terpilih
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  ref.read(selectedPaymentMethodProvider.notifier).state =
                      methods.first;
                });
              }

              return Column(
                children: methods.map((method) {
                  final isSelected =
                      selectedMethod?.idPaymentMethod == method.idPaymentMethod;
                  return InkWell(
                    onTap: () {
                      ref.read(selectedPaymentMethodProvider.notifier).state =
                          method;
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.lightPink.withValues(alpha: 0.3)
                            : AppColors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.grey300,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.grey500,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  method.methodName,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.w600,
                                    color: AppColors.darkText,
                                  ),
                                ),
                                Text(
                                  'Biaya Admin: ${method.formattedAdminFee}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: method.adminFee > 0
                                        ? AppColors.grey700
                                        : AppColors.success,
                                    fontWeight: method.adminFee == 0
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNotesCard() {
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
            'Catatan untuk Kasir / Toko (Opsional)',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesController,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'Contoh: Mohon siapkan dalam tas belanja kertas.',
              contentPadding: EdgeInsets.all(12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCostSummaryCard(int subtotal, int adminFee, int grandTotal) {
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
            'Rincian Pembayaran',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
            ),
          ),
          const Divider(height: 16, color: AppColors.grey200),
          _buildCostRow('Subtotal Produk', _formatRupiah(subtotal)),
          const SizedBox(height: 8),
          _buildCostRow(
            'Biaya Penanganan / Admin',
            adminFee > 0 ? _formatRupiah(adminFee) : 'Gratis',
          ),
          const SizedBox(height: 8),
          _buildCostRow('Pengambilan di Toko', 'Gratis', isAccent: true),
          const Divider(height: 16, color: AppColors.grey200),
          _buildCostRow(
            'Grand Total',
            _formatRupiah(grandTotal),
            isBold: true,
            isPrimary: true,
          ),
        ],
      ),
    );
  }

  Widget _buildCostRow(
    String label,
    String value, {
    bool isBold = false,
    bool isPrimary = false,
    bool isAccent = false,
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
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: isBold ? 14 : 12,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: isPrimary
                ? AppColors.primary
                : (isAccent ? AppColors.success : AppColors.darkText),
          ),
        ),
      ],
    );
  }

  String _formatRupiah(int amount) {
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
}

