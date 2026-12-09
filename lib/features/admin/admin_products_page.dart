import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/product_image_widget.dart';
import '../../data/models/product_model.dart';
import '../../data/models/product_variant_model.dart';
import '../customer/providers/product_provider.dart';
import 'providers/admin_product_provider.dart';

class AdminProductsPage extends ConsumerStatefulWidget {
  const AdminProductsPage({super.key});

  @override
  ConsumerState<AdminProductsPage> createState() => _AdminProductsPageState();
}

class _AdminProductsPageState extends ConsumerState<AdminProductsPage> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'all';
  String _selectedStatus = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _emojiForCategory(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('tas')) return '👜';
    if (lower.contains('sepatu')) return '👠';
    if (lower.contains('sandal')) return '👡';
    if (lower.contains('dompet')) return '👛';
    return '✨';
  }

  void _reloadProducts() {
    ref.read(adminProductListProvider.notifier).loadProducts(
          categoryId: _selectedCategory,
          search: _searchController.text.trim(),
          status: _selectedStatus,
        );
  }

  void _onCategorySelected(String catId) {
    setState(() => _selectedCategory = catId);
    _reloadProducts();
  }

  void _onStatusSelected(String status) {
    setState(() => _selectedStatus = status);
    _reloadProducts();
  }

  void _onSearchChanged(String val) {
    ref.read(adminProductListProvider.notifier).loadProducts(
          categoryId: _selectedCategory,
          search: val.trim(),
          status: _selectedStatus,
        );
  }

  Future<void> _openAddProduct() async {
    await context.push(AppRoutes.adminAddProduct);
    if (mounted) _reloadProducts();
  }

  Future<void> _openEditProduct(ProductModel product) async {
    await context.push('/admin/edit-product/${product.idProduct}');
    if (mounted) _reloadProducts();
  }

  void _showManageCategoriesDialog() {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Row(
              children: [
                Icon(Icons.category_outlined, color: AppColors.primary),
                SizedBox(width: 10),
                Text(
                  'Tambah Kategori',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Kategori',
                    hintText: 'Contoh: Aksesoris',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descController,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi (Opsional)',
                  ),
                  maxLines: 2,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final name = nameController.text.trim();
                        if (name.length < 2) return;
                        setDialogState(() => isSubmitting = true);
                        final nav = Navigator.of(ctx);
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          await ref
                              .read(categoryRepositoryProvider)
                              .createCategory(
                                categoryName: name,
                                description: descController.text.trim(),
                              );
                          ref.invalidate(categoriesListProvider);
                          nav.pop();
                          messenger.showSnackBar(
                            SnackBar(
                              content:
                                  Text('Kategori "$name" berhasil ditambahkan.'),
                              backgroundColor: AppColors.primary,
                            ),
                          );
                        } catch (e) {
                          setDialogState(() => isSubmitting = false);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('$e'),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAdjustStockDialog(ProductModel product) {
    final variants = product.variants;
    ProductVariantModel? selectedVariant =
        variants.isNotEmpty ? variants.first : null;
    int currentStock = selectedVariant?.stock ?? product.stock;
    final stockController = TextEditingController(text: currentStock.toString());
    final reasonController =
        TextEditingController(text: 'Penyesuaian stok fisik toko');
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final reserved = selectedVariant?.reservedStock ?? product.reservedStock;
            final availablePreview =
                currentStock > reserved ? currentStock - reserved : 0;

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.lightPink,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.edit_note, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Sesuaikan Stok Varian',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.productName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: AppColors.darkText,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 12),
                    if (variants.isNotEmpty) ...[
                      const Text(
                        'Pilih Varian:',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.darkText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: selectedVariant?.idVariant,
                        isExpanded: true,
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: variants
                            .map(
                              (v) => DropdownMenuItem(
                                value: v.idVariant,
                                child: Text(
                                  '${v.color} / ${v.size} (Fisik: ${v.stock}, Res: ${v.reservedStock})',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val == null) return;
                          final next = variants.firstWhere(
                            (v) => v.idVariant == val,
                            orElse: () => variants.first,
                          );
                          setDialogState(() {
                            selectedVariant = next;
                            currentStock = next.stock;
                            stockController.text = next.stock.toString();
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.lightPink.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Reservasi: $reserved',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.grey700,
                            ),
                          ),
                          Text(
                            'Tersedia Baru: $availablePreview',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Stok Fisik Baru:',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.darkText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        IconButton.filledTonal(
                          onPressed: currentStock > reserved
                              ? () {
                                  setDialogState(() {
                                    currentStock--;
                                    stockController.text =
                                        currentStock.toString();
                                  });
                                }
                              : null,
                          icon: const Icon(Icons.remove),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.lightPink,
                            foregroundColor: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: stockController,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            decoration: InputDecoration(
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 10),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onChanged: (val) {
                              final parsed = int.tryParse(val) ?? 0;
                              setDialogState(() => currentStock = parsed);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          onPressed: () {
                            setDialogState(() {
                              currentStock++;
                              stockController.text = currentStock.toString();
                            });
                          },
                          icon: const Icon(Icons.add),
                          style: IconButton.styleFrom(
                            backgroundColor: AppColors.lightPink,
                            foregroundColor: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reasonController,
                      decoration: InputDecoration(
                        labelText: 'Alasan Penyesuaian (Audit)',
                        hintText: 'Contoh: Restok dari supplier / stok opname',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: AppColors.grey500),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final newStock =
                              int.tryParse(stockController.text.trim()) ??
                                  currentStock;
                          final reason = reasonController.text.trim();
                          final messenger = ScaffoldMessenger.of(context);
                          if (reason.length < 3) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Alasan penyesuaian stok minimal 3 karakter.',
                                ),
                                backgroundColor: AppColors.error,
                              ),
                            );
                            return;
                          }

                          setDialogState(() => isSaving = true);
                          final nav = Navigator.of(ctx);
                          final notifier =
                              ref.read(adminProductListProvider.notifier);

                          final bool success;
                          if (selectedVariant != null &&
                              selectedVariant!.idVariant.isNotEmpty) {
                            success = await notifier.adjustVariantStock(
                              idProduct: product.idProduct,
                              idVariant: selectedVariant!.idVariant,
                              newStock: newStock,
                              expectedStock: selectedVariant!.stock,
                              reason: reason,
                            );
                          } else {
                            success = await notifier.updateStock(
                              product.idProduct,
                              newStock,
                              reason: reason,
                            );
                          }

                          nav.pop();
                          if (success) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Stok "${product.productName}" berhasil diperbarui menjadi $newStock unit.',
                                ),
                                backgroundColor: AppColors.primary,
                              ),
                            );
                          } else {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  notifier.lastErrorMessage ??
                                      'Gagal memperbarui stok.',
                                ),
                                backgroundColor: AppColors.error,
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white,
                          ),
                        )
                      : const Text('Simpan Stok'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showToggleStatusConfirmation(ProductModel product) {
    final willActivate = !product.isAvailable;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              willActivate
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              color: willActivate ? AppColors.success : AppColors.error,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                willActivate ? 'Aktifkan Produk' : 'Nonaktifkan Produk',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          willActivate
              ? 'Aktifkan kembali "${product.productName}" agar tampil di katalog Customer VELOURA?'
              : 'Nonaktifkan "${product.productName}"? Produk akan disembunyikan dari katalog Customer tanpa menghapus foto, varian, atau riwayat transaksi.',
          style: const TextStyle(color: AppColors.darkText, height: 1.4),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppColors.grey500),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final nav = Navigator.of(ctx);
              final messenger = ScaffoldMessenger.of(context);
              final notifier = ref.read(adminProductListProvider.notifier);
              final success = await notifier.toggleProductStatus(
                product.idProduct,
                willActivate,
              );
              nav.pop();
              if (success) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      willActivate
                          ? 'Produk "${product.productName}" berhasil diaktifkan kembali.'
                          : 'Produk "${product.productName}" berhasil dinonaktifkan secara aman.',
                    ),
                    backgroundColor:
                        willActivate ? AppColors.success : AppColors.primary,
                  ),
                );
              } else {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      notifier.lastErrorMessage ??
                          'Gagal mengubah status produk.',
                    ),
                    backgroundColor: AppColors.error,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  willActivate ? AppColors.success : AppColors.error,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(willActivate ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryPill({
    required String label,
    required int count,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: AppColors.grey700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(adminProductListProvider);
    final categoriesAsync = ref.watch(categoriesListProvider);
    final summary = ref.watch(adminInventorySummaryProvider);

    final dynamicCategories = <Map<String, String>>[
      const {'id': 'all', 'name': 'Semua', 'icon': '✨'},
      ...?categoriesAsync.whenOrNull(
        data: (list) => list
            .map(
              (c) => {
                'id': c.idCategory,
                'name': c.categoryName,
                'icon': _emojiForCategory(c.categoryName),
              },
            )
            .toList(growable: false),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Kelola Produk',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.darkText,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Tambah Kategori',
            icon: const Icon(
              Icons.create_new_folder_outlined,
              color: AppColors.primary,
            ),
            onPressed: _showManageCategoriesDialog,
          ),
          IconButton(
            tooltip: 'Tambah Produk Baru',
            icon: const Icon(
              Icons.add_circle,
              color: AppColors.primary,
              size: 28,
            ),
            onPressed: _openAddProduct,
          ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddProduct,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,
        icon: const Icon(Icons.add),
        label: const Text(
          'Tambah Produk',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          // Header Ringkasan Inventori, Pencarian, Kategori, & Status
          Container(
            color: AppColors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              children: [
                // Ringkasan Inventori Nyata (MariaDB)
                Row(
                  children: [
                    _buildSummaryPill(
                      label: 'Produk Aktif',
                      count: summary.activeProducts,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    _buildSummaryPill(
                      label: 'Stok Habis',
                      count: summary.outOfStockProducts,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 8),
                    _buildSummaryPill(
                      label: 'Nonaktif',
                      count: summary.inactiveProducts,
                      color: AppColors.grey700,
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Input Pencarian
                TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Cari nama produk, SKU, atau deskripsi...',
                    hintStyle:
                        const TextStyle(fontSize: 13, color: AppColors.grey500),
                    prefixIcon:
                        const Icon(Icons.search, color: AppColors.primary),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.lightPink.withValues(alpha: 0.4),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Kategori Chips (Dinamis)
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: dynamicCategories.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = dynamicCategories[index];
                      final isSelected = _selectedCategory == cat['id'];
                      return ChoiceChip(
                        label: Text('${cat['icon']} ${cat['name']}'),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                          color:
                              isSelected ? AppColors.white : AppColors.darkText,
                        ),
                        selected: isSelected,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.white,
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.grey300,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        onSelected: (_) => _onCategorySelected(cat['id']!),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),

                // Status Filter Chips (Semua / Aktif / Nonaktif)
                Row(
                  children: [
                    for (final entry in const [
                      ('all', 'Semua Status'),
                      ('active', 'Aktif'),
                      ('inactive', 'Nonaktif'),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(entry.$2),
                          labelStyle: TextStyle(
                            fontSize: 11,
                            fontWeight: _selectedStatus == entry.$1
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: _selectedStatus == entry.$1
                                ? AppColors.white
                                : AppColors.grey700,
                          ),
                          selected: _selectedStatus == entry.$1,
                          selectedColor: AppColors.accent,
                          backgroundColor: AppColors.background,
                          side: BorderSide.none,
                          onSelected: (_) => _onStatusSelected(entry.$1),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Konten Daftar Produk
          Expanded(
            child: productsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
              error: (err, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        size: 48,
                        color: AppColors.error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Gagal memuat produk dari server: $err',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _reloadProducts,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (products) {
                if (products.isEmpty) {
                  return EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: 'Belum ada produk',
                    subtitle: _searchController.text.isNotEmpty
                        ? 'Tidak ada produk yang cocok dengan filter atau pencarian'
                        : 'Tambahkan produk pertama untuk katalog toko VELOURA',
                    buttonText: 'Tambah Produk',
                    onButtonPressed: _openAddProduct,
                  );
                }

                return RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: () async => _reloadProducts(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 84),
                    itemCount: products.length,
                    itemBuilder: (context, index) {
                      final product = products[index];
                      final isInactive = !product.isAvailable;
                      final isOutOfStock = product.effectiveAvailableStock <= 0;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: isInactive
                              ? BorderSide(
                                  color: AppColors.grey300,
                                  width: 1,
                                )
                              : BorderSide.none,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Gambar Produk
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: SizedBox(
                                  width: 90,
                                  height: 90,
                                  child: Stack(
                                    children: [
                                      ProductImageWidget(
                                        imageUrl: product.imageUrl,
                                        category: product.categoryName,
                                        iconSize: 32,
                                        isOutOfStock:
                                            isInactive || isOutOfStock,
                                      ),
                                      if (product.hasDiscount &&
                                          !isInactive &&
                                          !isOutOfStock)
                                        Positioned(
                                          top: 4,
                                          left: 4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.accent,
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '-${product.discountPercentage}%',
                                              style: const TextStyle(
                                                color: AppColors.white,
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (isInactive || isOutOfStock)
                                        Positioned.fill(
                                          child: Container(
                                            color: Colors.black
                                                .withValues(alpha: 0.45),
                                            child: Center(
                                              child: Text(
                                                isInactive
                                                    ? 'NONAKTIF'
                                                    : 'HABIS',
                                                style: const TextStyle(
                                                  color: AppColors.white,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Detail Info Produk
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.lightPink,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            product.categoryName ?? 'Koleksi',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isInactive
                                                ? AppColors.grey300
                                                : AppColors.success
                                                    .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            isInactive ? 'Nonaktif' : 'Aktif',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: isInactive
                                                  ? AppColors.grey700
                                                  : AppColors.success,
                                            ),
                                          ),
                                        ),
                                        if (product.variants.isNotEmpty)
                                          Text(
                                            '${product.variants.length} varian',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: AppColors.grey500,
                                            ),
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      product.productName,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.darkText,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Text(
                                          product.formattedPrice,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        if (product.hasDiscount) ...[
                                          const SizedBox(width: 6),
                                          Text(
                                            product.formattedOriginalPrice ??
                                                '',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: AppColors.grey500,
                                              decoration:
                                                  TextDecoration.lineThrough,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        InkWell(
                                          onTap: () =>
                                              _showAdjustStockDialog(product),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isOutOfStock
                                                  ? AppColors.error
                                                      .withValues(alpha: 0.1)
                                                  : AppColors.success
                                                      .withValues(alpha: 0.1),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: isOutOfStock
                                                    ? AppColors.error
                                                    : AppColors.success,
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.inventory_2,
                                                  size: 12,
                                                  color: isOutOfStock
                                                      ? AppColors.error
                                                      : AppColors.success,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  product.reservedStock > 0
                                                      ? 'Tersedia: ${product.effectiveAvailableStock} (Res: ${product.reservedStock})'
                                                      : 'Stok: ${product.effectiveAvailableStock} unit',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: isOutOfStock
                                                        ? AppColors.error
                                                        : AppColors.success,
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons.edit,
                                                  size: 11,
                                                  color: AppColors.grey500,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const Spacer(),
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          tooltip: 'Edit Produk',
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            color: AppColors.primary,
                                            size: 20,
                                          ),
                                          onPressed: () =>
                                              _openEditProduct(product),
                                        ),
                                        const SizedBox(width: 10),
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          tooltip: isInactive
                                              ? 'Aktifkan Produk'
                                              : 'Nonaktifkan Produk',
                                          icon: Icon(
                                            isInactive
                                                ? Icons.visibility_outlined
                                                : Icons.visibility_off_outlined,
                                            color: isInactive
                                                ? AppColors.success
                                                : AppColors.error,
                                            size: 20,
                                          ),
                                          onPressed: () =>
                                              _showToggleStatusConfirmation(
                                            product,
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
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
