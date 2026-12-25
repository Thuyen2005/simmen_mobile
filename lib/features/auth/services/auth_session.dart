import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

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
        final cachedUser = UserModel.fromJson(map);
        currentUser.value = cachedUser;
        unawaited(_syncUserData(cachedUser.userId));
      } catch (_) {
        await prefs.remove(_userKey);
      }
    }
  }

  Future<void> _syncUserData(int userId) async {
    await Future.wait([
      WishlistController.instance.syncWithUser(userId),
      CartController.instance.syncWithUser(userId),
    ]);
  }

  Future<void> saveSession(UserModel user) async {
    currentUser.value = user;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
    await _syncUserData(user.userId);
  }

  Future<void> logout() async {
    currentUser.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
    await WishlistController.instance.clear(syncRemote: false);
    CartController.instance.clear(syncRemote: false);
  }
}
