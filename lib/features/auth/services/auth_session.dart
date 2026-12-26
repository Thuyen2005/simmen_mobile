import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

/// Quản lý phiên đăng nhập người dùng + JWT (accessToken / refreshToken) qua ValueNotifier & SharedPreferences
class AuthSession {
  static final AuthSession instance = AuthSession._();
  AuthSession._();

  static const String _userKey = 'simmen_current_user';
  static const String _accessTokenKey = 'simmen_access_token';
  static const String _refreshTokenKey = 'simmen_refresh_token';
  static const String _expiresAtKey = 'simmen_token_expires_at';

  final ValueNotifier<UserModel?> currentUser = ValueNotifier<UserModel?>(null);

  String? _accessToken;
  String? _refreshToken;
  DateTime? _expiresAt;

  bool get isLoggedIn => currentUser.value != null;
  UserModel? get user => currentUser.value;
  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;

  bool get hasValidToken =>
      _accessToken != null &&
      _accessToken!.isNotEmpty &&
      (_expiresAt == null || DateTime.now().isBefore(_expiresAt!));

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _accessToken = prefs.getString(_accessTokenKey);
    _refreshToken = prefs.getString(_refreshTokenKey);
    final expiresEpoch = prefs.getInt(_expiresAtKey);
    _expiresAt = expiresEpoch != null
        ? DateTime.fromMillisecondsSinceEpoch(expiresEpoch)
        : null;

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

  Future<void> saveSession(
    UserModel user, {
    String? accessToken,
    String? refreshToken,
    int? expiresIn,
    bool syncRemote = true,
  }) async {
    currentUser.value = user;
    if (accessToken != null && accessToken.isNotEmpty) {
      _accessToken = accessToken;
    }
    if (refreshToken != null && refreshToken.isNotEmpty) {
      _refreshToken = refreshToken;
    }
    if (expiresIn != null && expiresIn > 0) {
      _expiresAt = DateTime.now().add(Duration(seconds: expiresIn));
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
    if (_accessToken != null) {
      await prefs.setString(_accessTokenKey, _accessToken!);
    }
    if (_refreshToken != null) {
      await prefs.setString(_refreshTokenKey, _refreshToken!);
    }
    if (_expiresAt != null) {
      await prefs.setInt(_expiresAtKey, _expiresAt!.millisecondsSinceEpoch);
    }

    if (syncRemote) {
      await _syncUserData(user.userId);
    }
  }

  Future<void> updateTokens({
    required String accessToken,
    String? refreshToken,
    int? expiresIn,
  }) async {
    _accessToken = accessToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      _refreshToken = refreshToken;
    }
    if (expiresIn != null && expiresIn > 0) {
      _expiresAt = DateTime.now().add(Duration(seconds: expiresIn));
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessTokenKey, _accessToken!);
    if (_refreshToken != null) {
      await prefs.setString(_refreshTokenKey, _refreshToken!);
    }
    if (_expiresAt != null) {
      await prefs.setInt(_expiresAtKey, _expiresAt!.millisecondsSinceEpoch);
    }
  }

  Future<void> logout() async {
    currentUser.value = null;
    _accessToken = null;
    _refreshToken = null;
    _expiresAt = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
    await prefs.remove(_accessTokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_expiresAtKey);
    await WishlistController.instance.clear(syncRemote: false);
    CartController.instance.clear(syncRemote: false);
  }
}
