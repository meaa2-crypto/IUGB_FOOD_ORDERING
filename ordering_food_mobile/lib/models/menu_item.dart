class MenuItem {
  MenuItem({
    required this.id,
    required this.code,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.price,
    required this.stock,
    required this.isActive,
    this.imageUrl,
    this.avgRating,
    this.reviewsCount,
  });

  final String id;
  final String code;
  final String name;
  final String categoryId;
  final String categoryName;
  final double price;
  final int stock;
  final bool isActive;
  final String? imageUrl;
  final double? avgRating;
  final int? reviewsCount;

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      categoryName: json['category_name']?.toString() ?? '',
      price: json['price'] != null ? double.tryParse(json['price'].toString()) ?? 0.0 : 0.0,
      stock: json['stock'] != null ? int.tryParse(json['stock'].toString()) ?? 0 : 0,
      isActive: json['is_active'] == true || json['is_active']?.toString() == '1' || json['is_active'] == null,
      imageUrl: json['image_url']?.toString(),
      avgRating: json['avg_rating'] != null ? double.tryParse(json['avg_rating'].toString()) : null,
      reviewsCount: json['reviews_count'] != null ? int.tryParse(json['reviews_count'].toString()) : null,
    );
  }
}
