import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/theme/app_theme.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/splash/screens/splash_screen.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();// cầu nối flutter với hdh
  await Future.wait([
    AuthSession.instance.init(),
    CartController.instance.init(),
    WishlistController.instance.init(),
  ]);
  runApp(const SimmenApp());
}

class SimmenApp extends StatelessWidget {
  const SimmenApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'SIMMEN Menswear',
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
    );
  }
}
