import 'package:dio/dio.dart';
import '../constants/api_config.dart';
import '../constants/app_messages.dart';
import 'token_storage.dart';

class ApiException implements Exception {
  ApiException({
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.isConnectivityError = false,
  });

  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;
  final bool isConnectivityError;

  String? firstFieldError(String field) {
    final errors = fieldErrors[field];
    if (errors != null && errors.isNotEmpty) {
      return errors.first;
    }
    return null;
  }

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient({
    required this._tokenStorage,
    Dio? dio,
    this._onUnauthorized,
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: ApiConfig.baseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                headers: {
                  'Accept': 'application/json',
                  if (ApiConfig.isSupabaseBackend)
                    'apikey': ApiConfig.supabasePublishableKey,
                },
              ),
            ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _tokenStorage.readToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final path = error.requestOptions.path;
          final isAuthEndpoint = path == '/login' ||
              path == '/register' ||
              path == '/refresh' ||
              path == '/auth/send-otp' ||
              path == '/auth/forgot-password' ||
              path == '/auth/reset-password' ||
              path == '/auth/google' ||
              path == '/auth/google/complete';
          final isRetried = error.requestOptions.extra['_retried'] == true;

          // Attempt silent JWT refresh once on 401 for authenticated endpoints.
          if (!isAuthEndpoint &&
              !isRetried &&
              error.response?.statusCode == 401 &&
              _onTryRefreshToken != null) {
            final newToken = await _onTryRefreshToken!();
            if (newToken != null && newToken.isNotEmpty) {
              final opts = error.requestOptions;
              opts.headers['Authorization'] = 'Bearer $newToken';
              opts.extra['_retried'] = true;
              try {
                final retryResponse = await _dio.fetch<dynamic>(opts);
                return handler.resolve(retryResponse);
              } on DioException catch (retryErr) {
                return handler.next(retryErr);
              }
            }
          }

          if (!isAuthEndpoint &&
              (error.response?.statusCode == 401 ||
                  (error.response?.statusCode == 403 &&
                      (error.response?.data is Map &&
                          (error.response?.data['message'] as String? ?? '')
                              .toLowerCase()
                              .contains('suspended'))))) {
            _onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  final TokenStorage _tokenStorage;
  final Dio _dio;
  void Function()? _onUnauthorized;
  Future<String?> Function()? _onTryRefreshToken;

  void setUnauthorizedHandler(void Function()? handler) {
    _onUnauthorized = handler;
  }

  void setTokenRefresher(Future<String?> Function()? refresher) {
    _onTryRefreshToken = refresher;
  }

  Dio get rawDio => _dio;

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      return await _dio.get<T>(path, queryParameters: queryParameters);
    } on DioException catch (e) {
      throw parseDioError(e);
    }
  }

  Future<Response<T>> post<T>(
    String path, {
    Object? data,
    Options? options,
  }) async {
    try {
      return await _dio.post<T>(path, data: data, options: options);
    } on DioException catch (e) {
      throw parseDioError(e);
    }
  }

  Future<Response<T>> put<T>(
    String path, {
    Object? data,
  }) async {
    try {
      return await _dio.put<T>(path, data: data);
    } on DioException catch (e) {
      throw parseDioError(e);
    }
  }

  Future<Response<T>> delete<T>(String path) async {
    try {
      return await _dio.delete<T>(path);
    } on DioException catch (e) {
      throw parseDioError(e);
    }
  }

  static ApiException parseDioError(DioException error) {
    final statusCode = error.response?.statusCode;
    final data = error.response?.data;

    if (error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.response == null) {
      return ApiException(
        message: AppMessages.connectionError,
        statusCode: statusCode,
        isConnectivityError: true,
      );
    }

    final Map<String, List<String>> parsedFieldErrors = {};
    String message = 'Something went wrong. Please try again.';

    if (data is Map<String, dynamic>) {
      if (data['errors'] is Map) {
        final rawErrors = data['errors'] as Map;
        rawErrors.forEach((key, value) {
          if (value is List) {
            parsedFieldErrors[key.toString()] =
                value.map((e) => e.toString()).toList();
          } else if (value != null) {
            parsedFieldErrors[key.toString()] = [value.toString()];
          }
        });
      }

      if (data['message'] is String && (data['message'] as String).isNotEmpty) {
        message = data['message'] as String;
      } else if (parsedFieldErrors.isNotEmpty) {
        message = parsedFieldErrors.values.first.first;
      }

      if (parsedFieldErrors.isNotEmpty &&
          (message.startsWith('The given data was invalid') ||
              message.contains('and 1 more error') ||
              message.contains('more errors'))) {
        message = parsedFieldErrors.values.first.first;
      }
    }

    return ApiException(
      message: message,
      statusCode: statusCode,
      fieldErrors: parsedFieldErrors,
    );
  }
}
