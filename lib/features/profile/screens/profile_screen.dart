import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/theme/theme_controller.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/utils/validators.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/core/widgets/simmen_logo.dart';
import 'package:simmen_mobile/features/admin/screens/admin_dashboard_screen.dart';
import 'package:simmen_mobile/features/auth/data/auth_repository.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/auth/screens/login_screen.dart';
import 'package:simmen_mobile/features/auth/screens/register_screen.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';
import 'package:simmen_mobile/features/orders/screens/order_detail_screen.dart';
import 'package:simmen_mobile/features/orders/screens/order_history_screen.dart';
import 'package:simmen_mobile/features/orders/widgets/order_status_pill.dart';
import 'package:simmen_mobile/features/wishlist/screens/wishlist_screen.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

/// Màn hình Tài khoản thành viên SIMMEN theo phong cách quiet-luxury tối giản
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  List<OrderModel> _orders = [];
  bool _loadingOrders = false;
  int? _lastLoadedUserId;

  @override
  void initState() {
    super.initState();
    OrderRepository.ordersRevision.addListener(_onOrdersChanged);
    _loadOrdersIfNeeded();
  }

  @override
  void dispose() {
    OrderRepository.ordersRevision.removeListener(_onOrdersChanged);
    super.dispose();
  }

  void _onOrdersChanged() => _loadOrdersIfNeeded(force: true);

  Future<void> _loadOrdersIfNeeded({bool force = false}) async {
    final user = AuthSession.instance.user;
    if (user == null) {
      _orders = [];
      _lastLoadedUserId = null;
      return;
    }
    if (!force && _lastLoadedUserId == user.userId) return;
    _lastLoadedUserId = user.userId;

    setState(() => _loadingOrders = true);
    final orders = await OrderRepository.getMyOrders(user.userId);
    if (!mounted) return;
    setState(() {
      _orders = orders;
      _loadingOrders = false;
    });
  }

  void _openEditProfileDialog(UserModel user) {
    showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (_) => _EditProfileSheet(user: user),
    ).then((message) {
      if (message != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: context.colors.ink,
          ),
        );
      }
    });
  }

  void _openChangePasswordDialog(UserModel user) {
    showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (_) => _ChangePasswordSheet(user: user),
    ).then((message) {
      if (message != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: context.colors.ink,
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: const Text('TÀI KHOẢN', style: AppTypography.appBarTitle),
        actions: [
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.themeMode,
            builder: (context, mode, _) {
              final isDark = mode == ThemeMode.dark;
              return IconButton(
                tooltip: isDark ? 'Chuyển giao diện sáng' : 'Chuyển giao diện tối',
                icon: Icon(isDark ? AppIcons.sun : AppIcons.moon, size: 19),
                onPressed: () => ThemeController.instance.toggle(),
              );
            },
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: ValueListenableBuilder<UserModel?>(
        valueListenable: AuthSession.instance.currentUser,
        builder: (context, user, _) {
          if (user == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 300),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SimmenMark(size: 38, color: colors.ink),
                      const SizedBox(height: 20),
                      Text(
                        'TÀI KHOẢN SIMMEN',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.4,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Đăng nhập để theo dõi đơn hàng, lưu sản phẩm yêu thích và quản lý địa chỉ.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: 280,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () async {
                            final ok = await AppPageRoute.push<bool>(
                              context,
                              const LoginScreen(),
                            );
                            if (ok == true) _loadOrdersIfNeeded(force: true);
                          },
                          child: const Text('ĐĂNG NHẬP'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: () async {
                          final ok = await AppPageRoute.push<bool>(
                            context,
                            const RegisterScreen(),
                          );
                          if (ok == true) _loadOrdersIfNeeded(force: true);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            'Chưa có tài khoản? Đăng ký',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          if (_lastLoadedUserId != user.userId && !_loadingOrders) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _loadOrdersIfNeeded(force: true);
            });
          }

          final nonCancelled = _orders.where((o) => o.status != 3).toList();
          final completedOrders = _orders.where((o) => o.status == 2).toList();
          final purchasedItems = completedOrders.fold<int>(
            0,
            (sum, o) => sum + o.totalQuantity,
          );
          final totalSpent = completedOrders.fold<int>(
            0,
            (sum, o) => sum + o.totalAmount,
          );

          return RefreshIndicator(
            color: colors.ink,
            onRefresh: () => _loadOrdersIfNeeded(force: true),
            child: ListView(
              children: [
                // 1. Tiêu đề thành viên tối giản
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: colors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.hairline,
                            width: 0.9,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          user.fullName.isNotEmpty
                              ? user.fullName[0].toUpperCase()
                              : 'S',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w500,
                            color: colors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    user.fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (user.isAdmin) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: colors.ink),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                    child: Text(
                                      'ADMIN',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                        color: colors.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              user.phone.isNotEmpty
                                  ? user.phone
                                  : '@${user.username}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: () => _openEditProfileDialog(user),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: colors.hairline),
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            'Sửa',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Dải chỉ số 3 cột kẹp giữa 2 đường hairline
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Divider(height: 1),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      _MetricCell(
                        value: '${nonCancelled.length}',
                        label: 'Đơn hàng',
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: colors.hairline,
                      ),
                      _MetricCell(
                        value: '$purchasedItems',
                        label: 'Đã mua',
                      ),
                      Container(
                        width: 1,
                        height: 28,
                        color: colors.hairline,
                      ),
                      _MetricCell(
                        value: AppFormatters.formatVnd(totalSpent),
                        label: 'Đã chi tiêu',
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: Divider(height: 1),
                ),

                const SizedBox(height: 4),

                // 3. Danh sách mục tài khoản không đóng khung Card
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      if (user.isAdmin) ...[
                        _ProfileRow(
                          icon: AppIcons.dashboard,
                          title: 'Quản trị SIMMEN',
                          subtitle: 'Quản lý đơn hàng, sản phẩm & tài khoản',
                          onTap: () async {
                            await AppPageRoute.push(
                              context,
                              const AdminDashboardScreen(),
                            );
                            _loadOrdersIfNeeded(force: true);
                          },
                        ),
                        const Divider(height: 1),
                      ],
                      _ProfileRow(
                        icon: AppIcons.orders,
                        title: 'Đơn hàng của tôi',
                        trailingText: '${_orders.length}',
                        onTap: () async {
                          await AppPageRoute.push(
                            context,
                            const OrderHistoryScreen(),
                          );
                          _loadOrdersIfNeeded(force: true);
                        },
                      ),
                      const Divider(height: 1),
                      ValueListenableBuilder<Set<int>>(
                        valueListenable: WishlistController.instance.favoriteIds,
                        builder: (context, favIds, _) {
                          return _ProfileRow(
                            icon: AppIcons.heart,
                            title: 'Sản phẩm đã thích',
                            trailingText:
                                favIds.isEmpty ? null : '${favIds.length}',
                            onTap: () => AppPageRoute.push(
                              context,
                              const WishlistScreen(showAppBar: true),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      _ProfileRow(
                        icon: AppIcons.edit,
                        title: 'Địa chỉ giao hàng',
                        subtitle: user.address.isNotEmpty
                            ? user.address
                            : 'Thêm địa chỉ nhận hàng',
                        onTap: () => _openEditProfileDialog(user),
                      ),
                      const Divider(height: 1),
                      _ProfileRow(
                        icon: AppIcons.lock,
                        title: 'Đổi mật khẩu',
                        subtitle: 'Cập nhật mật khẩu bảo vệ tài khoản',
                        onTap: () => _openChangePasswordDialog(user),
                      ),
                      const Divider(height: 1),
                      ValueListenableBuilder<ThemeMode>(
                        valueListenable: ThemeController.instance.themeMode,
                        builder: (context, mode, _) {
                          final isDark = mode == ThemeMode.dark;
                          return InkWell(
                            onTap: () => ThemeController.instance.toggle(),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Icon(
                                    isDark ? AppIcons.moon : AppIcons.sun,
                                    size: 19,
                                    color: colors.ink,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Chế độ tối (Dark Mode)',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          isDark
                                              ? 'Đang bật giao diện tối'
                                              : 'Đang dùng giao diện sáng',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: isDark,
                                    activeThumbColor: colors.onInk,
                                    activeTrackColor: colors.ink,
                                    inactiveThumbColor: colors.textSecondary,
                                    inactiveTrackColor: colors.hairline,
                                    onChanged: (_) =>
                                        ThemeController.instance.toggle(),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                    ],
                  ),
                ),

                // 4. Khối Đơn gần nhất gọn gàng (tối đa 1 đơn)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('ĐƠN GẦN NHẤT', style: AppTypography.microLabel),
                      GestureDetector(
                        onTap: () async {
                          await AppPageRoute.push(
                            context,
                            const OrderHistoryScreen(),
                          );
                          _loadOrdersIfNeeded(force: true);
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Tất cả',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: colors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              AppIcons.chevronRight,
                              size: 13,
                              color: colors.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_loadingOrders)
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  )
                else if (_orders.isEmpty)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 20),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      border: Border.all(color: colors.hairline),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Center(
                      child: Text(
                        'Chưa có đơn hàng nào.',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  )
                else
                  _LatestOrderStrip(
                    order: _orders.first,
                    onTap: () async {
                      final changed = await AppPageRoute.push<bool>(
                        context,
                        OrderDetailScreen(order: _orders.first),
                      );
                      if (changed == true) {
                        _loadOrdersIfNeeded(force: true);
                      }
                    },
                  ),

                // 5. Nút Đăng xuất nhẹ nhàng phía dưới
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                  child: Center(
                    child: TextButton.icon(
                      onPressed: () async {
                        await AuthRepository.logout();
                        if (!mounted) return;
                        setState(() {
                          _orders = [];
                          _lastLoadedUserId = null;
                        });
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: colors.textSecondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      icon: const Icon(AppIcons.logout, size: 15),
                      label: const Text(
                        'Đăng xuất',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  final String value;
  final String label;

  const _MetricCell({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final VoidCallback onTap;

  const _ProfileRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 19, color: colors.ink),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: colors.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingText != null && trailingText!.isNotEmpty) ...[
              Text(
                trailingText!,
                style: TextStyle(
                  fontSize: 12.5,
                  color: colors.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
            ],
            Icon(
              AppIcons.chevronRight,
              size: 16,
              color: colors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _LatestOrderStrip extends StatelessWidget {
  final OrderModel order;
  final VoidCallback onTap;

  const _LatestOrderStrip({required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final first = order.items.isNotEmpty ? order.items.first : null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.hairline),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '#${order.orderId}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                OrderStatusPill(status: order.status),
              ],
            ),
            if (first != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  AppImage(
                    path: first.image,
                    width: 44,
                    height: 56,
                    borderRadius: BorderRadius.circular(2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          first.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          order.items.length > 1
                              ? 'Size ${first.size}   SL: ${first.quantity} (+${order.items.length - 1} sp)'
                              : 'Size ${first.size}   SL: ${first.quantity}',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppFormatters.formatVnd(order.totalAmount),
                    style: AppTypography.priceRegular,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  final UserModel user;

  const _EditProfileSheet({required this.user});

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addrCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.user.fullName);
    _phoneCtrl = TextEditingController(text: widget.user.phone);
    _addrCtrl = TextEditingController(text: widget.user.address);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final res = await AuthRepository.updateProfile(
      userId: widget.user.userId,
      fullName: _nameCtrl.text,
      phone: _phoneCtrl.text,
      address: _addrCtrl.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res.success) {
      Navigator.pop(context, res.message);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.message,
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: AppColors.saleRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('CHỈNH SỬA THÔNG TIN', style: AppTypography.sectionTitle),
            const SizedBox(height: 16),
            TextFormField(
              controller: _nameCtrl,
              validator: (v) => AppValidators.requiredField(v, 'họ và tên'),
              decoration: const InputDecoration(labelText: 'Họ và tên *'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              validator: AppValidators.phone,
              decoration: const InputDecoration(labelText: 'Số điện thoại *'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _addrCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ giao hàng',
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.colors.onInk,
                      ),
                    )
                  : const Text('LƯU THAY ĐỔI'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  final UserModel user;

  const _ChangePasswordSheet({required this.user});

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _saving = false;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final res = await AuthRepository.changePassword(
      userId: widget.user.userId,
      currentPassword: _currentCtrl.text,
      newPassword: _newCtrl.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);

    if (res.success) {
      Navigator.pop(context, res.message);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.message,
            style: const TextStyle(color: Colors.white),
          ),
          backgroundColor: AppColors.saleRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('ĐỔI MẬT KHẨU', style: AppTypography.sectionTitle),
            const SizedBox(height: 16),
            TextFormField(
              controller: _currentCtrl,
              obscureText: _obscureCurrent,
              validator: (v) => AppValidators.requiredField(v, 'mật khẩu hiện tại'),
              decoration: InputDecoration(
                labelText: 'Mật khẩu hiện tại *',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureCurrent ? AppIcons.eyeOff : AppIcons.eye,
                    size: 19,
                  ),
                  onPressed: () =>
                      setState(() => _obscureCurrent = !_obscureCurrent),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _newCtrl,
              obscureText: _obscureNew,
              validator: (v) => AppValidators.password(v, minLength: 6),
              decoration: InputDecoration(
                labelText: 'Mật khẩu mới (tối thiểu 6 ký tự) *',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureNew ? AppIcons.eyeOff : AppIcons.eye,
                    size: 19,
                  ),
                  onPressed: () => setState(() => _obscureNew = !_obscureNew),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmCtrl,
              obscureText: _obscureConfirm,
              validator: (v) {
                if (v == null || v.isEmpty) {
                  return 'Vui lòng nhập lại mật khẩu mới';
                }
                if (v != _newCtrl.text) {
                  return 'Mật khẩu xác nhận không khớp';
                }
                return null;
              },
              onFieldSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Xác nhận mật khẩu mới *',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirm ? AppIcons.eyeOff : AppIcons.eye,
                    size: 19,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: context.colors.onInk,
                      ),
                    )
                  : const Text('CẬP NHẬT MẬT KHẨU'),
            ),
          ],
        ),
      ),
    );
  }
}
