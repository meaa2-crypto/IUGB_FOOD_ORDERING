class MenuItemOption {
  MenuItemOption({
    required this.id,
    required this.menuItemId,
    required this.name,
    required this.priceDelta,
    this.isActive = true,
  });

  final int id;
  final String menuItemId;
  final String name;
  final double priceDelta;
  final bool isActive;

  factory MenuItemOption.fromJson(Map<String, dynamic> json) {
    return MenuItemOption(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) ?? 0 : 0,
      menuItemId: json['menu_item_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      priceDelta: json['price_delta'] != null ? double.tryParse(json['price_delta'].toString()) ?? 0.0 : 0.0,
      isActive: json['is_active'] == true || json['is_active']?.toString() == '1' || json['is_active'] == null,
    );
  }
}
