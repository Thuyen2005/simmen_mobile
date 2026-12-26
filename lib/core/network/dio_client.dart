import 'package:dio/dio.dart';
import 'package:simmen_mobile/core/config/supabase_config.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';

/// Kết quả trả về thống nhất từ tầng Repository
class ApiResult<T> {
  final bool success;
  final T? data;
  final String message;

  const ApiResult({
    required this.success,
    this.data,
    this.message = '',
  });
}

/// Dio HTTP Client dùng chung cho toàn bộ Repository kết nối Supabase (REST + Auth + JWT Interceptor)
class DioClient {
  static Future<bool>? _refreshFuture;

  /// Interceptor tự động gắn JWT cá nhân của user (nếu đã đăng nhập) & tự làm mới token khi gặp 401
  static InterceptorsWrapper createAuthInterceptor({
    required Dio retryDio,
  }) {
    return InterceptorsWrapper(
      onRequest: (options, handler) {
        options.headers.putIfAbsent('apikey', () => SupabaseConfig.publishableKey);

        final customAuth = options.headers['Authorization']?.toString();
        if (customAuth == null || customAuth.isEmpty) {
          final token = AuthSession.instance.accessToken;
          options.headers['Authorization'] = (token != null && token.isNotEmpty)
              ? 'Bearer $token'
              : 'Bearer ${SupabaseConfig.publishableKey}';
        }
        handler.next(options);
      },
      onError: (err, handler) async {
        final status = err.response?.statusCode;
        final alreadyRetried = err.requestOptions.extra['jwt_retried'] == true;
        final refreshToken = AuthSession.instance.refreshToken;

        if (status == 401 &&
            !alreadyRetried &&
            refreshToken != null &&
            refreshToken.isNotEmpty) {
          final refreshed = await refreshAccessToken();
          if (refreshed) {
            final req = err.requestOptions;
            req.extra['jwt_retried'] = true;
            req.headers['Authorization'] =
                'Bearer ${AuthSession.instance.accessToken}';
            try {
              final response = await retryDio.fetch<dynamic>(req);
              return handler.resolve(response);
            } catch (_) {
              // Tiếp tục trả về lỗi gốc nếu retry vẫn thất bại
            }
          }
        }
        handler.next(err);
      },
    );
  }

  static Dio _createRestDio() {
    final instance = Dio(
      BaseOptions(
        baseUrl: SupabaseConfig.restBaseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 12),
        headers: {
          'apikey': SupabaseConfig.publishableKey,
          'Content-Type': 'application/json',
        },
      ),
    );
    instance.interceptors.add(createAuthInterceptor(retryDio: instance));
    return instance;
  }

  static Dio _createAuthDio() => Dio(
        BaseOptions(
          baseUrl: SupabaseConfig.authBaseUrl,
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 12),
          headers: {
            'apikey': SupabaseConfig.publishableKey,
            'Content-Type': 'application/json',
          },
        ),
      );

  static Dio dio = _createRestDio();
  static Dio authDio = _createAuthDio();

  /// Làm mới Access Token (JWT) bằng Refresh Token của Supabase Auth
  static Future<bool> refreshAccessToken() {
    final existing = _refreshFuture;
    if (existing != null) return existing;

    final future = _performRefresh();
    _refreshFuture = future;
    return future.whenComplete(() => _refreshFuture = null);
  }

  static Future<bool> _performRefresh() async {
    final refresh = AuthSession.instance.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    try {
      final res = await authDio.post<dynamic>(
        '/token',
        queryParameters: {'grant_type': 'refresh_token'},
        data: {'refresh_token': refresh},
      );
      if (res.statusCode == 200 && res.data is Map<String, dynamic>) {
        final data = res.data as Map<String, dynamic>;
        final newAccess = data['access_token'] as String?;
        if (newAccess != null && newAccess.isNotEmpty) {
          await AuthSession.instance.updateTokens(
            accessToken: newAccess,
            refreshToken: data['refresh_token'] as String?,
            expiresIn: (data['expires_in'] as num?)?.toInt(),
          );
          return true;
        }
      }
      await AuthSession.instance.logout();
      return false;
    } catch (_) {
      await AuthSession.instance.logout();
      return false;
    }
  }

  /// Khôi phục Dio mặc định sau khi chạy unit test với mock adapter
  static void reset() {
    dio = _createRestDio();
    authDio = _createAuthDio();
    _refreshFuture = null;
  }

  static String extractError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic>) {
        final msg = data['msg'] ??
            data['error_description'] ??
            data['message'] ??
            data['error'];
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return _translateSupabaseError(msg.toString());
        }
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.connectionError) {
        return 'Không thể kết nối máy chủ. Vui lòng kiểm tra Internet.';
      }
    }
    return 'Đã xảy ra lỗi khi xử lý dữ liệu.';
  }

  static String _translateSupabaseError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'Tài khoản hoặc mật khẩu không chính xác.';
    }
    if (lower.contains('email not confirmed')) {
      return 'Vui lòng xác nhận email trước khi đăng nhập.';
    }
    if (lower.contains('user already registered')) {
      return 'Email này đã được đăng ký tài khoản.';
    }
    if (lower.contains('password should be at least')) {
      return 'Mật khẩu phải có ít nhất 6 ký tự.';
    }
    if (lower.contains('jwt expired') || lower.contains('invalid jwt')) {
      return 'Phiên đăng nhập đã hết hạn, vui lòng đăng nhập lại.';
    }
    return raw;
  }

  DioClient._();
}
