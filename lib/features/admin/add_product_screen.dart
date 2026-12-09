import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/device_image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/product_image_widget.dart';
import '../../data/models/category_model.dart';
import '../../data/models/product_model.dart';
import '../../data/models/product_variant_model.dart';
import '../customer/providers/product_provider.dart';
import 'providers/admin_product_provider.dart';

class _EditableVariantRow {
  String idVariant;
  final TextEditingController colorController;
  final TextEditingController sizeController;
  final TextEditingController skuController;
  final TextEditingController stockController;
  int reservedStock;
  bool isActive;

  _EditableVariantRow({
    this.idVariant = '',
    String color = 'Hitam',
    String size = 'One Size',
    String sku = '',
    int stock = 5,
    this.reservedStock = 0,
    this.isActive = true,
  })  : colorController = TextEditingController(text: color),
        sizeController = TextEditingController(text: size),
        skuController = TextEditingController(text: sku),
        stockController = TextEditingController(text: stock.toString());

  void dispose() {
    colorController.dispose();
    sizeController.dispose();
    skuController.dispose();
    stockController.dispose();
  }
}

class AddProductScreen extends ConsumerStatefulWidget {
  final String? productId;

  const AddProductScreen({super.key, this.productId});

  bool get isEditMode => productId != null && productId!.isNotEmpty;

  @override
  ConsumerState<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends ConsumerState<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _originalPriceController = TextEditingController();
  final _descController = TextEditingController();

  final List<_EditableVariantRow> _variantRows = [];

  String? _selectedCategoryId;
  String _selectedCategoryName = '';
  String _uploadedImageUrl = '';
  Uint8List? _localPreviewBytes;
  bool _isAvailable = true;
  bool _isLoading = false;
  bool _isUploadingImage = false;
  bool _isInitialFetching = false;
  String? _loadError;

  final List<String> _quickColors = const [
    'Hitam',
    'Pink Nude',
    'Krem',
    'Cokelat',
    'Putih',
    'Maroon',
    'Moka',
  ];

  final List<String> _shoeSizes = const ['36', '37', '38', '39', '40', '41'];

  @override
  void initState() {
    super.initState();
    if (widget.isEditMode) {
      _loadExistingProduct();
    } else {
      _variantRows.add(
        _EditableVariantRow(color: 'Hitam', size: 'One Size', stock: 10),
      );
    }
  }

