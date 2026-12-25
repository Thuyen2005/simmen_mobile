import 'package:dio/dio.dart';
import 'package:simmen_mobile/core/config/supabase_config.dart';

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

/// Dio HTTP Client dùng chung cho toàn bộ các Repository kết nối Supabase
class DioClient {
  static Dio _createDefaultDio() => Dio(
        BaseOptions(
          baseUrl: SupabaseConfig.restBaseUrl,
          connectTimeout: const Duration(seconds: 12),
          receiveTimeout: const Duration(seconds: 12),
          headers: {
            'apikey': SupabaseConfig.publishableKey,
            'Authorization': 'Bearer ${SupabaseConfig.publishableKey}',
            'Content-Type': 'application/json',
          },
        ),
      );

  static Dio dio = _createDefaultDio();

  /// Khôi phục Dio mặc định sau khi chạy unit test với mock adapter
  static void reset() {
    dio = _createDefaultDio();
  }

  static String extractError(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map<String, dynamic> && data['message'] != null) {
        return data['message'].toString();
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.connectionError) {
        return 'Không thể kết nối máy chủ. Vui lòng kiểm tra Internet.';
      }
    }
    return 'Đã xảy ra lỗi khi xử lý dữ liệu.';
  }

  DioClient._();
}
