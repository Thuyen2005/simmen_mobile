import 'package:dio/dio.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';

/// Repository phụ trách Đăng nhập, Đăng ký, Hồ sơ & Mật khẩu qua Supabase Auth (JWT + RLS)
class AuthRepository {
  AuthRepository._();

  static Future<String?> _resolveEmail(String identifier) async {
    final cleanId = identifier.trim();
    if (cleanId.isEmpty) return null;

    final res = await DioClient.dio.post<dynamic>(
      '/rpc/resolve_login_email',
      data: {'p_identifier': cleanId},
    );
    if (res.statusCode == 200 && res.data is String) {
      final email = (res.data as String).trim();
      if (email.isNotEmpty) return email;
    }
    if (cleanId.contains('@')) return cleanId;
    return null;
  }

  static Future<UserModel?> _fetchProfileByAuthUid(String authUid) async {
    final res = await DioClient.dio.get<dynamic>(
      '/users',
      queryParameters: {
        'auth_uid': 'eq.$authUid',
        'select': '*',
        'limit': 1,
      },
    );
    if (res.statusCode == 200 &&
        res.data is List &&
        (res.data as List).isNotEmpty) {
      return UserModel.fromJson(
        (res.data as List).first as Map<String, dynamic>,
      );
    }
    return null;
  }

  static Future<ApiResult<UserModel>> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final email = await _resolveEmail(identifier);
      if (email == null || email.isEmpty) {
        return const ApiResult(
          success: false,
          message: 'Tài khoản không tồn tại trong hệ thống.',
        );
      }

      final authRes = await DioClient.authDio.post<dynamic>(
        '/token',
        queryParameters: {'grant_type': 'password'},
        data: {
          'email': email,
          'password': password,
        },
      );

      if (authRes.statusCode != 200 || authRes.data is! Map<String, dynamic>) {
        return const ApiResult(
          success: false,
          message: 'Không thể xác thực tài khoản.',
        );
      }

      final authData = authRes.data as Map<String, dynamic>;
      final accessToken = authData['access_token'] as String? ?? '';
      final refreshToken = authData['refresh_token'] as String?;
      final expiresIn = (authData['expires_in'] as num?)?.toInt();
      final authUserMap = authData['user'] as Map<String, dynamic>?;
      final authUid = authUserMap?['id'] as String?;

      if (accessToken.isEmpty || authUid == null || authUid.isEmpty) {
        return const ApiResult(
          success: false,
          message: 'Phản hồi xác thực không hợp lệ.',
        );
      }

