/// Cấu hình kết nối tới Supabase PostgreSQL REST API & Supabase Storage
class SupabaseConfig {
  static const String url = 'https://booffywtuvospjipylpg.supabase.co';
  static const String publishableKey =
      'sb_publishable_UEGVNF4du7j4ZYfkkLPOhA_hMkM16s0';
  static const String storageBucket = 'products';

  static String get restBaseUrl => '$url/rest/v1';
  static String get authBaseUrl => '$url/auth/v1';
  static String get storageBaseUrl => '$url/storage/v1';

  /// Đường dẫn ảnh công khai trên Supabase Storage cho mỗi sản phẩm
  static String productImageUrl(String fileName) =>
      '$storageBaseUrl/object/public/$storageBucket/$fileName';

  SupabaseConfig._();
}
