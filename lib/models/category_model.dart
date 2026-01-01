// File: saudi/models/category_model.dart
class Category {
  final String id;
  final String name;
  final String name_ar;
  final String slug;
  final String image;
  final String? createdAt;
  final String? updatedAt;
  final String? shopId;
  final dynamic shop;

  Category({
    required this.id,
    required this.name,
    required this.slug,
    required this.name_ar,
    required this.image,
    this.createdAt,
    this.updatedAt,
    this.shopId,
    this.shop,
  });

  factory Category.fromJson(Map<String, dynamic>? json) {
    print('Category.fromJson called with json: $json');
    if (json == null) {
      print('Warning: JSON is null, returning default Category');
      return Category(
        id: '',
        name: 'Unknown',
        slug: '',
        image: '',
        createdAt: null,
        updatedAt: null,
        shopId: null,
        shop: null,
        name_ar: '',
      );
    }
    return Category(
      id: json['id']?.toString() ?? '', // Ensure id is a string, handle null
      name: json['name']?.toString() ?? 'Unknown',
      slug: json['slug']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
      shopId: json['shopId']?.toString(),
      shop: json['shop'],
      name_ar: json['name_ar']?.toString() ?? '',
    );
  }
}
