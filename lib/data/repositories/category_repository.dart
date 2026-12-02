import '../models/category_model.dart';

abstract class CategoryRepository {
  Future<List<CategoryModel>> getCategories();
  Future<CategoryModel?> getCategoryById(String idCategory);
}

class MockCategoryRepository implements CategoryRepository {
  final List<CategoryModel> _categories = const [
    CategoryModel(
      idCategory: 'cat_tas',
      categoryName: 'Tas',
      iconUrl: 'bag',
      description: 'Koleksi tas wanita elegan, shoulder bag, tote bag, dan sling bag modis.',
    ),
    CategoryModel(
      idCategory: 'cat_sepatu',
      categoryName: 'Sepatu',
      iconUrl: 'shoes',
      description: 'Heels pesta, loafers kasual, sneakers, dan flat shoes nyaman untuk aktivitas sehari-hari.',
    ),
    CategoryModel(
      idCategory: 'cat_sandal',
      categoryName: 'Sandal',
      iconUrl: 'sandals',
      description: 'Sandal tali kasual, mules cantik, dan sandal platform trendi.',
    ),
    CategoryModel(
      idCategory: 'cat_dompet',
      categoryName: 'Dompet',
      iconUrl: 'wallet',
      description: 'Dompet panjang mewah, card holder praktis, dan dompet lipat minimalis.',
    ),
  ];

  @override
  Future<List<CategoryModel>> getCategories() async {
    return _categories;
  }

  @override
  Future<CategoryModel?> getCategoryById(String idCategory) async {
    try {
      return _categories.firstWhere((c) => c.idCategory == idCategory);
    } catch (_) {
      return null;
    }
  }
}

