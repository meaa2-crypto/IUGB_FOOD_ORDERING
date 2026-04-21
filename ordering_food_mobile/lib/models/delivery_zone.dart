class DeliveryZone {
  DeliveryZone({required this.id, required this.name, this.isActive = true});

  final String id;
  final String name;
  final bool isActive;

  factory DeliveryZone.fromJson(Map<String, dynamic> json) {
    final active = json['isActive'] ?? json['is_active'];
    return DeliveryZone(
      id: json['id']?.toString() ?? json['deliveryTypeID']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      isActive: active == true || active == 1 || active == '1',
    );
  }
}