      await AuthSession.instance.updateTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiresIn: expiresIn,
      );

      final user = await _fetchProfileByAuthUid(authUid);
      if (user == null) {
        await AuthSession.instance.logout();
        return const ApiResult(
          success: false,
          message: 'Không tìm thấy hồ sơ người dùng.',
        );
      }

      if (!user.active) {
        await AuthSession.instance.logout();
        return const ApiResult(
          success: false,
          message: 'Tài khoản của bạn đang bị khóa. Vui lòng liên hệ SIMMEN.',
        );
      }

      await AuthSession.instance.saveSession(
        user,
        accessToken: accessToken,
        refreshToken: refreshToken,
        expiresIn: expiresIn,
      );

      return ApiResult(
        success: true,
        data: user,
        message: 'Đăng nhập thành công!',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  static Future<ApiResult<UserModel>> register({
    required String username,
    required String password,
    required String fullName,
    required String phone,
    required String email,
    String address = '',
  }) async {
    try {
      final cleanUser = username.trim();
      final cleanEmail = email.trim();

      final existingEmail = await _resolveEmail(cleanUser);
      if (existingEmail != null) {
        return const ApiResult(
          success: false,
          message: 'Tên đăng nhập đã được sử dụng.',
        );
      }

      final signUpRes = await DioClient.authDio.post<dynamic>(
        '/signup',
        data: {
          'email': cleanEmail,
          'password': password,
          'data': {
            'username': cleanUser,
            'full_name': fullName.trim(),
            'phone': phone.trim(),
            'address': address.trim(),
          },
        },
      );

      if ((signUpRes.statusCode == 200 || signUpRes.statusCode == 201) &&
          signUpRes.data is Map<String, dynamic>) {
        final data = signUpRes.data as Map<String, dynamic>;
        final accessToken = data['access_token'] as String? ?? '';
        final refreshToken = data['refresh_token'] as String?;
        final expiresIn = (data['expires_in'] as num?)?.toInt();
        final authUserMap = data['user'] as Map<String, dynamic>?;
        final authUid = authUserMap?['id'] as String?;

        if (accessToken.isNotEmpty && authUid != null && authUid.isNotEmpty) {
          await AuthSession.instance.updateTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresIn: expiresIn,
          );
          final user = await _fetchProfileByAuthUid(authUid);
          if (user != null) {
            await AuthSession.instance.saveSession(
              user,
              accessToken: accessToken,
              refreshToken: refreshToken,
              expiresIn: expiresIn,
            );
            return ApiResult(
              success: true,
              data: user,
              message: 'Đăng ký tài khoản thành công!',
            );
          }
        }

        return const ApiResult(
          success: true,
          message:
              'Đăng ký thành công! Vui lòng xác nhận email (nếu có) rồi đăng nhập.',
        );
      }

      return const ApiResult(
        success: false,
        message: 'Không thể tạo tài khoản.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  static Future<ApiResult<UserModel>> updateProfile({
    required int userId,
    required String fullName,
    required String phone,
    required String address,
  }) async {
    try {
      final res = await DioClient.dio.patch<dynamic>(
        '/users',
        queryParameters: {'user_id': 'eq.$userId'},
        data: {
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'address': address.trim(),
        },
        options: Options(headers: {'Prefer': 'return=representation'}),
      );

      if (res.statusCode == 200 &&
          res.data is List &&
          (res.data as List).isNotEmpty) {
        final updated =
            UserModel.fromJson((res.data as List).first as Map<String, dynamic>);
        await AuthSession.instance.saveSession(updated, syncRemote: false);
        return ApiResult(
          success: true,
          data: updated,
          message: 'Đã cập nhật thông tin tài khoản.',
        );
      }
      return const ApiResult(success: false, message: 'Cập nhật thất bại.');
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  /// Gửi email khôi phục mật khẩu qua Supabase Auth (/auth/v1/recover)
  static Future<ApiResult<void>> resetPassword({
    required String identifier,
  }) async {
    try {
      final email = await _resolveEmail(identifier);
      if (email == null || email.isEmpty) {
        return const ApiResult(
          success: false,
          message: 'Không tìm thấy tài khoản khớp với thông tin đã nhập.',
        );
      }

      await DioClient.authDio.post<dynamic>(
        '/recover',
        data: {'email': email},
      );

      return ApiResult(
        success: true,
        message:
            'Đã gửi liên kết đặt lại mật khẩu tới email $email. Vui lòng kiểm tra hộp thư.',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  static Future<ApiResult<void>> changePassword({
    required int userId,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (currentPassword == newPassword) {
      return const ApiResult(
        success: false,
        message: 'Mật khẩu mới phải khác mật khẩu hiện tại.',
      );
    }
    final user = AuthSession.instance.user;
    if (user == null || user.email.isEmpty) {
      return const ApiResult(
        success: false,
        message: 'Vui lòng đăng nhập lại trước khi đổi mật khẩu.',
      );
    }

    try {
      // Xác minh mật khẩu hiện tại trực tiếp qua Supabase Auth
      final verifyRes = await DioClient.authDio.post<dynamic>(
        '/token',
        queryParameters: {'grant_type': 'password'},
        data: {
          'email': user.email,
          'password': currentPassword,
        },
      );
      if (verifyRes.statusCode != 200 ||
          verifyRes.data is! Map<String, dynamic>) {
        return const ApiResult(
          success: false,
          message: 'Mật khẩu hiện tại không chính xác.',
        );
      }

      final verifyData = verifyRes.data as Map<String, dynamic>;
      final freshToken = verifyData['access_token'] as String? ??
          AuthSession.instance.accessToken ??
          '';
      await AuthSession.instance.updateTokens(
        accessToken: freshToken,
        refreshToken: verifyData['refresh_token'] as String?,
        expiresIn: (verifyData['expires_in'] as num?)?.toInt(),
      );

      await DioClient.authDio.put<dynamic>(
        '/user',
        data: {'password': newPassword},
        options: Options(headers: {'Authorization': 'Bearer $freshToken'}),
      );

      return const ApiResult(
        success: true,
        message: 'Đổi mật khẩu thành công!',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }

  /// Đồng bộ lại hồ sơ mới nhất (role, active, địa chỉ...) từ DB cho phiên đang đăng nhập
  static Future<void> refreshCurrentUser() async {
    final current = AuthSession.instance.user;
    final token = AuthSession.instance.accessToken;
    final authUid = current?.authUid;
    if (current == null ||
        token == null ||
        token.isEmpty ||
        authUid == null ||
        authUid.isEmpty) {
      return;
    }

    try {
      final fresh = await _fetchProfileByAuthUid(authUid);
      if (fresh == null || !fresh.active) {
        await AuthSession.instance.logout();
        return;
      }
      final changed = fresh.role != current.role ||
          fresh.active != current.active ||
          fresh.fullName != current.fullName ||
          fresh.phone != current.phone ||
          fresh.address != current.address ||
          fresh.email != current.email;
      if (changed) {
        await AuthSession.instance.saveSession(fresh, syncRemote: false);
      }
    } catch (_) {
      // Bỏ qua nếu thiết bị đang ngoại tuyến
    }
  }

  static Future<void> logout() async {
    final token = AuthSession.instance.accessToken;
    if (token != null && token.isNotEmpty) {
      try {
        await DioClient.authDio.post<dynamic>(
          '/logout',
          options: Options(headers: {'Authorization': 'Bearer $token'}),
        );
      } catch (_) {}
    }
    await AuthSession.instance.logout();
  }
}
