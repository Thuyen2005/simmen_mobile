/// Cấu hình kết nối tới Supabase PostgreSQL REST API
class SupabaseConfig {
  static const String url = 'https://booffywtuvospjipylpg.supabase.co';
  static const String publishableKey =
      'sb_publishable_UEGVNF4du7j4ZYfkkLPOhA_hMkM16s0';

  static String get restBaseUrl => '$url/rest/v1';

  SupabaseConfig._();
}
