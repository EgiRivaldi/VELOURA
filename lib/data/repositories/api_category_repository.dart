import '../../core/network/api_client.dart';
import '../models/category_model.dart';
import 'category_repository.dart';

/// Implementasi repository kategori nyata yang terhubung ke Laravel REST API + MariaDB.
/// Tidak melakukan fallback ke data dummy apabila backend tidak tersedia.
class ApiCategoryRepository implements CategoryRepository {
  final ApiClient apiClient;

  ApiCategoryRepository({required this.apiClient});

  @override
  Future<List<CategoryModel>> getCategories() async {
    final response = await apiClient.get('/categories');
    final rawList = response['data'];
    if (rawList is! List) return const [];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(CategoryModel.fromMap)
        .toList(growable: false);
  }

  @override
  Future<CategoryModel?> getCategoryById(String idCategory) async {
    try {
      final response = await apiClient.get('/categories/$idCategory');
      final data = response['data'];
      if (data is Map<String, dynamic>) {
        return CategoryModel.fromMap(data);
      }
      return null;
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  @override
  Future<CategoryModel> createCategory({
    required String categoryName,
    String description = '',
    String iconUrl = '',
  }) async {
    final response = await apiClient.post(
      '/admin/categories',
      body: {
        'category_name': categoryName.trim(),
        'description': description.trim(),
        'icon_url': iconUrl.trim(),
      },
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return CategoryModel.fromMap(data);
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons server saat membuat kategori tidak valid.',
    );
  }

  @override
  Future<CategoryModel> updateCategory({
    required String idCategory,
    required String categoryName,
    String description = '',
    String iconUrl = '',
  }) async {
    final response = await apiClient.put(
      '/admin/categories/$idCategory',
      body: {
        'category_name': categoryName.trim(),
        'description': description.trim(),
        'icon_url': iconUrl.trim(),
      },
    );
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return CategoryModel.fromMap(data);
    }
    throw const ApiException(
      statusCode: 500,
      message: 'Respons server saat memperbarui kategori tidak valid.',
    );
  }

  @override
  Future<void> deleteCategory(String idCategory) async {
    await apiClient.delete('/admin/categories/$idCategory');
  }
}
