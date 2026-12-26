import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/widgets/simmen_logo.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/cart/models/cart_item.dart';
import 'package:simmen_mobile/features/cart/screens/cart_screen.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/catalog/screens/catalog_screen.dart';
import 'package:simmen_mobile/features/catalog/screens/home_screen.dart';
import 'package:simmen_mobile/features/catalog/screens/search_screen.dart';
import 'package:simmen_mobile/features/profile/screens/profile_screen.dart';
import 'package:simmen_mobile/features/wishlist/screens/wishlist_screen.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

/// Khung điều hướng chính: AppBar thống nhất (Tìm kiếm + Tài khoản) & 4 tab BottomBar
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  Widget _buildAppBarTitle(BuildContext context) {
    switch (_selectedIndex) {
      case 0:
        return SimmenLogo(fontSize: 17, color: context.colors.ink);
      case 1:
        return const Text('SẢN PHẨM', style: AppTypography.appBarTitle);
      case 2:
        return const Text('YÊU THÍCH', style: AppTypography.appBarTitle);
      case 3:
      default:
        return const Text('GIỎ HÀNG', style: AppTypography.appBarTitle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(onOpenCatalogTab: () => setState(() => _selectedIndex = 1)),
      const CatalogScreen(showAppBar: false),
      WishlistScreen(
        showAppBar: false,
        onExploreStore: () => setState(() => _selectedIndex = 1),
      ),
      CartScreen(
        showAppBar: false,
        onContinueShopping: () => setState(() => _selectedIndex = 0),
      ),
    ];

    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: false,
        titleSpacing: 16,
        title: _buildAppBarTitle(context),
        actions: [
          IconButton(
            tooltip: 'Tìm kiếm',
            icon: const Icon(AppIcons.search, size: 21),
            onPressed: () => AppPageRoute.push(context, const SearchScreen()),
          ),
          ValueListenableBuilder<UserModel?>(
            valueListenable: AuthSession.instance.currentUser,
            builder: (context, user, _) {
              return IconButton(
                tooltip: user == null ? 'Đăng nhập / Tài khoản' : user.fullName,
                onPressed: () =>
                    AppPageRoute.push(context, const ProfileScreen()),
                icon: user == null
                    ? const Icon(AppIcons.user, size: 21)
                    : Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: colors.ink,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.hairline, width: 1),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          user.fullName.isNotEmpty
                              ? user.fullName[0].toUpperCase()
                              : 'S',
                          style: TextStyle(
                            color: colors.onInk,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: _SimmenBottomBar(
        selectedIndex: _selectedIndex,
        onTap: (idx) {
          HapticFeedback.selectionClick();
          setState(() => _selectedIndex = idx);
        },
      ),
    );
  }
}

/// Thanh điều hướng đáy 4 tab thiết kế riêng theo phong cách editorial tối giản
class _SimmenBottomBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTap;

  const _SimmenBottomBar({
    required this.selectedIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: ValueListenableBuilder<Set<int>>(
            valueListenable: WishlistController.instance.favoriteIds,
            builder: (context, favIds, _) {
              return ValueListenableBuilder<List<CartItem>>(
                valueListenable: CartController.instance.items,
                builder: (context, _, __) {
                  final cartCount = CartController.instance.totalCount;
                  final favCount = favIds.length;
                  return Row(
                    children: [
                      _NavItem(
                        icon: AppIcons.home,
                        activeIcon: AppIcons.homeActive,
                        label: 'Trang chủ',
                        active: selectedIndex == 0,
                        onTap: () => onTap(0),
                      ),
                      _NavItem(
                        icon: AppIcons.catalog,
                        activeIcon: AppIcons.catalogActive,
                        label: 'Sản phẩm',
                        active: selectedIndex == 1,
                        onTap: () => onTap(1),
                      ),
                      _NavItem(
                        icon: AppIcons.heart,
                        activeIcon: AppIcons.heartActive,
                        label: 'Yêu thích',
                        badgeCount: favCount,
                        active: selectedIndex == 2,
                        onTap: () => onTap(2),
                      ),
                      _NavItem(
                        icon: AppIcons.bag,
                        activeIcon: AppIcons.bagActive,
                        label: 'Giỏ hàng',
                        badgeCount: cartCount,
                        active: selectedIndex == 3,
                        onTap: () => onTap(3),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badgeCount;
  final bool active;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badgeCount = 0,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = active ? colors.ink : colors.textMuted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Thanh chỉ báo 2px sát mép trên
            Positioned(
              top: 0,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: active ? 28 : 0,
                height: 2,
                color: colors.ink,
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Badge(
                  isLabelVisible: badgeCount > 0,
                  backgroundColor: colors.ink,
                  textColor: colors.onInk,
                  label: Text(
                    '$badgeCount',
                    style: const TextStyle(fontSize: 9.5),
                  ),
                  child: Icon(
                    active ? activeIcon : icon,
                    size: 21,
                    color: color,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
