import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/core/widgets/empty_state.dart';
import 'package:simmen_mobile/features/admin/data/admin_repository.dart';
import 'package:simmen_mobile/features/admin/widgets/admin_product_form_sheet.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/models/category.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';
import 'package:simmen_mobile/features/orders/screens/order_detail_screen.dart';
import 'package:simmen_mobile/features/orders/widgets/order_status_pill.dart';

/// Bảng điều khiển Quản trị SIMMEN: đơn hàng, sản phẩm & tài khoản người dùng
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _sectionTab = 0; // 0: Đơn hàng, 1: Sản phẩm, 2: Tài khoản
  int? _orderStatusFilter; // null: Tất cả, 0, 1, 2, 3
  String _productQuery = '';
  String _userQuery = '';
  String _userFilter = 'ALL'; // ALL, ACTIVE, LOCKED, ADMIN

  bool _loading = true;
  String? _error;

  List<OrderModel> _orders = [];
  List<Product> _products = [];
  List<Category> _categories = [];
  List<UserModel> _users = [];

  final Set<int> _busyOrderIds = {};
  final Set<int> _busyProductIds = {};
  final Set<int> _busyUserIds = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final ordersFuture = AdminRepository.getAllOrders();
    final productsFuture = AdminRepository.getAllProducts();
    final categoriesFuture = CatalogRepository.getCategories();
    final usersFuture = AdminRepository.getAllUsers();

    final orders = await ordersFuture;
    final products = await productsFuture;
    final categories = await categoriesFuture;
    final users = await usersFuture;

    if (!mounted) return;
    setState(() {
      _orders = orders;
      _products = products;
      _categories = categories;
      _users = users;
      _error = AdminRepository.lastError;
      _loading = false;
    });
  }

  Future<void> _changeOrderStatus(OrderModel order, int newStatus) async {
    if (newStatus == 3) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Huỷ đơn #${order.orderId}?'),
          content: const Text(
            'Đơn hàng sẽ chuyển sang Đã huỷ và tự động hoàn lại số lượng sản phẩm vào kho.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Đóng'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.saleRed,
              ),
              child: const Text('Xác nhận huỷ'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }

    setState(() => _busyOrderIds.add(order.orderId));
    final res = await AdminRepository.updateOrderStatus(
      order: order,
      newStatus: newStatus,
    );
    if (!mounted) return;
    setState(() => _busyOrderIds.remove(order.orderId));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.ink : AppColors.saleRed,
      ),
    );
    if (res.success) {
      await _loadData();
    }
  }

  Future<void> _openProductForm({Product? product}) async {
    final saved = await showModalBottomSheet<Product?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.pureWhite,
      builder: (_) => AdminProductFormSheet(
        product: product,
        categories: _categories,
      ),
    );
    if (saved != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            product == null
                ? 'Đã thêm "${saved.productName}".'
                : 'Đã cập nhật "${saved.productName}".',
          ),
          backgroundColor: AppColors.ink,
        ),
      );
      await _loadData();
    }
  }

  Future<void> _toggleProductActive(Product product) async {
    setState(() => _busyProductIds.add(product.productId));
    final res = await AdminRepository.toggleProductActive(
      productId: product.productId,
      active: !product.active,
    );
    if (!mounted) return;
    setState(() => _busyProductIds.remove(product.productId));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.ink : AppColors.saleRed,
      ),
    );
    if (res.success) {
      await _loadData();
    }
  }

  Future<void> _toggleUserActive(UserModel user) async {
    final targetActive = !user.active;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          targetActive ? 'Mở khoá tài khoản?' : 'Khoá tài khoản này?',
        ),
        content: Text(
          targetActive
              ? 'Tài khoản "@${user.username}" (${user.fullName}) sẽ có thể đăng nhập lại vào SIMMEN.'
              : 'Tài khoản "@${user.username}" (${user.fullName}) sẽ bị chặn đăng nhập cho đến khi được mở khoá.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  targetActive ? AppColors.ink : AppColors.saleRed,
            ),
            child: Text(targetActive ? 'Mở khoá' : 'Khoá tài khoản'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _busyUserIds.add(user.userId));
    final res = await AdminRepository.toggleUserActive(
      userId: user.userId,
      active: targetActive,
    );
    if (!mounted) return;
    setState(() => _busyUserIds.remove(user.userId));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.ink : AppColors.saleRed,
      ),
    );
    if (res.success) {
      await _loadData();
    }
  }

  Future<void> _toggleUserRole(UserModel user) async {
    final nextRole = user.isAdmin ? 0 : 1;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          nextRole == 1 ? 'Cấp quyền Quản trị viên?' : 'Chuyển về Khách hàng?',
        ),
        content: Text(
          nextRole == 1
              ? 'Tài khoản "@${user.username}" sẽ có quyền truy cập trang Quản trị SIMMEN.'
              : 'Tài khoản "@${user.username}" sẽ chỉ sử dụng quyền Khách hàng thông thường.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _busyUserIds.add(user.userId));
    final res = await AdminRepository.updateUserRole(
      userId: user.userId,
      role: nextRole,
    );
    if (!mounted) return;
    setState(() => _busyUserIds.remove(user.userId));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor: res.success ? AppColors.ink : AppColors.saleRed,
      ),
    );
    if (res.success) {
      await _loadData();
    }
  }

  List<OrderModel> get _filteredOrders {
    if (_orderStatusFilter == null) return _orders;
    return _orders.where((o) => o.status == _orderStatusFilter).toList();
  }

  List<Product> get _filteredProducts {
    final q = _productQuery.trim().toLowerCase();
    if (q.isEmpty) return _products;
    return _products
        .where((p) => p.productName.toLowerCase().contains(q))
        .toList();
  }

  List<UserModel> get _filteredUsers {
    final q = _userQuery.trim().toLowerCase();
    return _users.where((u) {
      if (_userFilter == 'ACTIVE' && !u.active) return false;
      if (_userFilter == 'LOCKED' && u.active) return false;
      if (_userFilter == 'ADMIN' && !u.isAdmin) return false;
      if (q.isEmpty) return true;
      return u.fullName.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.phone.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final summary = AdminRepository.computeSummary(
      _orders,
      _products,
      users: _users,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('QUẢN TRỊ SIMMEN', style: AppTypography.appBarTitle),
        actions: [
          IconButton(
            tooltip: 'Làm mới dữ liệu',
            icon: const Icon(AppIcons.returns, size: 19),
            onPressed: _loading ? null : _loadData,
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: Column(
        children: [
          // 1. Dải thống kê tổng quan 3 cột trên nền trắng
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                _AdminMetricCell(
                  value: AppFormatters.formatVnd(summary.totalRevenue),
                  label: 'Doanh thu',
                ),
                Container(width: 1, height: 28, color: AppColors.hairline),
                _AdminMetricCell(
                  value: '${summary.pendingOrdersCount}',
                  label: 'Chờ duyệt',
                ),
                Container(width: 1, height: 28, color: AppColors.hairline),
                _AdminMetricCell(
                  value: '${summary.totalProducts}',
                  label: summary.lowStockProducts > 0
                      ? 'SP (${summary.lowStockProducts} sắp hết)'
                      : 'Sản phẩm',
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // 2. Thanh chuyển 3 tab chính: Đơn hàng | Sản phẩm | Tài khoản
          Row(
            children: [
              _SectionTabButton(
                label: 'ĐƠN HÀNG (${_orders.length})',
                selected: _sectionTab == 0,
                onTap: () => setState(() => _sectionTab = 0),
              ),
              _SectionTabButton(
                label: 'SẢN PHẨM (${_products.length})',
                selected: _sectionTab == 1,
                onTap: () => setState(() => _sectionTab = 1),
              ),
              _SectionTabButton(
                label: 'TÀI KHOẢN (${_users.length})',
                selected: _sectionTab == 2,
                onTap: () => setState(() => _sectionTab = 2),
              ),
            ],
          ),
          const Divider(height: 1),

          // 3. Nội dung từng tab
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.ink),
                  )
                : _error != null &&
                        _orders.isEmpty &&
                        _products.isEmpty &&
                        _users.isEmpty
                    ? EmptyState(
                        icon: AppIcons.info,
                        title: 'Không thể tải dữ liệu quản trị',
                        subtitle: _error!,
                        actionLabel: 'Thử lại',
                        onAction: _loadData,
                      )
                    : _sectionTab == 0
                        ? _buildOrdersTab()
                        : _sectionTab == 1
                            ? _buildProductsTab()
                            : _buildUsersTab(),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab() {
    const filters = [
      (null, 'Tất cả'),
      (0, 'Đơn mới'),
      (1, 'Đang giao'),
      (2, 'Hoàn thành'),
      (3, 'Đã huỷ'),
    ];
    final orders = _filteredOrders;

    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 18),
            itemBuilder: (context, index) {
              final (statusVal, label) = filters[index];
              final selected = _orderStatusFilter == statusVal;
              return GestureDetector(
                onTap: () => setState(() => _orderStatusFilter = statusVal),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: selected ? AppColors.ink : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color:
                          selected ? AppColors.ink : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.ink,
            onRefresh: _loadData,
            child: orders.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 60),
                      EmptyState(
                        icon: AppIcons.orders,
                        title: 'Không có đơn hàng nào',
                        subtitle: 'Chưa có đơn hàng ở trạng thái này.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: orders.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      final isBusy = _busyOrderIds.contains(order.orderId);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () async {
                                final changed = await AppPageRoute.push<bool>(
                                  context,
                                  OrderDetailScreen(order: order),
                                );
                                if (changed == true) _loadData();
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '#${order.orderId}  •  ${order.receiverName}',
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          fontFeatures: [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                      OrderStatusPill(status: order.status),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${order.receiverPhone}  •  ${AppFormatters.formatDateTime(order.orderDate)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${order.totalQuantity} sản phẩm  •  ${order.paymentMethod == 'BANK_TRANSFER' ? 'Chuyển khoản' : 'COD'}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        AppFormatters.formatVnd(
                                          order.totalAmount,
                                        ),
                                        style: AppTypography.priceRegular,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (order.status == 0 || order.status == 1) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  if (order.status == 0) ...[
                                    Expanded(
                                      child: SizedBox(
                                        height: 36,
                                        child: ElevatedButton(
                                          onPressed: isBusy
                                              ? null
                                              : () => _changeOrderStatus(
                                                  order, 1),
                                          style: ElevatedButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                          ),
                                          child: Text(
                                            isBusy
                                                ? 'Đang xử lý...'
                                                : 'Xác nhận giao',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      height: 36,
                                      child: OutlinedButton(
                                        onPressed: isBusy
                                            ? null
                                            : () =>
                                                _changeOrderStatus(order, 3),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.saleRed,
                                          side: const BorderSide(
                                            color: AppColors.hairline,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                        ),
                                        child: const Text(
                                          'Huỷ đơn',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ] else if (order.status == 1)
                                    Expanded(
                                      child: SizedBox(
                                        height: 36,
                                        child: ElevatedButton(
                                          onPressed: isBusy
                                              ? null
                                              : () => _changeOrderStatus(
                                                  order, 2),
                                          style: ElevatedButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                          ),
                                          child: Text(
                                            isBusy
                                                ? 'Đang xử lý...'
                                                : 'Đánh dấu hoàn thành',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildProductsTab() {
    final products = _filteredProducts;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _productQuery = v),
                  decoration: const InputDecoration(
                    hintText: 'Tìm nhanh tên sản phẩm...',
                    prefixIcon: Icon(AppIcons.search, size: 17),
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 40,
                child: ElevatedButton.icon(
                  onPressed: () => _openProductForm(),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(AppIcons.plus, size: 15),
                  label: const Text(
                    'Thêm mới',
                    style: TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.ink,
            onRefresh: _loadData,
            child: products.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 60),
                      EmptyState(
                        icon: AppIcons.package,
                        title: 'Không tìm thấy sản phẩm',
                        subtitle: 'Thử từ khoá khác hoặc thêm sản phẩm mới.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: products.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final p = products[index];
                      final isBusy = _busyProductIds.contains(p.productId);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            AppImage(
                              path: p.image,
                              width: 52,
                              height: 66,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          p.productName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: p.active
                                                ? AppColors.textPrimary
                                                : AppColors.textMuted,
                                          ),
                                        ),
                                      ),
                                      if (!p.active)
                                        Container(
                                          margin:
                                              const EdgeInsets.only(left: 6),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            border: Border.all(
                                              color: AppColors.hairline,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                          child: const Text(
                                            'Đang ẩn',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Text(
                                        AppFormatters.formatVnd(p.price),
                                        style: AppTypography.priceRegular,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Kho: ${p.stock}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: p.stock <= 5
                                              ? FontWeight.w700
                                              : FontWeight.w400,
                                          color: p.stock <= 5
                                              ? AppColors.saleRed
                                              : AppColors.textSecondary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: p.active ? 'Ẩn sản phẩm' : 'Mở bán lại',
                              onPressed: isBusy
                                  ? null
                                  : () => _toggleProductActive(p),
                              icon: Icon(
                                p.active ? AppIcons.eye : AppIcons.eyeOff,
                                size: 17,
                                color: p.active
                                    ? AppColors.textSecondary
                                    : AppColors.textMuted,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Chỉnh sửa',
                              onPressed: () => _openProductForm(product: p),
                              icon: const Icon(
                                AppIcons.edit,
                                size: 17,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildUsersTab() {
    const filters = [
      ('ALL', 'Tất cả'),
      ('ACTIVE', 'Hoạt động'),
      ('LOCKED', 'Bị khoá'),
      ('ADMIN', 'Admin'),
    ];
    final users = _filteredUsers;
    final currentUserId = AuthSession.instance.user?.userId;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: TextField(
            onChanged: (v) => setState(() => _userQuery = v),
            decoration: const InputDecoration(
              hintText: 'Tìm tên, username, email hoặc SĐT...',
              prefixIcon: Icon(AppIcons.search, size: 17),
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: filters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 18),
            itemBuilder: (context, index) {
              final (keyVal, label) = filters[index];
              final selected = _userFilter == keyVal;
              return GestureDetector(
                onTap: () => setState(() => _userFilter = keyVal),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: selected ? AppColors.ink : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color:
                          selected ? AppColors.ink : AppColors.textSecondary,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.ink,
            onRefresh: _loadData,
            child: users.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 60),
                      EmptyState(
                        icon: AppIcons.user,
                        title: 'Không tìm thấy tài khoản',
                        subtitle: 'Chưa có tài khoản nào khớp bộ lọc hiện tại.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: users.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final u = users[index];
                      final isSelf = u.userId == currentUserId;
                      final isBusy = _busyUserIds.contains(u.userId);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.pureWhite,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: u.active
                                          ? AppColors.hairline
                                          : AppColors.saleRed,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    u.fullName.isNotEmpty
                                        ? u.fullName[0].toUpperCase()
                                        : 'U',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: u.active
                                          ? AppColors.ink
                                          : AppColors.textMuted,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            u.fullName,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: u.active
                                                  ? AppColors.textPrimary
                                                  : AppColors.textMuted,
                                            ),
                                          ),
                                          if (u.isAdmin)
                                            const _UserBadge(
                                              label: 'ADMIN',
                                              color: AppColors.ink,
                                            ),
                                          if (!u.active)
                                            const _UserBadge(
                                              label: 'BỊ KHOÁ',
                                              color: AppColors.saleRed,
                                            ),
                                          if (isSelf)
                                            const _UserBadge(
                                              label: 'BẠN',
                                              color: AppColors.textSecondary,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '@${u.username}'
                                        '${u.phone.isNotEmpty ? '  •  ${u.phone}' : ''}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                          fontFeatures: [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                      if (u.email.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          u.email,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                      if (u.address.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          u.address,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            color: AppColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (!isSelf) ...[
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 34,
                                      child: u.active
                                          ? OutlinedButton(
                                              onPressed: isBusy
                                                  ? null
                                                  : () => _toggleUserActive(u),
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    AppColors.saleRed,
                                                side: const BorderSide(
                                                  color: AppColors.hairline,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(2),
                                                ),
                                                padding: EdgeInsets.zero,
                                              ),
                                              child: Text(
                                                isBusy
                                                    ? 'Đang xử lý...'
                                                    : 'Khoá tài khoản',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            )
                                          : ElevatedButton(
                                              onPressed: isBusy
                                                  ? null
                                                  : () => _toggleUserActive(u),
                                              style: ElevatedButton.styleFrom(
                                                padding: EdgeInsets.zero,
                                              ),
                                              child: Text(
                                                isBusy
                                                    ? 'Đang xử lý...'
                                                    : 'Mở khoá',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: SizedBox(
                                      height: 34,
                                      child: OutlinedButton(
                                        onPressed: isBusy
                                            ? null
                                            : () => _toggleUserRole(u),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppColors.ink,
                                          side: const BorderSide(
                                            color: AppColors.hairline,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                          padding: EdgeInsets.zero,
                                        ),
                                        child: Text(
                                          u.isAdmin
                                              ? 'Chuyển về Khách'
                                              : 'Cấp quyền Admin',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _UserBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _UserBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: color,
        ),
      ),
    );
  }
}

class _AdminMetricCell extends StatelessWidget {
  final String value;
  final String label;

  const _AdminMetricCell({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SectionTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? AppColors.ink : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              letterSpacing: 0.4,
              color: selected ? AppColors.ink : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
