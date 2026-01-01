class Product {
  final int id;
  final String name;
  final double price;
  final int stock;
  final String? image;
  final int categoryId;
  final String? description;

  Product({
    required this.id,
    required this.name,
    required this.price,
    required this.stock,
    this.image,
    required this.categoryId,
    this.description,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as int,
      name: json['name'] as String,
      price: (json['price'] as num).toDouble(),
      stock: json['stock'] as int,
      image: json['image'] as String?,
      categoryId: json['categoryId'] as int,
      description: json['description'] as String?,
    );
  }
}
