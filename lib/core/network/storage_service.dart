import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:simmen_mobile/core/config/supabase_config.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';

/// Dịch vụ tải lên & xoá ảnh sản phẩm trên Supabase Storage (dùng cho Admin)
class StorageService {
  StorageService._();

  static final Dio _dio = _createStorageDio();

  static Dio _createStorageDio() {
    final instance = Dio(
      BaseOptions(
        baseUrl: SupabaseConfig.storageBaseUrl,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        headers: {'apikey': SupabaseConfig.publishableKey},
      ),
    );
    instance.interceptors.add(DioClient.createAuthInterceptor(retryDio: instance));
    return instance;
  }
//Làm sạch tên file
  static String _sanitizeFileName(String fileName) {
    final cleaned = fileName.trim().split('/').last.split('\\').last;
    return cleaned.isEmpty
        ? 'product_${DateTime.now().millisecondsSinceEpoch}.jpg'
        : cleaned;
  }

  /// Tải file ảnh lên bucket `products` và trả về Public URL để lưu vào bảng `products`
  static Future<ApiResult<String>> uploadProductImage({
    required Uint8List bytes,
    required String fileName,
    String contentType = 'image/jpeg',
  }) async {
    final cleanName = _sanitizeFileName(fileName);
    try {
      await _dio.post(
        '/object/${SupabaseConfig.storageBucket}/$cleanName',
        data: bytes,
        options: Options(
          headers: {
            'Content-Type': contentType,
            'x-upsert': 'true',
          },
        ),
      );
      return ApiResult(
        success: true,
        data: SupabaseConfig.productImageUrl(cleanName),
        message: 'Tải ảnh lên thành công!',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  /// Xoá ảnh khỏi bucket `products` theo tên file
  static Future<ApiResult<void>> deleteProductImage(String fileName) async {
    final cleanName = _sanitizeFileName(fileName);
    try {
      await _dio.delete('/object/${SupabaseConfig.storageBucket}/$cleanName');
      return const ApiResult(success: true, message: 'Đã xoá ảnh sản phẩm.');
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }
}
