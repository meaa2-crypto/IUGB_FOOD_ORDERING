        import 'package:flutter/foundation.dart';

String _androidEmulatorHost() => '10.0.2.2';
String _realDeviceHost() => '10.227.107.10';

class AppConfig {
  static const int apiPort = 5000;

  static const String _apiHostOverride = String.fromEnvironment('API_HOST');

  static String get _apiHost {
    if (_apiHostOverride.trim().isNotEmpty) {
      return _apiHostOverride.trim();
    }
    if (kIsWeb) {
      return 'localhost';
    }
    // Use real device IP when not on emulator
    if (defaultTargetPlatform == TargetPlatform.android && !kIsWeb) {
      return _realDeviceHost();
    }
    return _androidEmulatorHost();
  }

  static String get apiBaseUrl {
    return 'http://$_apiHost:$apiPort';
  }

  static String get socketUrl => apiBaseUrl;
}
