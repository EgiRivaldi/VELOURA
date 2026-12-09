import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/product_card_placeholder.dart';
import 'providers/cart_provider.dart';
import 'providers/product_provider.dart';
import 'widgets/product_card_item.dart';

class CustomerCategoriesPage extends ConsumerStatefulWidget {
  final String? initialCategory;

  const CustomerCategoriesPage({super.key, this.initialCategory});

  @override
  ConsumerState<CustomerCategoriesPage> createState() =>
      _CustomerCategoriesPageState();
}

class _CustomerCategoriesPageState
    extends ConsumerState<CustomerCategoriesPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(selectedCategoryFilterProvider.notifier).state =
            widget.initialCategory!;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedCategory = ref.watch(selectedCategoryFilterProvider);
    final categoriesAsync = ref.watch(categoriesListProvider);
    final productsAsync = ref.watch(filteredProductsProvider);
    final sortBy = ref.watch(sortByProvider);
    final inStockOnly = ref.watch(inStockOnlyFilterProvider);
    final cartCount = ref.watch(cartBadgeCountProvider);

    final dynamicCategories = <Map<String, String>>[
      const {'id': 'all', 'label': 'Semua'},
      ...?categoriesAsync.whenOrNull(
        data: (list) => list
            .map((c) => {'id': c.idCategory, 'label': c.categoryName})
            .toList(growable: false),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Katalog & Kategori'),
        actions: [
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
      body: Column(
        children: [
          // Search Bar & Filter Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            color: AppColors.white,
            child: Column(
              children: [
                // Input Pencarian
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Cari tas, heels, sandal, dompet...',
                    prefixIcon:
                        const Icon(Icons.search, color: AppColors.grey500),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              ref.read(searchQueryProvider.notifier).state = '';
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (val) {
                    ref.read(searchQueryProvider.notifier).state = val;
                  },
                ),
                const SizedBox(height: 12),

                // Kategori Chips & Sorting
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ...dynamicCategories.map((cat) {
                              final isSelected = selectedCategory == cat['id'];
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  label: Text(cat['label']!),
                                  selected: isSelected,
                                  onSelected: (selected) {
                                    if (selected) {
                                      ref
                                          .read(selectedCategoryFilterProvider
                                              .notifier)
                                          .state = cat['id']!;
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
                                  backgroundColor: AppColors.lightPink
                                      .withValues(alpha: 0.4),
                                  side: BorderSide.none,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                ),
                              );
                            }),
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: const Text('Stok Tersedia'),
                                selected: inStockOnly,
                                onSelected: (selected) {
                                  ref
                                      .read(inStockOnlyFilterProvider.notifier)
                                      .state = selected;
                                },
                                selectedColor: AppColors.accent,
                                checkmarkColor: AppColors.white,
                                labelStyle: TextStyle(
                                  color: inStockOnly
                                      ? AppColors.white
                                      : AppColors.darkText,
                                  fontWeight: inStockOnly
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                  fontSize: 12,
                                ),
                                backgroundColor: AppColors.background,
                                side: BorderSide(
                                  color: inStockOnly
                                      ? AppColors.accent
                                      : AppColors.grey300,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),

                    // PopupMenu Sorting
                    PopupMenuButton<String>(
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.lightPink.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.swap_vert_rounded,
                          size: 20,
                          color: AppColors.primary,
                        ),
                      ),
                      tooltip: 'Urutkan Produk',
                      initialValue: sortBy,
                      onSelected: (val) {
                        ref.read(sortByProvider.notifier).state = val;
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'latest',
                          child: Text('Terbaru'),
                        ),
                        const PopupMenuItem(
                          value: 'price_asc',
                          child: Text('Harga: Termurah'),
                        ),
                        const PopupMenuItem(
                          value: 'price_desc',
                          child: Text('Harga: Termahal'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Grid Produk
          Expanded(
            child: productsAsync.when(
              loading: () => GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 0.68,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: 6,
                itemBuilder: (_, index) => const ProductCardPlaceholder(),
              ),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline,
                          color: AppColors.error, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        'Gagal memuat produk: $err',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => ref.refresh(filteredProductsProvider),
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (products) {
                if (products.isEmpty) {
                  return EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Produk Tidak Ditemukan',
                    subtitle:
                        'Coba kata kunci lain atau pilih kategori yang berbeda.',
                    buttonText: 'Reset Filter',
                    onButtonPressed: () {
                      _searchController.clear();
                      ref.read(searchQueryProvider.notifier).state = '';
                      ref
                          .read(selectedCategoryFilterProvider.notifier)
                          .state = 'all';
                      ref.read(sortByProvider.notifier).state = 'popular';
                    },
                  );
                }

                return GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.68,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return ProductCardItem(product: product);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
