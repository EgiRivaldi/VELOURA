import 'package:flutter/foundation.dart';
import '../models/category_model.dart';

abstract class CategoryRepository {
  Future<List<CategoryModel>> getCategories();
  Future<CategoryModel?> getCategoryById(String idCategory);
  Future<CategoryModel> createCategory({
    required String categoryName,
    String description = '',
    String iconUrl = '',
  });
  Future<CategoryModel> updateCategory({
    required String idCategory,
    required String categoryName,
    String description = '',
    String iconUrl = '',
  });
  Future<void> deleteCategory(String idCategory);
}

/// Fixture kategori khusus untuk automated tests / pengujian terisolasi.
/// Mode operasional menggunakan [ApiCategoryRepository] terhadap backend Laravel.
@visibleForTesting
class MockCategoryRepository implements CategoryRepository {
  final List<CategoryModel> _categories = [
    const CategoryModel(
      idCategory: 'cat_tas',
      categoryName: 'Tas',
      iconUrl: 'bag',
      description:
          'Koleksi tas wanita elegan, shoulder bag, tote bag, dan sling bag modis.',
    ),
    const CategoryModel(
      idCategory: 'cat_sepatu',
      categoryName: 'Sepatu',
      iconUrl: 'shoes',
      description:
          'Heels pesta, loafers kasual, sneakers, dan flat shoes nyaman untuk aktivitas sehari-hari.',
    ),
    const CategoryModel(
      idCategory: 'cat_sandal',
      categoryName: 'Sandal',
      iconUrl: 'sandals',
      description: 'Sandal tali kasual, mules cantik, dan sandal platform trendi.',
    ),
    const CategoryModel(
      idCategory: 'cat_dompet',
      categoryName: 'Dompet',
      iconUrl: 'wallet',
      description:
          'Dompet panjang mewah, card holder praktis, dan dompet lipat minimalis.',
    ),
  ];

  @override
  Future<List<CategoryModel>> getCategories() async {
    return List<CategoryModel>.unmodifiable(_categories);
  }

  @override
  Future<CategoryModel?> getCategoryById(String idCategory) async {
    try {
      return _categories.firstWhere((c) => c.idCategory == idCategory);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<CategoryModel> createCategory({
    required String categoryName,
    String description = '',
    String iconUrl = '',
  }) async {
    final created = CategoryModel(
      idCategory: 'cat_${DateTime.now().millisecondsSinceEpoch}',
      categoryName: categoryName,
      iconUrl: iconUrl,
      description: description,
    );
    _categories.add(created);
    return created;
  }

  @override
  Future<CategoryModel> updateCategory({
    required String idCategory,
    required String categoryName,
    String description = '',
    String iconUrl = '',
  }) async {
    final idx = _categories.indexWhere((c) => c.idCategory == idCategory);
    final updated = CategoryModel(
      idCategory: idCategory,
      categoryName: categoryName,
      iconUrl: iconUrl,
      description: description,
    );
    if (idx != -1) {
      _categories[idx] = updated;
    }
    return updated;
  }

  @override
  Future<void> deleteCategory(String idCategory) async {
    _categories.removeWhere((c) => c.idCategory == idCategory);
  }
}
