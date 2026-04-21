import '../config/app_config.dart';

/// Rewrites stored image URLs so they always hit the API host the app uses now.
/// Upload responses often embed `http://<device-ip>:5000/uploads/...` which breaks
/// when you open the admin on another host (e.g. localhost vs LAN IP).
String? resolveMenuImageUrl(String? url) {
  if (url == null) return null;
  final u = url.trim();
  if (u.isEmpty) return null;

  try {
    final uri = Uri.parse(u);
    final path = uri.path.isNotEmpty ? uri.path : u;
    if (!path.startsWith('/uploads/')) return u;

    final query = uri.hasQuery ? '?${uri.query}' : '';
    return '${AppConfig.apiBaseUrl}$path$query';
  } catch (_) {
    return u;
  }
}
