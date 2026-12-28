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
import 'package:simmen_mobile/features/catalog/models/product_review.dart';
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
  // 0: Đơn hàng, 1: Sản phẩm, 2: Danh mục, 3: Doanh thu, 4: Đánh giá, 5: Tài khoản
  int _sectionTab = 0;
  int? _orderStatusFilter; // null: Tất cả, 0, 1, 2, 3
  String _orderQuery = '';
  String _productQuery = '';
  String _userQuery = '';
  String _userFilter = 'ALL'; // ALL, ACTIVE, LOCKED, ADMIN

  bool _loading = true;
  String? _error;
  String? _ordersError;
  String? _productsError;
  String? _usersError;
  String? _revenueError;
  String? _reviewsError;

  List<OrderModel> _orders = [];
  List<Product> _products = [];
  List<Category> _categories = [];
  List<UserModel> _users = [];
  List<DailyRevenueItem> _dailyRevenue = [];
  List<ProductReview> _reviews = [];

  final Set<int> _busyOrderIds = {};
  final Set<int> _busyProductIds = {};
  final Set<int> _busyCategoryIds = {};
  final Set<int> _busyReviewIds = {};
  final Set<int> _busyUserIds = {};

  @override
  void initState() {
    super.initState();
    if (AuthSession.instance.user?.isAdmin == true) {
      _loadData();
    } else {
      _loading = false;
    }
  }

  Future<void> _loadData() async {
    if (AuthSession.instance.user?.isAdmin != true) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final ordersFuture = AdminRepository.getAllOrders();
    final productsFuture = AdminRepository.getAllProducts();
    final categoriesFuture = CatalogRepository.getCategories(forceRefresh: true);
    final usersFuture = AdminRepository.getAllUsers();
    final revenueFuture = AdminRepository.getDailyRevenue();
    final reviewsFuture = AdminRepository.getAllReviews();

    final orders = await ordersFuture;
    final products = await productsFuture;
    final categories = await categoriesFuture;
    final users = await usersFuture;
    final dailyRevenue = await revenueFuture;
    final reviews = await reviewsFuture;

    if (!mounted) return;
    setState(() {
      _orders = orders;
      _products = products;
      _categories = categories;
      _users = users;
      _dailyRevenue = dailyRevenue;
      _reviews = reviews;
      _ordersError = AdminRepository.ordersError;
      _productsError = AdminRepository.productsError;
      _usersError = AdminRepository.usersError;
      _revenueError = AdminRepository.revenueError;
      _reviewsError = AdminRepository.reviewsError;
      _error = _ordersError ??
          _productsError ??
          _usersError ??
          _revenueError ??
          _reviewsError;
      _loading = false;
    });
  }

  void _showResultSnackBar(String message, {bool success = true}) {
    final colors = context.colors;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: success ? colors.onInk : Colors.white),
        ),
        backgroundColor: success ? colors.ink : AppColors.saleRed,
      ),
    );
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
                foregroundColor: Colors.white,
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

    _showResultSnackBar(res.message, success: res.success);
    if (res.success) {
      await _loadData();
    }
  }

  Future<void> _openProductForm({Product? product}) async {
    final saved = await showModalBottomSheet<Product?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (_) => AdminProductFormSheet(
        product: product,
        categories: _categories,
      ),
    );
    if (saved != null && mounted) {
      _showResultSnackBar(
        product == null
            ? 'Đã thêm "${saved.productName}".'
            : 'Đã cập nhật "${saved.productName}".',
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

    _showResultSnackBar(res.message, success: res.success);
    if (res.success) {
      await _loadData();
    }
  }

  Future<void> _openCategoryForm({Category? category}) async {
    final nameCtrl = TextEditingController(text: category?.categoryName ?? '');
    final descCtrl = TextEditingController(text: category?.description ?? '');
    String groupType = category?.groupType == 'BOTTOMS' ? 'BOTTOMS' : 'TOPS';
    bool saving = false;
    String? sheetError;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    category == null ? 'THÊM DANH MỤC' : 'CHỈNH SỬA DANH MỤC',
                    style: AppTypography.sectionTitle,
                  ),
                  IconButton(
                    onPressed: saving ? null : () => Navigator.pop(sheetCtx, false),
                    icon: const Icon(AppIcons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                onChanged: (_) {
                  if (sheetError != null) {
                    setSheetState(() => sheetError = null);
                  }
                },
                decoration: const InputDecoration(labelText: 'Tên danh mục *'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: groupType,
                decoration: const InputDecoration(labelText: 'Nhóm hiển thị'),
                items: const [
                  DropdownMenuItem(value: 'TOPS', child: Text('Áo & Top (TOPS)')),
                  DropdownMenuItem(value: 'BOTTOMS', child: Text('Quần & Bottom (BOTTOMS)')),
                ],
                onChanged: saving
                    ? null
                    : (v) {
                        if (v != null) setSheetState(() => groupType = v);
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Mô tả danh mục'),
              ),
              if (sheetError != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.saleRed.withValues(alpha: 0.08),
                    border: Border.all(
                      color: AppColors.saleRed.withValues(alpha: 0.45),
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Text(
                    sheetError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.saleRed,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                height: 46,
                child: ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (nameCtrl.text.trim().isEmpty) {
                            setSheetState(
                              () => sheetError = 'Vui lòng nhập tên danh mục.',
                            );
                            return;
                          }
                          setSheetState(() {
                            saving = true;
                            sheetError = null;
                          });
                          final res = await AdminRepository.saveCategory(
                            categoryId: category?.categoryId,
                            categoryName: nameCtrl.text,
                            description: descCtrl.text,
                            groupType: groupType,
                          );
                          if (!sheetCtx.mounted) return;
                          setSheetState(() => saving = false);
                          if (res.success) {
                            Navigator.pop(sheetCtx, true);
                          } else {
                            setSheetState(() => sheetError = res.message);
                          }
                        },
                  child: Text(
                    saving
                        ? 'Đang lưu...'
                        : (category == null ? 'THÊM DANH MỤC' : 'LƯU THAY ĐỔI'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    nameCtrl.dispose();
    descCtrl.dispose();

    if (saved == true && mounted) {
      _showResultSnackBar(
        category == null ? 'Đã thêm danh mục mới.' : 'Đã cập nhật danh mục.',
      );
      await _loadData();
    }
  }

  Future<void> _deleteCategory(Category category) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xoá "${category.categoryName}"?'),
        content: const Text(
          'Danh mục chỉ xoá được khi không còn sản phẩm nào thuộc danh mục này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.saleRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Xoá danh mục'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _busyCategoryIds.add(category.categoryId));
    final res = await AdminRepository.deleteCategory(category.categoryId);
    if (!mounted) return;
    setState(() => _busyCategoryIds.remove(category.categoryId));

    _showResultSnackBar(res.message, success: res.success);
    if (res.success) {
      await _loadData();
    }
  }

  Future<void> _deleteReview(ProductReview review) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xoá đánh giá này?'),
        content: Text(
          'Đánh giá ${review.rating} sao của ${review.displayAuthor} sẽ bị xoá vĩnh viễn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.saleRed,
              foregroundColor: Colors.white,
            ),
            child: const Text('Xoá đánh giá'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _busyReviewIds.add(review.reviewId));
    final res = await AdminRepository.deleteReview(review.reviewId);
    if (!mounted) return;
    setState(() => _busyReviewIds.remove(review.reviewId));

    _showResultSnackBar(res.message, success: res.success);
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
                  targetActive ? context.colors.ink : AppColors.saleRed,
              foregroundColor:
                  targetActive ? context.colors.onInk : Colors.white,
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

    _showResultSnackBar(res.message, success: res.success);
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

    _showResultSnackBar(res.message, success: res.success);
    if (res.success) {
      await _loadData();
    }
  }

  List<OrderModel> get _filteredOrders {
    final q = _orderQuery.trim().toLowerCase();
    return _orders.where((o) {
      if (_orderStatusFilter != null && o.status != _orderStatusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return '#${o.orderId}'.contains(q) ||
          '${o.orderId}'.contains(q) ||
          o.receiverName.toLowerCase().contains(q) ||
          o.receiverPhone.toLowerCase().contains(q);
    }).toList();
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
    final colors = context.colors;
    if (AuthSession.instance.user?.isAdmin != true) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('QUẢN TRỊ SIMMEN', style: AppTypography.appBarTitle),
          bottom: const PreferredSize(
            preferredSize: Size.fromHeight(1),
            child: Divider(height: 1),
          ),
        ),
        body: const EmptyState(
          icon: AppIcons.lock,
          title: 'Không có quyền truy cập',
          subtitle: 'Khu vực này chỉ dành cho tài khoản Quản trị viên SIMMEN.',
        ),
      );
    }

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
          // 1. Dải thống kê tổng quan 3 cột
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                _AdminMetricCell(
                  value: AppFormatters.formatVnd(summary.totalRevenue),
                  label: 'Doanh thu',
                ),
                Container(width: 1, height: 28, color: colors.hairline),
                _AdminMetricCell(
                  value: '${summary.pendingOrdersCount}',
                  label: 'Chờ duyệt',
                ),
                Container(width: 1, height: 28, color: colors.hairline),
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

          // 2. Thanh chuyển 6 tab quản trị (cuộn ngang gọn gàng)
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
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
                  label: 'DANH MỤC (${_categories.length})',
                  selected: _sectionTab == 2,
                  onTap: () => setState(() => _sectionTab = 2),
                ),
                _SectionTabButton(
                  label: 'DOANH THU',
                  selected: _sectionTab == 3,
                  onTap: () => setState(() => _sectionTab = 3),
                ),
                _SectionTabButton(
                  label: 'ĐÁNH GIÁ (${_reviews.length})',
                  selected: _sectionTab == 4,
                  onTap: () => setState(() => _sectionTab = 4),
                ),
                _SectionTabButton(
                  label: 'TÀI KHOẢN (${_users.length})',
                  selected: _sectionTab == 5,
                  onTap: () => setState(() => _sectionTab = 5),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // 3. Nội dung từng tab
          Expanded(
            child: _loading
                ? Center(
                    child: CircularProgressIndicator(color: colors.ink),
                  )
                : _error != null &&
                        _orders.isEmpty &&
                        _products.isEmpty &&
                        _categories.isEmpty &&
                        _users.isEmpty
                    ? EmptyState(
                        icon: AppIcons.info,
                        title: 'Không thể tải dữ liệu quản trị',
                        subtitle: _error!,
                        actionLabel: 'Thử lại',
                        onAction: _loadData,
                      )
                    : switch (_sectionTab) {
                        0 => _buildOrdersTab(),
                        1 => _buildProductsTab(),
                        2 => _buildCategoriesTab(),
                        3 => _buildRevenueTab(),
                        4 => _buildReviewsTab(),
                        _ => _buildUsersTab(),
                      },
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab() {
    final colors = context.colors;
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
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
          child: TextField(
            onChanged: (v) => setState(() => _orderQuery = v),
            decoration: const InputDecoration(
              hintText: 'Tìm mã đơn (#), tên hoặc SĐT người nhận...',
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
                        color: selected ? colors.ink : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected ? colors.ink : colors.textSecondary,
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
            color: colors.ink,
            onRefresh: _loadData,
            child: orders.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 60),
                      _ordersError != null
                          ? EmptyState(
                              icon: AppIcons.info,
                              title: 'Không thể tải đơn hàng',
                              subtitle: _ordersError!,
                              actionLabel: 'Thử lại',
                              onAction: _loadData,
                            )
                          : const EmptyState(
                              icon: AppIcons.orders,
                              title: 'Không có đơn hàng nào',
                              subtitle: 'Không tìm thấy đơn hàng khớp bộ lọc.',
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
                                      Expanded(
                                        child: Text(
                                          '#${order.orderId}  •  ${order.receiverName}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: [
                                              FontFeature.tabularFigures()
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      OrderStatusPill(status: order.status),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    '${order.receiverPhone}  •  ${AppFormatters.formatDateTime(order.orderDate)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${order.totalQuantity} sản phẩm  •  ${order.paymentMethod == 'BANK_TRANSFER' ? 'Chuyển khoản' : 'COD'}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: colors.textSecondary,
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
                                          side: BorderSide(
                                            color: colors.hairline,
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
    final colors = context.colors;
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
            color: colors.ink,
            onRefresh: _loadData,
            child: products.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 60),
                      _productsError != null
                          ? EmptyState(
                              icon: AppIcons.info,
                              title: 'Không thể tải sản phẩm',
                              subtitle: _productsError!,
                              actionLabel: 'Thử lại',
                              onAction: _loadData,
                            )
                          : const EmptyState(
                              icon: AppIcons.package,
                              title: 'Không tìm thấy sản phẩm',
                              subtitle:
                                  'Thử từ khoá khác hoặc thêm sản phẩm mới.',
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
                                                ? colors.textPrimary
                                                : colors.textMuted,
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
                                              color: colors.hairline,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                          child: Text(
                                            'Đang ẩn',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: colors.textSecondary,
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
                                              : colors.textSecondary,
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
                                    ? colors.textSecondary
                                    : colors.textMuted,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Chỉnh sửa',
                              onPressed: () => _openProductForm(product: p),
                              icon: Icon(
                                AppIcons.edit,
                                size: 17,
                                color: colors.ink,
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

  Widget _buildCategoriesTab() {
    final colors = context.colors;
    final productCounts = <int, int>{};
    for (final p in _products) {
      productCounts[p.categoryId] = (productCounts[p.categoryId] ?? 0) + 1;
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_categories.length} danh mục sản phẩm',
                style: TextStyle(fontSize: 13, color: colors.textSecondary),
              ),
              SizedBox(
                height: 38,
                child: ElevatedButton.icon(
                  onPressed: () => _openCategoryForm(),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(AppIcons.plus, size: 15),
                  label: const Text(
                    'Thêm danh mục',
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
            color: colors.ink,
            onRefresh: _loadData,
            child: _categories.isEmpty
                ? ListView(
                    children: const [
                      SizedBox(height: 60),
                      EmptyState(
                        icon: AppIcons.layers,
                        title: 'Chưa có danh mục',
                        subtitle: 'Nhấn "Thêm danh mục" để tạo nhóm sản phẩm mới.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      final count = productCounts[cat.categoryId] ?? 0;
                      final isBusy = _busyCategoryIds.contains(cat.categoryId);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        cat.categoryName,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                      _UserBadge(
                                        label: cat.groupType,
                                        color: colors.textSecondary,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    cat.description.isNotEmpty
                                        ? '$count sản phẩm  •  ${cat.description}'
                                        : '$count sản phẩm',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Sửa danh mục',
                              onPressed: isBusy
                                  ? null
                                  : () => _openCategoryForm(category: cat),
                              icon: Icon(
                                AppIcons.edit,
                                size: 17,
                                color: colors.ink,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Xoá danh mục',
                              onPressed: isBusy
                                  ? null
                                  : () => _deleteCategory(cat),
                              icon: const Icon(
                                AppIcons.trash,
                                size: 17,
                                color: AppColors.saleRed,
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

  Widget _buildRevenueTab() {
    final colors = context.colors;
    final maxRevenue = _dailyRevenue.fold<int>(
      0,
      (m, e) => e.dailyRevenue > m ? e.dailyRevenue : m,
    );
    final totalPeriodRevenue = _dailyRevenue.fold<int>(
      0,
      (s, e) => s + e.dailyRevenue,
    );
    final totalCompletedOrders = _dailyRevenue.fold<int>(
      0,
      (s, e) => s + e.completedOrders,
    );

    return RefreshIndicator(
      color: colors.ink,
      onRefresh: _loadData,
      child: _dailyRevenue.isEmpty
          ? ListView(
              children: [
                const SizedBox(height: 60),
                _revenueError != null
                    ? EmptyState(
                        icon: AppIcons.info,
                        title: 'Không thể tải báo cáo doanh thu',
                        subtitle: _revenueError!,
                        actionLabel: 'Thử lại',
                        onAction: _loadData,
                      )
                    : const EmptyState(
                        icon: AppIcons.barChart,
                        title: 'Chưa có doanh thu hoàn thành',
                        subtitle:
                            'Doanh thu theo ngày sẽ hiển thị khi có đơn hàng Hoàn thành.',
                      ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: _dailyRevenue.length + 1,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.subtle,
                        border: Border.all(color: colors.hairline),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_dailyRevenue.length} ngày gần nhất',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppFormatters.formatVnd(totalPeriodRevenue),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            '$totalCompletedOrders đơn hoàn thành',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final item = _dailyRevenue[index - 1];
                final ratio =
                    maxRevenue > 0 ? item.dailyRevenue / maxRevenue : 0.0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            item.date != null
                                ? AppFormatters.formatDate(item.date!)
                                : '--/--/----',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            AppFormatters.formatVnd(item.dailyRevenue),
                            style: AppTypography.priceRegular,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: ratio.clamp(0.04, 1.0),
                                minHeight: 6,
                                backgroundColor: colors.subtle,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(colors.ink),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${item.completedOrders} đơn',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildReviewsTab() {
    final colors = context.colors;
    final productNames = {
      for (final p in _products) p.productId: p.productName,
    };

    return RefreshIndicator(
      color: colors.ink,
      onRefresh: _loadData,
      child: _reviews.isEmpty
          ? ListView(
              children: [
                const SizedBox(height: 60),
                _reviewsError != null
                    ? EmptyState(
                        icon: AppIcons.info,
                        title: 'Không thể tải đánh giá',
                        subtitle: _reviewsError!,
                        actionLabel: 'Thử lại',
                        onAction: _loadData,
                      )
                    : const EmptyState(
                        icon: AppIcons.star,
                        title: 'Chưa có đánh giá nào',
                        subtitle:
                            'Đánh giá từ khách hàng đã mua sẽ hiển thị tại đây.',
                      ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _reviews.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final r = _reviews[index];
                final isBusy = _busyReviewIds.contains(r.reviewId);
                final productName =
                    productNames[r.productId] ?? 'Sản phẩm #${r.productId}';
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              productName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${r.displayAuthor}  •  Đơn #${r.orderId}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ...List.generate(
                                  5,
                                  (i) => Icon(
                                    AppIcons.starFill,
                                    size: 12,
                                    color: i < r.rating
                                        ? AppColors.warningAmber
                                        : colors.hairline,
                                  ),
                                ),
                              ],
                            ),
                            if (r.comment.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                r.comment,
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text(
                              AppFormatters.formatDateTime(r.createdAt),
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Xoá đánh giá',
                        onPressed: isBusy ? null : () => _deleteReview(r),
                        icon: const Icon(
                          AppIcons.trash,
                          size: 17,
                          color: AppColors.saleRed,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _buildUsersTab() {
    final colors = context.colors;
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
                        color: selected ? colors.ink : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                      color: selected ? colors.ink : colors.textSecondary,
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
            color: colors.ink,
            onRefresh: _loadData,
            child: users.isEmpty
                ? ListView(
                    children: [
                      const SizedBox(height: 60),
                      _usersError != null
                          ? EmptyState(
                              icon: AppIcons.info,
                              title: 'Không thể tải tài khoản',
                              subtitle: _usersError!,
                              actionLabel: 'Thử lại',
                              onAction: _loadData,
                            )
                          : const EmptyState(
                              icon: AppIcons.user,
                              title: 'Không tìm thấy tài khoản',
                              subtitle:
                                  'Chưa có tài khoản nào khớp bộ lọc hiện tại.',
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
                                    color: colors.surface,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: u.active
                                          ? colors.hairline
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
                                          ? colors.ink
                                          : colors.textMuted,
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
                                                  ? colors.textPrimary
                                                  : colors.textMuted,
                                            ),
                                          ),
                                          if (u.isAdmin)
                                            _UserBadge(
                                              label: 'ADMIN',
                                              color: colors.ink,
                                            ),
                                          if (!u.active)
                                            const _UserBadge(
                                              label: 'BỊ KHOÁ',
                                              color: AppColors.saleRed,
                                            ),
                                          if (isSelf)
                                            _UserBadge(
                                              label: 'BẠN',
                                              color: colors.textSecondary,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '@${u.username}'
                                        '${u.phone.isNotEmpty ? '  •  ${u.phone}' : ''}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: colors.textSecondary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ],
                                        ),
                                      ),
                                      if (u.email.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          u.email,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                      if (u.address.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          u.address,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: colors.textMuted,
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
                                                side: BorderSide(
                                                  color: colors.hairline,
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
                                          foregroundColor: colors.ink,
                                          side: BorderSide(
                                            color: colors.hairline,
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
    final colors = context.colors;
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
              style: TextStyle(
                fontSize: 14.5,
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
                color: colors.textSecondary,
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
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? colors.ink : Colors.transparent,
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
            color: selected ? colors.ink : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}
