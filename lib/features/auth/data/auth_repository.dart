import 'package:dio/dio.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';

/// Repository phụ trách Đăng nhập, Đăng ký, Cập nhật hồ sơ và Đặt lại mật khẩu
class AuthRepository {
  AuthRepository._();

  static String _quoteFilter(String value) {
    final escaped = value.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
    return '"$escaped"';
  }

  static Future<ApiResult<UserModel>> login({
    required String identifier,
    required String password,
  }) async {
    try {
      final cleanId = identifier.trim();
      final quotedId = _quoteFilter(cleanId);
      final res = await DioClient.dio.get(
        '/users',
        queryParameters: {
          'or':
              '(username.eq.$quotedId,email.eq.$quotedId,phone.eq.$quotedId)',
          'select': '*',
          'limit': 1,
        },
      );

      if (res.statusCode == 200 &&
          res.data is List &&
          (res.data as List).isNotEmpty) {
        final row = (res.data as List).first as Map<String, dynamic>;
        final hashed = AppFormatters.md5Hash(password);

        if (row['password'] != hashed) {
          return const ApiResult(
            success: false,
            message: 'Mật khẩu không chính xác.',
          );
        }
        if (row['active'] == false) {
          return const ApiResult(
            success: false,
            message: 'Tài khoản của bạn đang bị khóa. Vui lòng liên hệ SIMMEN.',
          );
        }

        final user = UserModel.fromJson(row);
        await AuthSession.instance.saveSession(user);
        return ApiResult(
          success: true,
          data: user,
          message: 'Đăng nhập thành công!',
        );
      }

      return const ApiResult(
        success: false,
        message: 'Tài khoản không tồn tại trong hệ thống.',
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

      final checkRes = await DioClient.dio.get(
        '/users',
        queryParameters: {
          'or':
              '(username.eq.${_quoteFilter(cleanUser)},email.eq.${_quoteFilter(cleanEmail)})',
          'select': 'user_id,username,email',
        },
      );
      if (checkRes.statusCode == 200 &&
          checkRes.data is List &&
          (checkRes.data as List).isNotEmpty) {
        final existing = (checkRes.data as List).first as Map<String, dynamic>;
        if (existing['username'] == cleanUser) {
          return const ApiResult(
            success: false,
            message: 'Tên đăng nhập đã được sử dụng.',
          );
        }
        return const ApiResult(
          success: false,
          message: 'Email đã được đăng ký.',
        );
      }

      final res = await DioClient.dio.post(
        '/users',
        data: {
          'username': cleanUser,
          'password': AppFormatters.md5Hash(password),
          'full_name': fullName.trim(),
          'phone': phone.trim(),
          'email': cleanEmail,
          'address': address.trim(),
          'role': 0,
          'active': true,
        },
        options: Options(headers: {'Prefer': 'return=representation'}),
      );

      if ((res.statusCode == 200 || res.statusCode == 201) &&
          res.data is List &&
          (res.data as List).isNotEmpty) {
        final user =
            UserModel.fromJson((res.data as List).first as Map<String, dynamic>);
        await AuthSession.instance.saveSession(user);
        return ApiResult(
          success: true,
          data: user,
          message: 'Đăng ký tài khoản thành công!',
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
      final res = await DioClient.dio.patch(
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
        await AuthSession.instance.saveSession(updated);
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

  static Future<ApiResult<void>> resetPassword({
    required String identifier,
    required String newPassword,
  }) async {
    try {
      final cleanId = identifier.trim();
      final quotedId = _quoteFilter(cleanId);
      final findRes = await DioClient.dio.get(
        '/users',
        queryParameters: {
          'or':
              '(username.eq.$quotedId,email.eq.$quotedId,phone.eq.$quotedId)',
          'select': 'user_id',
          'limit': 1,
        },
      );
      if (findRes.statusCode != 200 ||
          findRes.data is! List ||
          (findRes.data as List).isEmpty) {
        return const ApiResult(
          success: false,
          message: 'Không tìm thấy tài khoản khớp với thông tin đã nhập.',
        );
      }

      final userId =
          ((findRes.data as List).first as Map<String, dynamic>)['user_id'];
      await DioClient.dio.patch(
        '/users',
        queryParameters: {'user_id': 'eq.$userId'},
        data: {'password': AppFormatters.md5Hash(newPassword)},
      );

      return const ApiResult(
        success: true,
        message: 'Đã đặt lại mật khẩu thành công. Bạn có thể đăng nhập ngay.',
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
    try {
      final res = await DioClient.dio.get(
        '/users',
        queryParameters: {
          'user_id': 'eq.$userId',
          'select': 'user_id,password',
          'limit': 1,
        },
      );
      if (res.statusCode != 200 ||
          res.data is! List ||
          (res.data as List).isEmpty) {
        return const ApiResult(
          success: false,
          message: 'Không tìm thấy thông tin tài khoản.',
        );
      }

      final row = (res.data as List).first as Map<String, dynamic>;
      if (row['password'] != AppFormatters.md5Hash(currentPassword)) {
        return const ApiResult(
          success: false,
          message: 'Mật khẩu hiện tại không chính xác.',
        );
      }

      await DioClient.dio.patch(
        '/users',
        queryParameters: {'user_id': 'eq.$userId'},
        data: {'password': AppFormatters.md5Hash(newPassword)},
      );

      return const ApiResult(
        success: true,
        message: 'Đổi mật khẩu thành công!',
      );
    } catch (e) {
      return ApiResult(success: false, message: DioClient.extractError(e));
    }
  }
}
