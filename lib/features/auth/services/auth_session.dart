import 'dart:convert';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';

/// Quản lý phiên đăng nhập người dùng bằng ValueNotifier + SharedPreferences
class AuthSession {
  static final AuthSession instance = AuthSession._();
  AuthSession._();

  static const String _userKey = 'simmen_current_user';

  final ValueNotifier<UserModel?> currentUser = ValueNotifier<UserModel?>(null);

  bool get isLoggedIn => currentUser.value != null;
  UserModel? get user => currentUser.value;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_userKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        currentUser.value = UserModel.fromJson(map);
      } catch (_) {
        await prefs.remove(_userKey);
      }
    }
  }

  Future<void> saveSession(UserModel user) async {
    currentUser.value = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
  }

  Future<void> logout() async {
    currentUser.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
  }
}
