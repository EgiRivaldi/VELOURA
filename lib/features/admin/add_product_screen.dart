import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/device_image_picker.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../data/models/product_model.dart';
import 'providers/admin_product_provider.dart';

class AddProductScreen extends ConsumerStatefulWidget {
  const AddProductScreen({super.key});

  @override
  ConsumerState<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends ConsumerState<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _originalPriceController = TextEditingController();
  final _stockController = TextEditingController(text: '10');
  final _colorsController = TextEditingController(text: 'Hitam, Pink Salem, Krem');
  final _sizesController = TextEditingController(text: 'One Size');
  final _descController = TextEditingController();

  String _selectedCategoryId = 'cat_tas';
  String _selectedCategoryName = 'Tas';
  String? _pickedImageBase64;
  bool _isPopular = true;
  bool _isAvailable = true;
  bool _isLoading = false;

  final List<Map<String, String>> _categories = const [
    {'id': 'cat_tas', 'name': 'Tas', 'icon': '👜'},
    {'id': 'cat_sepatu', 'name': 'Sepatu', 'icon': '👠'},
    {'id': 'cat_sandal', 'name': 'Sandal', 'icon': '👡'},
    {'id': 'cat_dompet', 'name': 'Dompet', 'icon': '👛'},
  ];

  final List<String> _quickColors = const [
    'Hitam',
    'Pink',
    'Salem',
    'Krem',
    'Cokelat',
    'Putih',
    'Maroon',
    'Mocca',
  ];

  final List<String> _shoeSizes = const ['36', '37', '38', '39', '40', '41'];
  final Set<String> _selectedShoeSizes = {'37', '38', '39', '40'};

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _originalPriceController.dispose();
    _stockController.dispose();
    _colorsController.dispose();
    _sizesController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _onCategoryChanged(String id, String name) {
    setState(() {
      _selectedCategoryId = id;
      _selectedCategoryName = name;
      if (id == 'cat_tas' || id == 'cat_dompet') {
        _sizesController.text = 'One Size';
      } else {
        _sizesController.text = _selectedShoeSizes.join(', ');
      }
    });
  }

  void _toggleShoeSize(String size) {
    setState(() {
      if (_selectedShoeSizes.contains(size)) {
        if (_selectedShoeSizes.length > 1) {
          _selectedShoeSizes.remove(size);
        }
      } else {
        _selectedShoeSizes.add(size);
      }
      final sorted = _selectedShoeSizes.toList()..sort();
      _sizesController.text = sorted.join(', ');
    });
  }

  void _addQuickColor(String color) {
    final current = _colorsController.text.trim();
    if (current.isEmpty) {
      _colorsController.text = color;
    } else {
      final list = current.split(',').map((c) => c.trim()).toList();
      if (!list.contains(color)) {
        list.add(color);
        _colorsController.text = list.join(', ');
      }
    }
  }

