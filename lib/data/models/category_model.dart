class CategoryModel {
  final String idCategory;
  final String categoryName;
  final String iconUrl;
  final String description;
  final int? productsCount;

  const CategoryModel({
    required this.idCategory,
    required this.categoryName,
    required this.iconUrl,
    required this.description,
    this.productsCount,
  });

  Map<String, dynamic> toMap() {
    return {
      'id_category': idCategory,
      'category_name': categoryName,
      'icon_url': iconUrl,
      'description': description,
      if (productsCount != null) 'products_count': productsCount,
    };
  }

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      idCategory: map['id_category']?.toString() ?? '',
      categoryName: map['category_name']?.toString() ?? '',
      iconUrl: map['icon_url']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      productsCount: (map['products_count'] as num?)?.toInt(),
    );
  }
}
