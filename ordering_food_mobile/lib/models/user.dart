class AppUser {
  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.tickets,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final int tickets;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      tickets: json['tickets'] != null ? int.tryParse(json['tickets'].toString()) ?? 0 : 0,
    );
  }
}
