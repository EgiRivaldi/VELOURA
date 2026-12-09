import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_state.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../data/models/cart_item_model.dart';
import 'providers/cart_provider.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  IconData _getCategoryIcon(String? category) {
    switch (category?.toLowerCase()) {
      case 'tas':
        return Icons.shopping_bag_outlined;
      case 'sepatu':
        return Icons.directions_walk_outlined;
      case 'sandal':
        return Icons.flip_to_back_outlined;
      case 'dompet':
        return Icons.account_balance_wallet_outlined;
      default:
        return Icons.style_outlined;
    }
  }

  void _showDeleteConfirmation(
    BuildContext context,
    WidgetRef ref,
    CartItemModel item,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus Produk?'),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${item.product.productName}" (${item.selectedColor}, ${item.selectedSize}) dari keranjang?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: AppColors.white,
            ),
            onPressed: () {
              ref.read(cartProvider.notifier).removeItem(item.idCart);
              Navigator.of(ctx).pop();
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Keranjang Belanja (${cartState.totalQuantity})'),
        actions: [
          if (cartState.items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Kosongkan Keranjang',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    title: const Text('Kosongkan Keranjang?'),
                    content: const Text(
                      'Semua produk di keranjang belanja akan dihapus.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Batal'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.error,
                          foregroundColor: AppColors.white,
                        ),
                        onPressed: () {
                          ref.read(cartProvider.notifier).clearCart();
                          Navigator.of(ctx).pop();
                        },
                        child: const Text('Kosongkan'),
                      ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
      body: cartState.isLoading
          ? const LoadingState(message: 'Memuat keranjang...')
          : cartState.items.isEmpty
              ? (cartState.errorMessage != null
                  ? Center(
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
                              cartState.errorMessage!,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            ElevatedButton(
                              onPressed: () =>
                                  ref.read(cartProvider.notifier).loadCart(),
                              child: const Text('Coba Lagi'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : EmptyState(
                      icon: Icons.shopping_bag_outlined,
                      title: 'Keranjang Masih Kosong',
                      subtitle:
                          'Yuk, temukan tas, sepatu, sandal, dan dompet cantik favoritmu di VELOURA!',
                      buttonText: 'Mulai Belanja',
                      onButtonPressed: () {
                        if (Navigator.of(context).canPop()) {
                          context.pop();
                        } else {
                          context.go('/customer');
                        }
                      },
                    ))
              : RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () => ref.read(cartProvider.notifier).loadCart(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 150),
                    itemCount: cartState.items.length,
                    itemBuilder: (context, index) {
                      final item = cartState.items[index];
                      final isSelected = cartState.selectedIds.isEmpty
                          ? item.isAvailable
                          : cartState.selectedIds.contains(item.idCart);
                      return _CartItemCard(
                        item: item,
                        isSelected: isSelected,
                        onToggleSelect: item.isAvailable
                            ? () => ref
                                .read(cartProvider.notifier)
                                .toggleSelectItem(item.idCart)
                            : null,
                        categoryIcon:
                            _getCategoryIcon(item.product.categoryName),
                        onIncrease: () {
                          ref
                              .read(cartProvider.notifier)
                              .increaseQuantity(item.idCart);
                        },
                        onDecrease: () {
                          if (item.quantity == 1) {
                            _showDeleteConfirmation(context, ref, item);
                          } else {
                            ref
                                .read(cartProvider.notifier)
                                .decreaseQuantity(item.idCart);
                          }
                        },
                        onDelete: () =>
                            _showDeleteConfirmation(context, ref, item),
                      );
                    },
                  ),
                ),
      bottomSheet: cartState.items.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.white,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.cardShadow,
                    blurRadius: 10,
                    offset: const Offset(0, -4),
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
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Pembayaran:',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.grey500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                cartState.formattedSelectedSubtotal,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${cartState.selectedItems.fold<int>(0, (s, i) => s + i.quantity)} Item Dipilih',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      text: 'Lanjut Checkout (Click & Collect)',
                      icon: Icons.shopping_cart_checkout_rounded,
                      onPressed: cartState.selectedItems.isEmpty
                          ? null
                          : () => context.push('/checkout'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CartItemCard extends StatelessWidget {
  final CartItemModel item;
  final bool isSelected;
  final VoidCallback? onToggleSelect;
  final IconData categoryIcon;
  final VoidCallback onIncrease;
  final VoidCallback onDecrease;
  final VoidCallback onDelete;

  const _CartItemCard({
    required this.item,
    required this.isSelected,
    this.onToggleSelect,
    required this.categoryIcon,
    required this.onIncrease,
    required this.onDecrease,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: isSelected,
              activeColor: AppColors.primary,
              onChanged: onToggleSelect == null ? null : (_) => onToggleSelect!(),
              visualDensity: VisualDensity.compact,
            ),
            // Thumbnail / Icon
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: AppColors.lightPink.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Icon(categoryIcon, size: 36, color: AppColors.primary),
              ),
            ),
            const SizedBox(width: 12),

            // Deskripsi & Kontrol kuantitas
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.product.productName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            color: AppColors.darkText,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 20,
                          color: AppColors.grey500,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: onDelete,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Detail varian ukuran dan warna
                  Wrap(
                    spacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.grey100,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Warna: ${item.selectedColor}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.grey700,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.grey100,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Ukuran: ${item.selectedSize}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.grey700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Harga dan selector kuantitas
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.formattedTotalPrice,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.grey300),
                        ),
                        child: Row(
                          children: [
                            InkWell(
                              onTap: onDecrease,
                              borderRadius: BorderRadius.circular(8),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(Icons.remove, size: 16),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '${item.quantity}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: item.quantity < item.product.stock
                                  ? onIncrease
                                  : null,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  Icons.add,
                                  size: 16,
                                  color: item.quantity < item.product.stock
                                      ? AppColors.darkText
                                      : AppColors.grey300,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