  Future<void> _loadExistingProduct() async {
    setState(() {
      _isInitialFetching = true;
      _loadError = null;
    });

    try {
      final repo = ref.read(productRepositoryProvider);
      final product = await repo.getAdminProductById(widget.productId!);
      if (!mounted) return;

      if (product == null) {
        setState(() {
          _isInitialFetching = false;
          _loadError = 'Produk tidak ditemukan di server.';
        });
        return;
      }

      _nameController.text = product.productName;
      _priceController.text = product.price.toString();
      _originalPriceController.text = product.originalPrice?.toString() ?? '';
      _descController.text = product.description;
      _selectedCategoryId = product.idCategory;
      _selectedCategoryName = product.categoryName ?? '';
      _uploadedImageUrl = product.imageUrl;
      _isAvailable = product.isAvailable;

      for (final row in _variantRows) {
        row.dispose();
      }
      _variantRows.clear();

      if (product.variants.isNotEmpty) {
        for (final v in product.variants) {
          _variantRows.add(
            _EditableVariantRow(
              idVariant: v.idVariant,
              color: v.color,
              size: v.size,
              sku: v.sku,
              stock: v.stock,
              reservedStock: v.reservedStock,
              isActive: v.isActive,
            ),
          );
        }
      } else {
        _variantRows.add(
          _EditableVariantRow(
            color: product.colorList.first,
            size: product.sizeList.first,
            stock: product.stock,
          ),
        );
      }

      setState(() => _isInitialFetching = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitialFetching = false;
        _loadError = 'Gagal memuat detail produk: $e';
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _originalPriceController.dispose();
    _descController.dispose();
    for (final row in _variantRows) {
      row.dispose();
    }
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

  bool get _isFootwearCategory {
    final lower = _selectedCategoryName.toLowerCase();
    return lower.contains('sepatu') || lower.contains('sandal');
  }

  void _onCategoryChanged(CategoryModel cat) {
    setState(() {
      _selectedCategoryId = cat.idCategory;
      _selectedCategoryName = cat.categoryName;
      if (!widget.isEditMode && _variantRows.length == 1) {
        final lower = cat.categoryName.toLowerCase();
        if (lower.contains('sepatu') || lower.contains('sandal')) {
          if (_variantRows.first.sizeController.text.trim() == 'One Size') {
            _variantRows.first.sizeController.text = '38';
          }
        } else {
          if (_shoeSizes.contains(_variantRows.first.sizeController.text.trim())) {
            _variantRows.first.sizeController.text = 'One Size';
          }
        }
      }
    });
  }

  void _addVariantRow({String? color, String? size}) {
    setState(() {
      _variantRows.add(
        _EditableVariantRow(
          color: color ?? 'Pink Nude',
          size: size ?? (_isFootwearCategory ? '38' : 'One Size'),
          stock: 5,
        ),
      );
    });
  }

  void _removeVariantRow(int index) {
    if (_variantRows.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Produk minimal harus memiliki 1 varian.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final target = _variantRows[index];
    if (target.reservedStock > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Varian ${target.colorController.text}/${target.sizeController.text} masih memiliki ${target.reservedStock} stok reservasi aktif dan tidak dapat dihapus.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() {
      final removed = _variantRows.removeAt(index);
      removed.dispose();
    });
  }

  Future<void> _pickAndUploadImage() async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await DeviceImagePicker.pickImageFile(fromCamera: false);
    if (!mounted || picked == null) return;

    setState(() {
      _isUploadingImage = true;
      _localPreviewBytes = picked.bytes;
    });

    final uploaded = await ref
        .read(adminProductListProvider.notifier)
        .uploadProductImage(bytes: picked.bytes, filename: picked.filename);

    if (!mounted) return;
    setState(() => _isUploadingImage = false);

    if (uploaded != null) {
      setState(() {
        _uploadedImageUrl = uploaded.imageUrl.isNotEmpty
            ? uploaded.imageUrl
            : uploaded.path;
      });
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Foto produk berhasil diunggah ke server VELOURA.'),
          backgroundColor: AppColors.primary,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      final errMsg = ref.read(adminProductListProvider.notifier).lastErrorMessage ??
          'Gagal mengunggah foto produk. Pastikan file berformat JPG, PNG, atau WebP (maks. 5 MB).';
      setState(() => _localPreviewBytes = null);
      messenger.showSnackBar(
        SnackBar(
          content: Text(errMsg),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCategoryId == null || _selectedCategoryId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan pilih kategori produk terlebih dahulu.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final price =
        int.tryParse(_priceController.text.replaceAll(RegExp(r'[^0-9]'), '')) ??
            -1;
    if (price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harga jual harus berupa bilangan bulat non-negatif.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final origPriceText =
        _originalPriceController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final originalPrice =
        origPriceText.isNotEmpty ? int.tryParse(origPriceText) : null;
    if (originalPrice != null && originalPrice <= price) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Harga coret (sebelum diskon) harus lebih tinggi dari harga jual.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    // Validasi varian & deteksi duplikasi di sisi klien sebelum kirim ke server
    final variants = <ProductVariantModel>[];
    final seenPairs = <String>{};
    for (int i = 0; i < _variantRows.length; i++) {
      final row = _variantRows[i];
      final color = row.colorController.text.trim();
      final size = row.sizeController.text.trim();
      final sku = row.skuController.text.trim();
      final stock = int.tryParse(row.stockController.text.trim()) ?? -1;

      if (color.isEmpty || size.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Warna dan ukuran pada Varian #${i + 1} wajib diisi.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      if (stock < 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Stok Varian #${i + 1} tidak boleh negatif.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      if (stock < row.reservedStock) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Stok Varian $color / $size tidak boleh lebih kecil dari reservasi aktif (${row.reservedStock}).',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }

      final key = '${color.toLowerCase()}|${size.toLowerCase()}';
      if (seenPairs.contains(key)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Kombinasi warna "$color" dan ukuran "$size" duplikat.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
      seenPairs.add(key);

      variants.add(
        ProductVariantModel(
          idVariant: row.idVariant,
          idProduct: widget.productId ?? '',
          sku: sku,
          size: size,
          color: color,
          stock: stock,
          reservedStock: row.reservedStock,
          isActive: row.isActive,
        ),
      );
    }

    final totalStock = variants
        .where((v) => v.isActive)
        .fold<int>(0, (sum, v) => sum + v.stock);
    final sizesCsv = variants.map((v) => v.size).toSet().join(', ');
    final colorsCsv = variants.map((v) => v.color).toSet().join(', ');

    final payload = ProductModel(
      idProduct: widget.productId ?? '',
      idCategory: _selectedCategoryId!,
      categoryName: _selectedCategoryName,
      productName: _nameController.text.trim(),
      price: price,
      originalPrice: originalPrice,
      stock: totalStock,
      sizes: sizesCsv,
      colors: colorsCsv,
      description: _descController.text.trim(),
      imageUrl: _uploadedImageUrl,
      isAvailable: _isAvailable,
      updatedAt: DateTime.now(),
      variants: variants,
    );

    setState(() => _isLoading = true);

    final notifier = ref.read(adminProductListProvider.notifier);
    final success = widget.isEditMode
        ? await notifier.updateProduct(payload)
        : await notifier.addProduct(payload);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: AppColors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.isEditMode
                      ? 'Produk "${payload.productName}" berhasil diperbarui.'
                      : 'Produk "${payload.productName}" berhasil disimpan ke database.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context, true);
    } else {
      final errMsg = notifier.lastErrorMessage ??
          'Gagal menyimpan produk ke server. Periksa input atau koneksi backend.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errMsg),
          backgroundColor: AppColors.error,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Widget _buildImagePreview() {
    if (_localPreviewBytes != null) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(
              _localPreviewBytes!,
              width: double.infinity,
              height: 190,
              fit: BoxFit.cover,
            ),
          ),
          if (_isUploadingImage)
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.white),
                      SizedBox(height: 8),
                      Text(
                        'Mengunggah foto ke server...',
                        style: TextStyle(color: AppColors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }

    if (_uploadedImageUrl.isNotEmpty) {
      return SizedBox(
        width: double.infinity,
        height: 190,
        child: ProductImageWidget(
          imageUrl: _uploadedImageUrl,
          category: _selectedCategoryName,
          iconSize: 48,
          borderRadius: BorderRadius.circular(16),
        ),
      );
    }

    return Container(
      width: double.infinity,
      height: 160,
      decoration: BoxDecoration(
        color: AppColors.lightPink,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: AppColors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.add_photo_alternate_outlined,
              size: 36,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Pilih foto produk untuk diunggah ke server',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.primary,
            ),
          ),
          const Text(
            'Format: JPEG, PNG, WebP (Maks. 5 MB)',
            style: TextStyle(fontSize: 11, color: AppColors.grey500),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditMode ? 'Edit Produk' : 'Tambah Produk Baru'),
        centerTitle: true,
      ),
      body: _isInitialFetching
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: AppColors.error,
                          size: 48,
                        ),
                        const SizedBox(height: 12),
                        Text(_loadError!, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        ElevatedButton(
                          onPressed: _loadExistingProduct,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Foto Produk (Real Multipart Upload ke Laravel)
                        _buildSectionHeader('1. Foto Produk'),
                        _buildImagePreview(),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _isUploadingImage
                                    ? null
                                    : _pickAndUploadImage,
                                icon: const Icon(Icons.file_upload_outlined),
                                label: Text(
                                  _isUploadingImage
                                      ? 'Mengunggah...'
                                      : (_uploadedImageUrl.isNotEmpty
                                          ? 'Ganti Foto Produk'
                                          : 'Unggah Foto dari Perangkat'),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  side: const BorderSide(
                                      color: AppColors.primary),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ),
                            if (_uploadedImageUrl.isNotEmpty ||
                                _localPreviewBytes != null) ...[
                              const SizedBox(width: 8),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: AppColors.error,
                                ),
                                tooltip: 'Kosongkan Foto',
                                onPressed: _isUploadingImage
                                    ? null
                                    : () => setState(() {
                                          _uploadedImageUrl = '';
                                          _localPreviewBytes = null;
                                        }),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 20),

                        // 2. Kategori Produk (Dinamis dari MariaDB)
                        _buildSectionHeader('2. Kategori Produk'),
                        categoriesAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                          error: (err, _) => Column(
                            children: [
                              Text(
                                'Gagal memuat kategori dari server: $err',
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontSize: 12,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    ref.invalidate(categoriesListProvider),
                                icon: const Icon(Icons.refresh, size: 16),
                                label: const Text('Muat Ulang Kategori'),
                              ),
                            ],
                          ),
                          data: (categories) {
                            if (categories.isEmpty) {
                              return const Text(
                                'Belum ada kategori di database.',
                                style: TextStyle(color: AppColors.error),
                              );
                            }
                            if (_selectedCategoryId == null) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && _selectedCategoryId == null) {
                                  _onCategoryChanged(categories.first);
                                }
                              });
                            }
                            return Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: categories.map((cat) {
                                final isSelected =
                                    _selectedCategoryId == cat.idCategory;
                                return InkWell(
                                  onTap: () => _onCategoryChanged(cat),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    width: 84,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                      horizontal: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.lightPink,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.primary
                                            : AppColors.secondary
                                                .withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          _emojiForCategory(cat.categoryName),
                                          style: const TextStyle(fontSize: 20),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          cat.categoryName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: isSelected
                                                ? AppColors.white
                                                : AppColors.darkText,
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
                        const SizedBox(height: 20),

                        // 3. Informasi Dasar
                        _buildSectionHeader('3. Informasi Dasar'),
                        AppTextField(
                          controller: _nameController,
                          labelText: 'Nama Produk',
                          hintText: 'Contoh: Claire Shoulder Bag Premium',
                          prefixIcon: Icons.shopping_bag_outlined,
                          validator: (val) {
                            if (val == null || val.trim().length < 2) {
                              return 'Nama produk minimal 2 karakter';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: _priceController,
                                labelText: 'Harga Jual (Rp)',
                                hintText: '249000',
                                keyboardType: TextInputType.number,
                                prefixIcon: Icons.payments_outlined,
                                validator: (val) {
                                  if (val == null || val.trim().isEmpty) {
                                    return 'Harga jual wajib diisi';
                                  }
                                  final parsed = int.tryParse(
                                    val.replaceAll(RegExp(r'[^0-9]'), ''),
                                  );
                                  if (parsed == null || parsed < 0) {
                                    return 'Harga tidak valid';
                                  }
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AppTextField(
                                controller: _originalPriceController,
                                labelText: 'Harga Coret (Opsional)',
                                hintText: '320000',
                                keyboardType: TextInputType.number,
                                prefixIcon: Icons.local_offer_outlined,
                                helperText: 'Harus > harga jual jika diisi',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // 4. Varian & Stok Fisik (tersimpan di tabel product_variants)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildSectionHeader('4. Varian & Stok Fisik'),
                            TextButton.icon(
                              onPressed: () => _addVariantRow(),
                              icon: const Icon(Icons.add_circle_outline,
                                  size: 18),
                              label: const Text('Tambah Varian'),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: _quickColors.map((color) {
                            return ActionChip(
                              label: Text(
                                '+ Varian $color',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.primary,
                                ),
                              ),
                              backgroundColor: AppColors.lightPink,
                              side: BorderSide.none,
                              onPressed: () => _addVariantRow(color: color),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 10),
                        ...List.generate(_variantRows.length, (index) {
                          final row = _variantRows[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(
                                color: AppColors.grey300.withValues(alpha: 0.7),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        'Varian #${index + 1}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                          color: AppColors.darkText,
                                        ),
                                      ),
                                      if (row.reservedStock > 0) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.lightPink,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            'Reservasi: ${row.reservedStock}',
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: AppColors.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                      const Spacer(),
                                      IconButton(
                                        tooltip: 'Hapus Varian',
                                        icon: const Icon(
                                          Icons.close,
                                          size: 18,
                                          color: AppColors.error,
                                        ),
                                        onPressed: () =>
                                            _removeVariantRow(index),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextFormField(
                                          controller: row.colorController,
                                          decoration: const InputDecoration(
                                            labelText: 'Warna',
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextFormField(
                                          controller: row.sizeController,
                                          decoration: InputDecoration(
                                            labelText: 'Ukuran',
                                            hintText: _isFootwearCategory
                                                ? '38'
                                                : 'One Size',
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        flex: 2,
                                        child: TextFormField(
                                          controller: row.skuController,
                                          decoration: const InputDecoration(
                                            labelText: 'SKU (Opsional)',
                                            hintText: 'Otomatis jika kosong',
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextFormField(
                                          controller: row.stockController,
                                          keyboardType: TextInputType.number,
                                          decoration: const InputDecoration(
                                            labelText: 'Stok Fisik',
                                            isDense: true,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 16),

                        // 5. Deskripsi Produk
                        _buildSectionHeader('5. Deskripsi Produk'),
                        AppTextField(
                          controller: _descController,
                          labelText: 'Deskripsi & Spesifikasi Produk',
                          hintText:
                              'Jelaskan bahan material, dimensi, dan detail produk untuk pelanggan...',
                          maxLines: 4,
                          prefixIcon: Icons.description_outlined,
                        ),
                        const SizedBox(height: 20),

                        // 6. Visibilitas di Katalog
                        _buildSectionHeader('6. Visibilitas di Katalog'),
                        Card(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: AppColors.grey300.withValues(alpha: 0.5),
                            ),
                          ),
                          child: SwitchListTile(
                            secondary: Icon(
                              _isAvailable
                                  ? Icons.check_circle_outline
                                  : Icons.visibility_off_outlined,
                              color: _isAvailable
                                  ? AppColors.success
                                  : AppColors.grey500,
                            ),
                            title: const Text('Status Produk Aktif'),
                            subtitle: Text(
                              _isAvailable
                                  ? 'Tampil pada katalog Customer VELOURA'
                                  : 'Disembunyikan dari katalog Customer (data tetap aman)',
                            ),
                            value: _isAvailable,
                            onChanged: (val) =>
                                setState(() => _isAvailable = val),
                          ),
                        ),
                        const SizedBox(height: 28),
                        PrimaryButton(
                          text: widget.isEditMode
                              ? 'Simpan Perubahan Produk'
                              : 'Simpan & Publikasikan Produk',
                          icon: widget.isEditMode
                              ? Icons.save_outlined
                              : Icons.publish_outlined,
                          isLoading: _isLoading,
                          onPressed: _isUploadingImage ? null : _handleSave,
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: AppColors.darkText,
        ),
      ),
    );
  }
}
