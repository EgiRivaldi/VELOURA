import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_logo_widget.dart';
import '../../../core/widgets/glass_search_bar.dart';
import '../../../core/widgets/product_card_placeholder.dart';
import '../../../core/widgets/section_header.dart';
import '../../../data/models/product_model.dart';
import '../auth/auth_provider.dart';
import 'customer_shell.dart';
import 'providers/cart_provider.dart';
import 'providers/product_provider.dart';
import 'widgets/product_card_item.dart';

class CustomerHomePage extends ConsumerStatefulWidget {
  const CustomerHomePage({super.key});

  @override
  ConsumerState<CustomerHomePage> createState() => _CustomerHomePageState();
}

class _CustomerHomePageState extends ConsumerState<CustomerHomePage> {
  late final TextEditingController _searchController = TextEditingController(
    text: ref.read(homeSearchQueryProvider),
  );
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(homeSearchQueryProvider.notifier).state = '';
    _searchFocusNode.unfocus();
  }

  SliverGridDelegateWithFixedCrossAxisCount _gridDelegateForWidth(
    double width,
  ) {
    final columns = width >= 900 ? 4 : (width >= 600 ? 3 : 2);
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      childAspectRatio: 0.68,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
    );
  }

  void _showHowToPickupDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.qr_code_2_rounded, color: AppColors.primary, size: 28),
            SizedBox(width: 10),
            Text('Cara Ambil Barang'),
          ],
        ),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _PickupStepTile(
                step: '1',
                title: 'Pilih & Pesan Online',
                desc: 'Pilih tas, sepatu, sandal, atau dompet favoritmu dengan ukuran dan warna yang diinginkan.',
              ),
              _PickupStepTile(
                step: '2',
                title: 'Bayar Online',
                desc: 'Selesaikan pembayaran secara online dengan aman.',
              ),
              _PickupStepTile(
                step: '3',
                title: 'Dapatkan Kode Pickup',
                desc: 'Simpan kode unik pickup yang muncul di halaman Pesanan Saya.',
              ),
              _PickupStepTile(
                step: '4',
                title: 'Ambil di Toko VELOURA',
                desc: 'Kunjungi toko fisik VELOURA, tunjukkan kode pickup ke staf kasir, dan bawa pulang barangmu!',
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  IconData _iconForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('tas')) return Icons.shopping_bag_outlined;
    if (lower.contains('sepatu')) return Icons.directions_walk_outlined;
    if (lower.contains('sandal')) return Icons.flip_to_back_outlined;
    if (lower.contains('dompet')) return Icons.account_balance_wallet_outlined;
    return Icons.category_outlined;
  }

  Widget _buildCatalogErrorSliver({
    required String title,
    required Object error,
    required VoidCallback onRetry,
  }) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.lightPink),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                color: AppColors.error,
                size: 32,
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.darkText,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Text(
                '$error',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: AppColors.grey700),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCatalogEmptySliver(String message) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.lightPink),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                color: AppColors.primary,
                size: 36,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.grey700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<String>(homeSearchQueryProvider, (_, next) {
      if (_searchController.text != next) {
        _searchController.value = TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
    });

    final user = ref.watch(currentUserProvider);
    final cartCount = ref.watch(cartBadgeCountProvider);
    final searchQuery = ref.watch(homeSearchQueryProvider).trim();
    final isSearching = searchQuery.isNotEmpty;
    final searchResultsAsync = ref.watch(homeSearchResultsProvider);
    final categoriesAsync = ref.watch(categoriesListProvider);
    final latestProductsAsync = ref.watch(latestProductsProvider);
    final recommendedProductsAsync = ref.watch(recommendedProductsProvider);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final gridDelegate = _gridDelegateForWidth(screenWidth);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () async {
            ref.invalidate(categoriesListProvider);
            ref.invalidate(latestProductsProvider);
            ref.invalidate(recommendedProductsProvider);
            ref.invalidate(homeSearchResultsProvider);
          },
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(26),
                    bottomRight: Radius.circular(26),
                  ),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [AppColors.primary, AppColors.accent],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Stack(
                      children: [
                        // Tonal rose highlights under the search bar give BackdropFilter real edges to refract.
                        Positioned(
                          left: -24,
                          bottom: -34,
                          child: IgnorePointer(
                            child: Container(
                              width: 128,
                              height: 128,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.secondary.withValues(
                                  alpha: 0.34,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 18,
                          bottom: -28,
                          child: IgnorePointer(
                            child: Container(
                              width: 96,
                              height: 96,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.16),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const AppLogoWidget(
                                    size: 42,
                                    showShadow: false,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppConstants.appName,
                                          style: const TextStyle(
                                            color: AppColors.white,
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Hai, ${user?.name ?? 'Sobat VELOURA'}! 👋',
                                          style: TextStyle(
                                            color: AppColors.white.withValues(
                                              alpha: 0.92,
                                            ),
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.notifications_outlined,
                                      color: AppColors.white,
                                    ),
                                    tooltip: 'Notifikasi',
                                    onPressed: () {
                                      ref
                                              .read(
                                                customerTabProvider.notifier,
                                              )
                                              .state =
                                          3;
                                    },
                                  ),
                                  Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Container(
                                        decoration: BoxDecoration(
                                          color: AppColors.white.withValues(
                                            alpha: 0.2,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.35,
                                            ),
                                          ),
                                        ),
                                        child: IconButton(
                                          icon: const Icon(
                                            Icons.shopping_bag_outlined,
                                            color: AppColors.white,
                                          ),
                                          tooltip: 'Keranjang Belanja',
                                          onPressed: () =>
                                              context.push('/cart'),
                                        ),
                                      ),
                                      if (cartCount > 0)
                                        Positioned(
                                          top: 4,
                                          right: 4,
                                          child: Container(
                                            padding: const EdgeInsets.all(4),
                                            decoration: const BoxDecoration(
                                              color: AppColors.accent,
                                              shape: BoxShape.circle,
                                            ),
                                            constraints: const BoxConstraints(
                                              minWidth: 18,
                                              minHeight: 18,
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
                                ],
                              ),
                              const SizedBox(height: 16),
                              GlassSearchBar(
                                controller: _searchController,
                                focusNode: _searchFocusNode,
                                onChanged: (val) {
                                  ref
                                          .read(
                                            homeSearchQueryProvider.notifier,
                                          )
                                          .state =
                                      val;
                                },
                                onClear: () {
                                  ref
                                          .read(
                                            homeSearchQueryProvider.notifier,
                                          )
                                          .state =
                                      '';
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              if (isSearching)
                ..._buildSearchSlivers(
                  query: searchQuery,
                  resultsAsync: searchResultsAsync,
                  gridDelegate: gridDelegate,
                )
              else ...[
                // Banner Koleksi VELOURA (konten akurat tanpa klaim diskon palsu)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          colors: [AppColors.primary, AppColors.secondary],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            right: 12,
                            bottom: 10,
                            child: Icon(
                              Icons.storefront_rounded,
                              size: 80,
                              color: AppColors.white.withValues(alpha: 0.2),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Koleksi Fashion VELOURA',
                                  style: TextStyle(
                                    color: AppColors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Belanja tas, sepatu, sandal, & dompet dengan ambil langsung di toko',
                                  style: TextStyle(
                                    color: AppColors.white.withValues(
                                      alpha: 0.9,
                                    ),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                InkWell(
                                  onTap: () {
                                    ref
                                            .read(
                                              selectedCategoryFilterProvider
                                                  .notifier,
                                            )
                                            .state =
                                        'all';
                                    ref
                                            .read(customerTabProvider.notifier)
                                            .state =
                                        1;
                                  },
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.white,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Text(
                                      'Jelajahi Katalog',
                                      style: TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Kartu Informasi Click & Collect
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.lightPink),
                        boxShadow: const [
                          BoxShadow(
                            color: AppColors.cardShadow,
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Expanded(
                            child: _buildStepItem(
                              icon: Icons.shopping_bag_outlined,
                              title: 'Pesan Online',
                              subtitle: 'Pilih warna & size',
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 12,
                            color: AppColors.grey500,
                          ),
                          Expanded(
                            child: _buildStepItem(
                              icon: Icons.payment_outlined,
                              title: 'Bayar Online',
                              subtitle: 'Konfirmasi instan',
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 12,
                            color: AppColors.grey500,
                          ),
                          Expanded(
                            child: _buildStepItem(
                              icon: Icons.storefront_outlined,
                              title: 'Ambil di Toko',
                              subtitle: 'Gunakan kode pickup',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Shortcut Fitur Utama
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Expanded(
                          child: _ShortcutButton(
                            icon: Icons.category_rounded,
                            label: 'Kategori',
                            color: AppColors.primary,
                            onTap: () {
                              ref.read(customerTabProvider.notifier).state = 1;
                            },
                          ),
                        ),
                        Expanded(
                          child: _ShortcutButton(
                            icon: Icons.receipt_long_rounded,
                            label: 'Pesanan Saya',
                            color: AppColors.accent,
                            onTap: () {
                              ref.read(customerTabProvider.notifier).state = 2;
                            },
                          ),
                        ),
                        Expanded(
                          child: _ShortcutButton(
                            icon: Icons.qr_code_scanner_rounded,
                            label: 'Cara Ambil',
                            color: const Color(0xFF8E24AA),
                            onTap: () => _showHowToPickupDialog(context),
                          ),
                        ),
                        Expanded(
                          child: _ShortcutButton(
                            icon: Icons.notifications_active_rounded,
                            label: 'Notifikasi',
                            color: const Color(0xFFFF6F00),
                            onTap: () {
                              ref.read(customerTabProvider.notifier).state = 3;
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Kategori Pilihan (dimuat dinamis dari MariaDB via API)
                SliverToBoxAdapter(
                  child: SectionHeader(
                    title: 'Kategori Pilihan',
                    actionText: 'Lihat Semua',
                    onActionTap: () {
                      ref.read(selectedCategoryFilterProvider.notifier).state =
                          'all';
                      ref.read(customerTabProvider.notifier).state = 1;
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 96,
                    child: categoriesAsync.when(
                      loading: () => const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                      error: (_, _) => Center(
                        child: TextButton.icon(
                          onPressed: () =>
                              ref.invalidate(categoriesListProvider),
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Muat ulang kategori'),
                        ),
                      ),
                      data: (categories) {
                        if (categories.isEmpty) {
                          return const Center(
                            child: Text(
                              'Belum ada kategori tersedia',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.grey500,
                              ),
                            ),
                          );
                        }
                        return ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: categories.length,
                          itemBuilder: (_, index) {
                            final cat = categories[index];
                            return _CategoryCircleButton(
                              icon: _iconForCategory(cat.categoryName),
                              label: cat.categoryName,
                              onTap: () {
                                ref
                                    .read(
                                      selectedCategoryFilterProvider.notifier,
                                    )
                                    .state = cat.idCategory;
                                ref.read(customerTabProvider.notifier).state =
                                    1;
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ),

                // Produk Terbaru
                SliverToBoxAdapter(
                  child: SectionHeader(
                    title: 'Produk Terbaru',
                    actionText: 'Semua Produk',
                    onActionTap: () {
                      ref.read(selectedCategoryFilterProvider.notifier).state =
                          'all';
                      ref.read(customerTabProvider.notifier).state = 1;
                    },
                  ),
                ),
                latestProductsAsync.when(
                  loading: () => SliverToBoxAdapter(
                    child: SizedBox(
                      height: 230,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: 4,
                        itemBuilder: (_, index) => const SizedBox(
                          width: 160,
                          child: ProductCardPlaceholder(),
                        ),
                      ),
                    ),
                  ),
                  error: (err, _) => _buildCatalogErrorSliver(
                    title: 'Gagal memuat produk terbaru',
                    error: err,
                    onRetry: () => ref.invalidate(latestProductsProvider),
                  ),
                  data: (products) {
                    if (products.isEmpty) {
                      return _buildCatalogEmptySliver(
                        'Belum ada produk aktif di katalog VELOURA saat ini.',
                      );
                    }
                    return SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverGrid(
                        gridDelegate: gridDelegate,
                        delegate: SliverChildBuilderDelegate(
                          (context, index) =>
                              ProductCardItem(product: products[index]),
                          childCount: products.length,
                        ),
                      ),
                    );
                  },
                ),

                // Koleksi Tersedia
                SliverToBoxAdapter(
                  child: SectionHeader(
                    title: 'Siap Diambil di Toko',
                    actionText: 'Lihat Semua',
                    onActionTap: () {
                      ref.read(selectedCategoryFilterProvider.notifier).state =
                          'all';
                      ref.read(inStockOnlyFilterProvider.notifier).state = true;
                      ref.read(sortByProvider.notifier).state = 'latest';
                      ref.read(customerTabProvider.notifier).state = 1;
                    },
                  ),
                ),
                recommendedProductsAsync.when(
                  loading: () => SliverToBoxAdapter(
                    child: SizedBox(
                      height: 230,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: 4,
                        itemBuilder: (_, index) => const SizedBox(
                          width: 160,
                          child: ProductCardPlaceholder(),
                        ),
                      ),
                    ),
                  ),
                  error: (err, _) => _buildCatalogErrorSliver(
                    title: 'Gagal memuat koleksi tersedia',
                    error: err,
                    onRetry: () => ref.invalidate(recommendedProductsProvider),
                  ),
                  data: (products) {
                    if (products.isEmpty) {
                      return _buildCatalogEmptySliver(
                        'Belum ada produk berstok tersedia saat ini.',
                      );
                    }
                    return SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverGrid(
                        gridDelegate: gridDelegate,
                        delegate: SliverChildBuilderDelegate(
                          (context, index) =>
                              ProductCardItem(product: products[index]),
                          childCount: products.length,
                        ),
                      ),
                    );
                  },
                ),
              ],

              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSearchSlivers({
    required String query,
    required AsyncValue<List<ProductModel>> resultsAsync,
    required SliverGridDelegateWithFixedCrossAxisCount gridDelegate,
  }) {
    final countLabel = resultsAsync.whenOrNull(
      data: (items) => '${items.length} produk cocok di Beranda',
      loading: () => 'Mencari produk yang cocok...',
    );

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Hasil pencarian "$query"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkText,
                      ),
                    ),
                    if (countLabel != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        countLabel,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.grey700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _clearSearch,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.accent,
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text(
                  'Reset',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
      resultsAsync.when(
        loading: () => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid(
            gridDelegate: gridDelegate,
            delegate: SliverChildBuilderDelegate(
              (_, index) => const ProductCardPlaceholder(),
              childCount: 4,
            ),
          ),
        ),
        error: (err, _) => SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.lightPink),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.error,
                    size: 40,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Gagal mencari produk: $err',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.darkText,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () => ref.invalidate(homeSearchResultsProvider),
                    child: const Text('Coba Lagi'),
                  ),
                ],
              ),
            ),
          ),
        ),
        data: (products) {
          if (products.isEmpty) {
            return SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.lightPink),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: const BoxDecoration(
                          color: AppColors.lightPink,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.search_off_rounded,
                          size: 40,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Produk Tidak Ditemukan',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Belum ada produk yang cocok dengan "$query". Coba kata kunci tas, heels, sandal, atau dompet.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.grey700,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton(
                        onPressed: _clearSearch,
                        child: const Text('Tampilkan Semua Beranda'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              gridDelegate: gridDelegate,
              delegate: SliverChildBuilderDelegate(
                (context, index) => ProductCardItem(product: products[index]),
                childCount: products.length,
              ),
            ),
          );
        },
      ),
    ];
  }

  Widget _buildStepItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: AppColors.primary, size: 20),
        const SizedBox(height: 4),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: AppColors.darkText,
          ),
        ),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 8, color: AppColors.grey700),
        ),
      ],
    );
  }
}

class _ShortcutButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ShortcutButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.darkText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryCircleButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _CategoryCircleButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.lightPink.withValues(alpha: 0.4),
                border: Border.all(
                  color: AppColors.secondary.withValues(alpha: 0.4),
                  width: 1.5,
                ),
              ),
              child: Icon(icon, color: AppColors.primary, size: 28),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.darkText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PickupStepTile extends StatelessWidget {
  final String step;
  final String title;
  final String desc;

  const _PickupStepTile({
    required this.step,
    required this.title,
    required this.desc,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 12,
            backgroundColor: AppColors.primary,
            child: Text(
              step,
              style: const TextStyle(
                color: AppColors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.grey700,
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
