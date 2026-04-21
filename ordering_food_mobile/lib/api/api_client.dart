import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../services/token_storage.dart';
import '../config/app_config.dart';

class ApiClient {
  ApiClient({required TokenStorage tokenStorage})
    : _tokenStorage = tokenStorage,
      dio = Dio(
        BaseOptions(
          baseUrl: AppConfig.apiBaseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 15),
          sendTimeout: kIsWeb ? null : const Duration(seconds: 15),
          headers: {'Content-Type': 'application/json'},
        ),
      ) {
    final refreshDio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: kIsWeb ? null : const Duration(seconds: 15),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStorage.getAccessToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (e, handler) async {
          final status = e.response?.statusCode;
          final reqOptions = e.requestOptions;

          final alreadyRetried = (reqOptions.extra['__retried'] == true);
          if (status == 401 && !alreadyRetried) {
            try {
              final refreshToken = await _tokenStorage.getRefreshToken();
              if (refreshToken != null && refreshToken.isNotEmpty) {
                final res = await refreshDio.post(
                  '/api/auth/refresh',
                  data: {'refreshToken': refreshToken},
                );
                final data = res.data as Map<String, dynamic>;
                final newAccess = data['token'] as String;
                final newRefresh = data['refreshToken'] as String;

                await _tokenStorage.saveAccessToken(newAccess);
                await _tokenStorage.saveRefreshToken(newRefresh);

                final newOptions = Options(
                  method: reqOptions.method,
                  headers: Map<String, dynamic>.from(reqOptions.headers)
                    ..['Authorization'] = 'Bearer $newAccess',
                  responseType: reqOptions.responseType,
                  contentType: reqOptions.contentType,
                  followRedirects: reqOptions.followRedirects,
                  receiveDataWhenStatusError:
                      reqOptions.receiveDataWhenStatusError,
                  validateStatus: reqOptions.validateStatus,
                  receiveTimeout: reqOptions.receiveTimeout,
                  sendTimeout: reqOptions.sendTimeout,
                  extra: Map<String, dynamic>.from(reqOptions.extra)
                    ..['__retried'] = true,
                );

                final cloneResponse = await dio.request(
                  reqOptions.path,
                  data: reqOptions.data,
                  queryParameters: reqOptions.queryParameters,
                  options: newOptions,
                );
                return handler.resolve(cloneResponse);
              }
            } catch (_) {
              await _tokenStorage.clearTokens();
            }
          }

          if (kDebugMode) {
            debugPrint(
              'API error: type=${e.type} status=${e.response?.statusCode} path=${e.requestOptions.path} message=${e.message} data=${e.response?.data}',
            );
          }
          handler.next(e);
        },
      ),
    );
  }

  final Dio dio;
  final TokenStorage _tokenStorage;
}
