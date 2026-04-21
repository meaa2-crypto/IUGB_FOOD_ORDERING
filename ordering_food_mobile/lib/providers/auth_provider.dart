import 'package:flutter/foundation.dart';

import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/socket_service.dart';
import '../services/token_storage.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required TokenStorage tokenStorage,
    required AuthService authService,
    required SocketService socketService,
  }) : _tokenStorage = tokenStorage,
       _authService = authService,
       _socketService = socketService;

  final TokenStorage _tokenStorage;
  final AuthService _authService;
  final SocketService _socketService;

  AppUser? user;
  bool isLoading = false;
  String? error;

  Future<void> init() async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final token = await _tokenStorage.getAccessToken();
      if (token == null || token.isEmpty) {
        user = null;
        return;
      }
      user = await _authService.me();
      if (user != null) {
        await _socketService.connect();
      }
    } catch (e) {
      await _tokenStorage.clearTokens();
      user = null;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login({required String email, required String password}) async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final result = await _authService.login(email: email, password: password);
      user = result.$1;
      await _tokenStorage.saveAccessToken(result.$2);
      await _tokenStorage.saveRefreshToken(result.$3);
      await _socketService.connect();
      isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      error = 'Login failed';
      isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    try {
      final rt = await _tokenStorage.getRefreshToken();
      if (rt != null && rt.isNotEmpty) {
        await _authService.logout(refreshToken: rt);
      }
    } catch (_) {
      // ignore
    }
    await _tokenStorage.clearTokens();
    await _socketService.disconnect();
    user = null;
    notifyListeners();
  }
}
