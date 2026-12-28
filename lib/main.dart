import 'dart:async';
import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/theme/app_theme.dart';
import 'package:simmen_mobile/core/theme/theme_controller.dart';
import 'package:simmen_mobile/features/auth/data/auth_repository.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/splash/screens/splash_screen.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    ThemeController.instance.init(),
    AuthSession.instance.init(),
    CartController.instance.init(),
    WishlistController.instance.init(),
  ]);
  if (AuthSession.instance.isLoggedIn) {
    unawaited(AuthRepository.refreshCurrentUser());
  }
  runApp(const SimmenApp());
}

class SimmenApp extends StatelessWidget {
  const SimmenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance.themeMode,
      builder: (context, mode, _) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'SIMMEN Menswear',
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: mode,
          home: const SplashScreen(),
        );
      },
    );
  }
}
