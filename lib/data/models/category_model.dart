class CategoryModel {
  final String idCategory;
  final String categoryName;
  final String iconUrl;
  final String description;

  const CategoryModel({
    required this.idCategory,
    required this.categoryName,
    required this.iconUrl,
    required this.description,
  });

  Map<String, dynamic> toMap() {
    return {
      'id_category': idCategory,
      'category_name': categoryName,
      'icon_url': iconUrl,
      'description': description,
    };
  }

  factory CategoryModel.fromMap(Map<String, dynamic> map) {
    return CategoryModel(
      idCategory: map['id_category'] as String? ?? '',
      categoryName: map['category_name'] as String? ?? '',
      iconUrl: map['icon_url'] as String? ?? '',
      description: map['description'] as String? ?? '',
    );
  }
}