  Future<void> _pickImage() async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await DeviceImagePicker.pickImage(fromCamera: false);
    if (!mounted) return;
    if (picked != null && picked.isNotEmpty) {
      setState(() {
        _pickedImageBase64 = picked;
      });
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Foto produk dari perangkat berhasil dipilih!'),
          backgroundColor: AppColors.primary,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    final price = int.tryParse(_priceController.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Harga jual harus lebih besar dari Rp 0'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final stock = int.tryParse(_stockController.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final origPriceText = _originalPriceController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final originalPrice = origPriceText.isNotEmpty ? int.tryParse(origPriceText) : null;

    setState(() => _isLoading = true);
    await Future.delayed(const Duration(milliseconds: 500));

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final defaultPlaceholder = _selectedCategoryId == 'cat_tas'
        ? 'assets/images/placeholder_bag.png'
        : _selectedCategoryId == 'cat_sepatu'
            ? 'assets/images/placeholder_shoes.png'
            : _selectedCategoryId == 'cat_sandal'
                ? 'assets/images/placeholder_sandals.png'
                : 'assets/images/placeholder_wallet.png';

    final newProduct = ProductModel(
      idProduct: 'prd_${_selectedCategoryId}_$timestamp',
      idCategory: _selectedCategoryId,
      categoryName: _selectedCategoryName,
      productName: _nameController.text.trim(),
      price: price,
      originalPrice: originalPrice,
      stock: stock,
      sizes: _sizesController.text.trim().isEmpty ? 'One Size' : _sizesController.text.trim(),
      colors: _colorsController.text.trim().isEmpty ? 'Default' : _colorsController.text.trim(),
      description: _descController.text.trim().isEmpty
          ? 'Koleksi fashion wanita berkualitas premium di toko VELOURA.'
          : _descController.text.trim(),
      imageUrl: _pickedImageBase64 ?? defaultPlaceholder,
      isAvailable: _isAvailable && stock > 0,
      updatedAt: DateTime.now(),
      rating: 4.9,
      reviewCount: 0,
      isPopular: _isPopular,
    );

    final success = await ref.read(adminProductListProvider.notifier).addProduct(newProduct);

    if (mounted) {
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
                    'Produk "${newProduct.productName}" berhasil ditambahkan!',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menambahkan produk. Silakan coba lagi.'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Widget _buildImagePreview() {
    if (_pickedImageBase64 != null) {
      try {
        final content = _pickedImageBase64!.contains('base64,')
            ? _pickedImageBase64!.split('base64,').last
            : _pickedImageBase64!;
        final bytes = base64Decode(content.trim());
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.memory(
            bytes,
            width: double.infinity,
            height: 180,
            fit: BoxFit.cover,
          ),
        );
      } catch (_) {}
    }

    // Default Banner Visual
    return Container(
      width: double.infinity,
      height: 160,
      decoration: BoxDecoration(
        color: AppColors.lightPink,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.3),
          style: BorderStyle.solid,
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
            'Klik tombol di bawah untuk memilih foto produk',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.primary,
            ),
          ),
          Text(
            'Format: JPG, PNG, WEBP dari perangkat Anda',
            style: TextStyle(fontSize: 11, color: AppColors.grey500),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isShoeCategory =
        _selectedCategoryId == 'cat_sepatu' || _selectedCategoryId == 'cat_sandal';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tambah Produk Baru'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Bagian Foto Produk
              _buildSectionHeader('1. Foto Produk'),
              _buildImagePreview(),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.file_upload_outlined),
                      label: const Text('Pilih dari Perangkat'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  if (_pickedImageBase64 != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: AppColors.error),
                      tooltip: 'Hapus Foto',
                      onPressed: () => setState(() => _pickedImageBase64 = null),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 20),

              // 2. Kategori Produk
              _buildSectionHeader('2. Kategori Produk'),
              Row(
                children: _categories.map((cat) {
                  final isSelected = _selectedCategoryId == cat['id'];
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        onTap: () => _onCategoryChanged(cat['id']!, cat['name']!),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected ? AppColors.primary : AppColors.lightPink,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.secondary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(cat['icon']!, style: const TextStyle(fontSize: 20)),
                              const SizedBox(height: 4),
                              Text(
                                cat['name']!,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected ? AppColors.white : AppColors.darkText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // 3. Nama Produk
              _buildSectionHeader('3. Informasi Dasar'),
              AppTextField(
                controller: _nameController,
                labelText: 'Nama Produk',
                hintText: 'Contoh: Claire Shoulder Bag Premium',
                prefixIcon: Icons.shopping_bag_outlined,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Nama produk wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),

              // 4. Harga Jual & Harga Coret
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
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppTextField(
                      controller: _originalPriceController,
                      labelText: 'Harga Coret/Promo (Rp)',
                      hintText: '320000',
                      keyboardType: TextInputType.number,
                      prefixIcon: Icons.local_offer_outlined,
                      helperText: 'Opsional: untuk diskon %',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 5. Stok Fisik
              AppTextField(
                controller: _stockController,
                labelText: 'Jumlah Stok Fisik di Toko',
                hintText: '10',
                keyboardType: TextInputType.number,
                prefixIcon: Icons.inventory_outlined,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Stok wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // 6. Varian Warna
              _buildSectionHeader('4. Varian Warna'),
              AppTextField(
                controller: _colorsController,
                labelText: 'Pilihan Warna (Pisahkan dengan koma)',
                hintText: 'Hitam, Pink Salem, Krem',
                prefixIcon: Icons.palette_outlined,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Minimal sertakan 1 pilihan warna';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: _quickColors.map((color) {
                  return ActionChip(
                    label: Text(
                      '+ $color',
                      style: const TextStyle(fontSize: 11, color: AppColors.primary),
                    ),
                    backgroundColor: AppColors.lightPink,
                    side: BorderSide.none,
                    onPressed: () => _addQuickColor(color),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),

              // 7. Pilihan Ukuran
              _buildSectionHeader('5. Pilihan Ukuran'),
              if (isShoeCategory) ...[
                const Text(
                  'Pilih ukuran sepatu/sandal yang tersedia:',
                  style: TextStyle(fontSize: 12, color: AppColors.grey700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: _shoeSizes.map((size) {
                    final isSelected = _selectedShoeSizes.contains(size);
                    return FilterChip(
                      label: Text(size),
                      selected: isSelected,
                      selectedColor: AppColors.primary,
                      checkmarkColor: AppColors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? AppColors.white : AppColors.darkText,
                        fontWeight: FontWeight.bold,
                      ),
                      onSelected: (_) => _toggleShoeSize(size),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
              ],
              AppTextField(
                controller: _sizesController,
                labelText: 'Ukuran yang Diterapkan',
                hintText: 'One Size atau 36, 37, 38, 39',
                prefixIcon: Icons.straighten_outlined,
              ),
              const SizedBox(height: 20),

              // 8. Deskripsi Produk
              _buildSectionHeader('6. Deskripsi Produk'),
              AppTextField(
                controller: _descController,
                labelText: 'Deskripsi & Spesifikasi Produk',
                hintText:
                    'Jelaskan bahan material, ukuran dimensi, kompartemen, dan detail produk untuk pelanggan...',
                maxLines: 4,
                prefixIcon: Icons.description_outlined,
              ),
              const SizedBox(height: 20),

              // 9. Status & Rekomendasi
              _buildSectionHeader('7. Visibilitas di Toko'),
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppColors.grey300.withValues(alpha: 0.5)),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.star_outline, color: AppColors.primary),
                      title: const Text('Rekomendasi di Beranda Customer'),
                      subtitle: const Text('Tampilkan di seksi "Rekomendasi Pilihan"'),
                      value: _isPopular,
                      onChanged: (val) => setState(() => _isPopular = val),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(Icons.check_circle_outline, color: AppColors.success),
                      title: const Text('Status Produk Aktif'),
                      subtitle: const Text('Dapat langsung dilihat dan dipesan oleh pelanggan'),
                      value: _isAvailable,
                      onChanged: (val) => setState(() => _isAvailable = val),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),
              PrimaryButton(
                text: 'Simpan & Publikasikan Produk',
                icon: Icons.publish_outlined,
                isLoading: _isLoading,
                onPressed: _handleSave,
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

