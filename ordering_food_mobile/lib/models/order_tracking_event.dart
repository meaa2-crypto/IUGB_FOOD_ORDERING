class OrderTrackingEvent {
  OrderTrackingEvent({required this.type, required this.payload});

  final String type;
  final Map<String, dynamic> payload;

  factory OrderTrackingEvent.fromSocket(String type, dynamic data) {
    final payload = (data is Map<String, dynamic>) ? data : <String, dynamic>{};
    return OrderTrackingEvent(type: type, payload: payload);
  }
}
