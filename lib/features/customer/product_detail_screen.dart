import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/loading_state.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/product_image_widget.dart';
import '../../../data/models/product_model.dart';
import 'providers/cart_provider.dart';
import 'providers/product_provider.dart';
import 'providers/wishlist_provider.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  final String idProduct;

  const ProductDetailScreen({
    super.key,
    required this.idProduct,
  });

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  String? _selectedSize;
  String? _selectedColor;
  int _quantity = 1;

  void _initSelections(ProductModel product) {
    final active = product.activeVariants;
    if (active.isNotEmpty) {
      final firstInStock = active.firstWhere(
        (v) => v.availableStock > 0,
        orElse: () => active.first,
      );
      _selectedColor ??= firstInStock.color;
      _selectedSize ??= firstInStock.size;
      return;
    }

    if (_selectedSize == null && product.sizeList.isNotEmpty) {
      _selectedSize = product.sizeList.first;
    }
    if (_selectedColor == null && product.colorList.isNotEmpty) {
      _selectedColor = product.colorList.first;
    }
  }

  int _availableStockForSelection(ProductModel product) {
    if (product.activeVariants.isNotEmpty &&
        _selectedColor != null &&
        _selectedSize != null) {
      final matched = product.findVariant(
        color: _selectedColor!,
        size: _selectedSize!,
      );
      return matched?.availableStock ?? 0;
    }
    return product.effectiveAvailableStock;
  }

  Future<void> _handleAddToCart(ProductModel product) async {
    if (product.isOutOfStock) return;

    if (_selectedSize == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih ukuran terlebih dahulu'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (_selectedColor == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih varian warna terlebih dahulu'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final success = await ref.read(cartProvider.notifier).addToCart(
          product: product,
          selectedSize: _selectedSize!,
          selectedColor: _selectedColor!,
          quantity: _quantity,
        );

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${product.productName} ($_selectedColor, $_selectedSize) x$_quantity berhasil dimasukkan ke keranjang!',
          ),
          backgroundColor: AppColors.primary,
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Lihat Keranjang',
            textColor: AppColors.white,
            onPressed: () {
              context.push('/cart');
            },
          ),
        ),
      );
    } else {
      final errorMsg = ref.read(cartProvider).errorMessage ??
          'Gagal menambahkan produk ke keranjang';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(productDetailProvider(widget.idProduct));
    final cartCount = ref.watch(cartBadgeCountProvider);

    return productAsync.when(
      loading: () => const Scaffold(
        body: LoadingState(message: 'Memuat detail produk...'),
      ),
      error: (err, stack) => Scaffold(
        appBar: AppBar(title: const Text('Detail Produk')),
        body: Center(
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
                  'Gagal memuat detail produk: $err',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: () =>
                      ref.invalidate(productDetailProvider(widget.idProduct)),
                  child: const Text('Coba Lagi'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (product) {
        if (product == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Detail Produk')),
            body: const Center(
              child: Text('Produk tidak ditemukan atau sudah dinonaktifkan.'),
            ),
          );
        }

        _initSelections(product);
        final isOutOfStock = product.isOutOfStock;
        final selectedAvailableStock = _availableStockForSelection(product);
        final isSelectedVariantUnavailable =
            isOutOfStock || selectedAvailableStock <= 0;
        final selectedVariant = (product.activeVariants.isNotEmpty &&
                _selectedColor != null &&
                _selectedSize != null)
            ? product.findVariant(
                color: _selectedColor!,
                size: _selectedSize!,
              )
            : null;
        if (_quantity > selectedAvailableStock && selectedAvailableStock > 0) {
          _quantity = selectedAvailableStock;
        }
        final cartItems = ref.watch(cartProvider).items;
        final currentQtyInCart = cartItems
            .where((i) => i.idProduct == product.idProduct)
            .fold(0, (sum, i) => sum + i.quantity);
        final isMaxCartReached =
            !isSelectedVariantUnavailable &&
            currentQtyInCart >= selectedAvailableStock;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              product.productName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              IconButton(
                icon: Icon(
                  ref.watch(isInWishlistProvider(product.idProduct))
                      ? Icons.favorite
                      : Icons.favorite_border,
                  color: ref.watch(isInWishlistProvider(product.idProduct))
                      ? AppColors.primary
                      : null,
                ),
                tooltip: 'Simpan ke Wishlist',
                onPressed: () {
                  ref.read(wishlistProvider.notifier).toggleWishlist(product);
                  final isFav =
                      ref.read(isInWishlistProvider(product.idProduct));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        isFav
                            ? '${product.productName} ditambahkan ke wishlist'
                            : '${product.productName} dihapus dari wishlist',
                      ),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),
              Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.shopping_bag_outlined),
                    onPressed: () => context.push('/cart'),
                  ),
                  if (cartCount > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '$cartCount',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Visual Gambar Utama Produk
                Container(
                  height: 280,
                  width: double.infinity,
                  color: isOutOfStock
                      ? AppColors.grey300.withValues(alpha: 0.5)
                      : AppColors.lightPink.withValues(alpha: 0.5),
                  child: Stack(
                    children: [
                      ProductImageWidget(
                        imageUrl: product.imageUrl,
                        category: product.categoryName,
                        iconSize: 110,
                        isOutOfStock: isOutOfStock,
                      ),
                      if (product.hasDiscount && !isOutOfStock)
                        Positioned(
                          top: 16,
                          left: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.accent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Diskon ${product.discountPercentage}%',
                              style: const TextStyle(
                                color: AppColors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      if (isOutOfStock)
                        Positioned.fill(
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.3),
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.error,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Text(
                                  'STOK HABIS DI TOKO VELOURA',
                                  style: TextStyle(
                                    color: AppColors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Card info produk
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Kategori & Rating
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.lightPink,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              product.categoryName ?? 'Fashion',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (product.hasRealRating)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.star_rounded,
                                    color: Color(0xFFFFB300), size: 20),
                                const SizedBox(width: 4),
                                Text(
                                  product.rating!.toStringAsFixed(1),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                if (product.reviewCount != null &&
                                    product.reviewCount! > 0) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(${product.reviewCount} ulasan)',
                                    style: const TextStyle(
                                      color: AppColors.grey500,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Nama Produk
                      Text(
                        product.productName,
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.darkText,
                              fontSize: 20,
                            ),
                      ),
                      const SizedBox(height: 10),

                      // Harga
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.end,
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          Text(
                            product.formattedPrice,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                          if (product.formattedOriginalPrice != null)
                            Text(
                              product.formattedOriginalPrice!,
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.grey500,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Keterangan Stok Varian / Total Nyata
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isSelectedVariantUnavailable
                                ? Icons.cancel_outlined
                                : Icons.check_circle_outline,
                            size: 16,
                            color: isSelectedVariantUnavailable
                                ? AppColors.error
                                : AppColors.success,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              isOutOfStock
                                  ? 'Stok produk habis di toko fisik VELOURA'
                                  : product.activeVariants.isNotEmpty
                                      ? (selectedVariant == null
                                          ? 'Kombinasi warna $_selectedColor & ukuran $_selectedSize tidak tersedia'
                                          : selectedVariant.availableStock > 0
                                              ? 'Tersedia ${selectedVariant.availableStock} pcs untuk varian $_selectedColor / $_selectedSize (Total tersedia: ${product.effectiveAvailableStock} pcs)'
                                              : 'Varian $_selectedColor / $_selectedSize sedang habis')
                                      : 'Tersedia ${product.effectiveAvailableStock} pcs di toko fisik VELOURA',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: isSelectedVariantUnavailable
                                    ? AppColors.error
                                    : AppColors.grey700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 16),

                      // Pilihan Warna
                      Text(
                        'Pilih Warna:',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: product.colorList.map((color) {
                          final isSelected = _selectedColor == color;
                          return ChoiceChip(
                            label: Text(color),
                            selected: isSelected,
                            onSelected: isOutOfStock
                                ? null
                                : (selected) {
                                    if (selected) {
                                      setState(() => _selectedColor = color);
                                    }
                                  },
                            selectedColor: AppColors.primary,
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? AppColors.white
                                  : AppColors.darkText,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              fontSize: 12,
                            ),
                            backgroundColor: AppColors.white,
                            side: BorderSide(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.grey300,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),

                      // Pilihan Ukuran
                      Text(
                        'Pilih Ukuran:',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: product.sizeList.map((size) {
                          final isSelected = _selectedSize == size;
                          return ChoiceChip(
                            label: Text(size),
                            selected: isSelected,
                            onSelected: isOutOfStock
                                ? null
                                : (selected) {
                                    if (selected) {
                                      setState(() => _selectedSize = size);
                                    }
                                  },
                            selectedColor: AppColors.primary,
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? AppColors.white
                                  : AppColors.darkText,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              fontSize: 12,
                            ),
                            backgroundColor: AppColors.white,
                            side: BorderSide(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.grey300,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),

                      // Quantity Selector
                      if (!isOutOfStock) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Jumlah Pembelian:',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.grey300),
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.remove, size: 18),
                                    onPressed: _quantity > 1
                                        ? () => setState(() => _quantity--)
                                        : null,
                                  ),
                                  Text(
                                    '$_quantity',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.add, size: 18),
                                    onPressed: _quantity < selectedAvailableStock
                                        ? () => setState(() => _quantity++)
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                      ],

                      const Divider(),
                      const SizedBox(height: 16),

                      // Deskripsi Produk
                      Text(
                        'Deskripsi Produk',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        product.description,
                        style: const TextStyle(
                          color: AppColors.grey700,
                          fontSize: 13,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Info Click & Collect
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.lightPink.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.secondary.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.storefront_outlined,
                                color: AppColors.primary, size: 24),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Click & Collect VELOURA',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: AppColors.darkText,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Pesan sekarang, ambil langsung di toko VELOURA setelah siap.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppColors.grey700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomSheet: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
              child: Row(
                children: [
                  Expanded(
                    child: PrimaryButton(
                      text: isOutOfStock
                          ? 'Stok Habis'
                          : isSelectedVariantUnavailable
                              ? 'Varian Tidak Tersedia'
                              : isMaxCartReached
                                  ? 'Maksimal di Keranjang ($currentQtyInCart/$selectedAvailableStock)'
                                  : '+ Tambah ke Keranjang',
                      icon: isSelectedVariantUnavailable || isMaxCartReached
                          ? Icons.block
                          : Icons.add_shopping_cart_rounded,
                      onPressed: isSelectedVariantUnavailable || isMaxCartReached
                          ? null
                          : () => _handleAddToCart(product),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
