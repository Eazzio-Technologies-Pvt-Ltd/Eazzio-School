import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../storage/secure_storage_service.dart';

/// Riverpod provider delivering a shared [ApiClient] instance across the application.
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

/// Centralized networking engine built on top of [Dio].
/// 
/// WHAT IT DOES:
/// Dispatches all HTTP REST requests to the backend server, automatically injects
/// JSON Web Tokens (JWT) for authentication, and normalizes server exceptions into friendly messages.
/// 
/// HOW IT WORKS:
/// - Request Interceptor: Pulls active JWT from [SecureStorageService] and injects `Authorization: Bearer <token>`.
/// - Error Interceptor: Catches 401/403 responses. If a session token expires, it purges credentials
///   and invokes the [onUnauthorized] callback to route the user back to the login screen.
/// - Error Parser: Decodes backend validation errors, timeout exceptions, and network drops into clear strings.
class ApiClient {
  /// The underlying Dio HTTP client instance with timeout and header options configured.
  late final Dio dio;

  /// Secure storage dependency for retrieving and clearing auth tokens.
  final SecureStorageService _storageService;

  /// Callback invoked when an active session receives a 401/403 unauthorized response.
  void Function()? onUnauthorized;

  ApiClient({SecureStorageService? storageService, this.onUnauthorized})
      : _storageService = storageService ?? SecureStorageService() {
    dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: const Duration(seconds: 45),
        receiveTimeout: const Duration(seconds: 45),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Development logging interceptor: logs HTTP method, route, and error codes
    if (kDebugMode) {
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            debugPrint('🌐 [HTTP] ${options.method} ${options.path}');
            return handler.next(options);
          },
          onError: (DioException e, handler) {
            debugPrint('❌ [HTTP ERROR] ${e.requestOptions.path} [${e.response?.statusCode}] (${e.type}: ${e.message})');
            return handler.next(e);
          },
        ),
      );
    }

    // Authentication interceptor: binds JWT token to requests and manages session expiration
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storageService.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          final statusCode = e.response?.statusCode;
          if (e.requestOptions.path != '/auth/login') {
            bool shouldLogout = statusCode == 401;
            if (statusCode == 403 && e.response?.data is Map<String, dynamic>) {
              final data = e.response!.data as Map<String, dynamic>;
              final msg = (data['error'] ?? data['message'] ?? '')
                  .toString()
                  .toLowerCase();
              if (msg.contains('token') ||
                  msg.contains('expired') ||
                  msg.contains('jwt') ||
                  msg.contains('unauthorized')) {
                shouldLogout = true;
              }
            }
            if (shouldLogout) {
              await _storageService.clearAuth();
              onUnauthorized?.call();
            }
          }
          return handler.next(e);
        },
      ),
    );
  }

  void updateBaseUrl(String newUrl) {
    AppConfig.setBaseUrl(newUrl);
    dio.options.baseUrl = AppConfig.baseUrl;
  }

  static String parseError(dynamic error) {
    if (error == null) return 'An unexpected error occurred. Please try again.';

    if (error is DioException) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Connection timed out. Please check your internet connection.';
      }

      if (error.type == DioExceptionType.connectionError) {
        return 'Unable to reach the school server. Please verify your internet connection.';
      }

      if (error.response != null) {
        final statusCode = error.response?.statusCode;
        final data = error.response?.data;

        if (statusCode == 401) {
          // If 401 returned from login endpoint itself, it means bad credentials
          final data = error.response?.data;
          if (data is Map<String, dynamic> && data['error'] != null) {
            return data['error'].toString();
          }
          return 'Invalid credentials. Please check your login ID and password.';
        }
        if (statusCode == 403) {
          return 'Access restricted. Please contact your school administrator.';
        }
        if (statusCode == 404) {
          return 'The requested record or resource was not found.';
        }
        if (statusCode != null && statusCode >= 500) {
          return 'School server is temporarily unavailable. Please try again shortly.';
        }

        if (data is Map<String, dynamic>) {
          final msg = data['message'] ?? data['error'];
          if (msg is String && msg.trim().isNotEmpty) {
            final lower = msg.toLowerCase();
            if (!lower.contains('prisma') &&
                !lower.contains('syntaxerror') &&
                !lower.contains('stack') &&
                !lower.contains('database') &&
                !lower.contains('column') &&
                !lower.contains('table') &&
                !lower.contains('sql')) {
              return msg.trim();
            }
          }
        }
        return 'Unable to process request. Please try again.';
      }

      return 'Unable to complete request. Please check your connection and try again.';
    }

    final errStr = error.toString();
    final lower = errStr.toLowerCase();
    if (lower.contains('dioexception') ||
        lower.contains('xmlhttprequest') ||
        lower.contains('socketexception') ||
        lower.contains('connection refused') ||
        lower.contains('failed host lookup') ||
        lower.contains('network') ||
        lower.contains('cors')) {
      return 'Unable to connect. Please check your internet connection and try again.';
    }

    if (errStr.startsWith('Exception: ')) {
      final clean = errStr.substring(11).trim();
      if (!clean.toLowerCase().contains('dioexception')) {
        return clean;
      }
    }

    return 'Unable to load data. Please check your connection and try again.';
  }

  String parseErrorMessage(dynamic error) => parseError(error);
}
