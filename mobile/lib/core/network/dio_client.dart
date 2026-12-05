import 'package:dio/dio.dart';

import '../constants/api_constants.dart';
import '../storage/local_storage.dart';
import 'api_exception.dart';

class DioClient {
  final Dio dio;
  final LocalStorageService _storage;
  final void Function()? onSubscriptionExpired;
  final Future<void> Function()? onSessionInvalidated;

  bool _isRefreshing = false;

  DioClient({
    required LocalStorageService storage,
    this.onSubscriptionExpired,
    this.onSessionInvalidated,
  })  : _storage = storage,
        dio = Dio(
          BaseOptions(
            baseUrl: storage.apiBaseUrl ?? ApiConstants.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 20),
            headers: {'Content-Type': 'application/json'},
          ),
        ) {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.baseUrl = _storage.apiBaseUrl ?? ApiConstants.baseUrl;
          final token = _storage.accessToken;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (err, handler) async {
          final statusCode = err.response?.statusCode;
          final data = err.response?.data;

          // Intercept 402 Subscription Expired globally
          if (statusCode == 402) {
            onSubscriptionExpired?.call();
          }

          // Attempt silent refresh once on 401
          if (statusCode == 401 &&
              !_isRefreshing &&
              !err.requestOptions.path.contains('/auth/refresh') &&
              !err.requestOptions.path.contains('/auth/login')) {
            final refresh = _storage.refreshToken;
            if (refresh != null && refresh.isNotEmpty) {
              _isRefreshing = true;
              try {
                final refreshRes = await Dio(
                  BaseOptions(baseUrl: _storage.apiBaseUrl ?? ApiConstants.baseUrl),
                ).post(
                  ApiConstants.refresh,
                  data: {'refresh_token': refresh},
                );
                final newAccess = refreshRes.data['access_token'] as String;
                final newRefresh = refreshRes.data['refresh_token'] as String;
                await _storage.saveTokens(
                  accessToken: newAccess,
                  refreshToken: newRefresh,
                );

                final retryOpts = err.requestOptions;
                retryOpts.headers['Authorization'] = 'Bearer $newAccess';
                final cloned = await dio.fetch(retryOpts);
                _isRefreshing = false;
                return handler.resolve(cloned);
              } catch (_) {
                _isRefreshing = false;
                await _storage.clearAuth();
                await onSessionInvalidated?.call();
              }
            }
          }

          if (data is Map<String, dynamic>) {
            final detail = data['detail'];
            final errorCode = (data['error_code'] ??
                    (detail is Map<String, dynamic> ? detail['error_code'] : null) ??
                    'API_ERROR')
                .toString();
            final message = (data['message'] ??
                    (detail is Map<String, dynamic> ? detail['message'] : detail) ??
                    err.message ??
                    'Something went wrong')
                .toString();
            final details = (data['details'] ??
                    (detail is Map<String, dynamic> ? detail['details'] : null))
                as Map<String, dynamic>?;

            return handler.reject(
              DioException(
                requestOptions: err.requestOptions,
                response: err.response,
                error: ApiException(
                  statusCode: statusCode,
                  errorCode: errorCode,
                  message: message,
                  details: details,
                ),
              ),
            );
          }

          return handler.reject(
            DioException(
              requestOptions: err.requestOptions,
              response: err.response,
              error: ApiException(
                statusCode: statusCode,
                errorCode: 'NETWORK_ERROR',
                message: err.message ?? 'Network error. Please check your connection.',
              ),
            ),
          );
        },
      ),
    );
  }

  static ApiException unwrapError(Object error) {
    if (error is DioException && error.error is ApiException) {
      return error.error as ApiException;
    }
    if (error is ApiException) {
      return error;
    }
    return ApiException(
      errorCode: 'UNKNOWN_ERROR',
      message: error.toString(),
    );
  }
}
