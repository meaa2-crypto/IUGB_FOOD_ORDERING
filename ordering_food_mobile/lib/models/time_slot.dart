class TimeSlot {
  TimeSlot({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.capacity,
  });

  final int id;
  final String startTime;
  final String endTime;
  final int capacity;

  factory TimeSlot.fromJson(Map<String, dynamic> json) {
    return TimeSlot(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) ?? 0 : 0,
      startTime: json['start_time']?.toString() ?? json['startTime']?.toString() ?? '',
      endTime: json['end_time']?.toString() ?? json['endTime']?.toString() ?? '',
      capacity: json['capacity'] != null ? int.tryParse(json['capacity'].toString()) ?? 0 : 0,
    );
  }

  String get label => '$startTime - $endTime';
}
