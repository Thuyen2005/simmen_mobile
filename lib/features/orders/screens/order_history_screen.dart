import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/core/widgets/empty_state.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';
import 'package:simmen_mobile/features/orders/screens/order_detail_screen.dart';
import 'package:simmen_mobile/features/orders/widgets/order_status_pill.dart';

/// Màn hình Lịch sử đơn hàng của người dùng
class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  List<OrderModel> _orders = [];
  bool _isLoading = true;
  String? _errorMessage;
  int? _statusFilter;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    final user = AuthSession.instance.user;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }
    setState(() => _isLoading = true);
    final list = await OrderRepository.getMyOrders(user.userId);
    if (!mounted) return;
    setState(() {
      _orders = list;
      _errorMessage = OrderRepository.lastError;
      _isLoading = false;
    });
  }

  Future<void> _cancelOrder(OrderModel order) async {
    final user = AuthSession.instance.user;
    if (user == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Huỷ đơn hàng'),
        content: Text('Bạn muốn huỷ đơn hàng #${order.orderId}?'),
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
            child: const Text('Huỷ đơn'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    final result = await OrderRepository.cancelOrder(
      orderId: order.orderId,
      userId: user.userId,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.message,
          style: TextStyle(
            color: result.success ? context.colors.onInk : Colors.white,
          ),
        ),
        backgroundColor:
            result.success ? context.colors.ink : AppColors.saleRed,
      ),
    );
    if (result.success) _loadOrders();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final filtered = _statusFilter == null
        ? _orders
        : _orders.where((e) => e.status == _statusFilter).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('ĐƠN HÀNG CỦA TÔI', style: AppTypography.appBarTitle),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.hairline)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  _filterBtn('Tất cả', null),
                  _filterBtn('Đơn mới', 0),
                  _filterBtn('Đang giao', 1),
                  _filterBtn('Hoàn thành', 2),
                  _filterBtn('Đã huỷ', 3),
                ],
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? Center(
                    child: CircularProgressIndicator(color: colors.ink),
                  )
                : filtered.isEmpty && _errorMessage != null
                    ? EmptyState(
                        icon: AppIcons.info,
                        title: 'Không thể tải đơn hàng',
                        subtitle: _errorMessage,
                        actionLabel: 'THỬ LẠI',
                        onAction: _loadOrders,
                      )
                    : filtered.isEmpty
                    ? const EmptyState(
                        icon: AppIcons.orders,
                        title: 'Chưa có đơn hàng nào',
                      )
                    : RefreshIndicator(
                        color: colors.ink,
                        onRefresh: _loadOrders,
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final order = filtered[index];
                            final firstItem = order.items.isNotEmpty
                                ? order.items.first
                                : null;
                            return InkWell(
                              onTap: () async {
                                final changed = await AppPageRoute.push<bool>(
                                  context,
                                  OrderDetailScreen(order: order),
                                );
                                if (changed == true) _loadOrders();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '#${order.orderId}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 13.5,
                                                  fontFeatures: [
                                                    FontFeature.tabularFigures()
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                AppFormatters.formatDateTime(
                                                  order.orderDate,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: colors.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OrderStatusPill(status: order.status),
                                      ],
                                    ),
                                    if (firstItem != null) ...[
                                      const SizedBox(height: 14),
                                      Row(
                                        children: [
                                          AppImage(
                                            path: firstItem.image,
                                            width: 52,
                                            height: 68,
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  firstItem.productName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w500,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  order.items.length > 1
                                                      ? 'Size ${firstItem.size}   SL: ${firstItem.quantity} (+${order.items.length - 1} sp)'
                                                      : 'Size ${firstItem.size}   SL: ${firstItem.quantity}',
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
                                            AppFormatters.formatVnd(
                                              firstItem.subTotal,
                                            ),
                                            style: TextStyle(
                                              fontWeight: FontWeight.w500,
                                              fontSize: 12.5,
                                              color: colors.textSecondary,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 14),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        if (order.canCancel)
                                          GestureDetector(
                                            onTap: () => _cancelOrder(order),
                                            child: const Padding(
                                              padding: EdgeInsets.symmetric(
                                                vertical: 2,
                                              ),
                                              child: Text(
                                                'Huỷ đơn',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                  color: AppColors.saleRed,
                                                  decoration:
                                                      TextDecoration.underline,
                                                  decorationColor:
                                                      AppColors.saleRed,
                                                ),
                                              ),
                                            ),
                                          )
                                        else
                                          const SizedBox.shrink(),
                                        Text(
                                          'Tổng: ${AppFormatters.formatVnd(order.totalAmount)}',
                                          style: AppTypography.priceRegular,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _filterBtn(String label, int? statusValue) {
    final colors = context.colors;
    final selected = _statusFilter == statusValue;
    return GestureDetector(
      onTap: () => setState(() => _statusFilter = statusValue),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? colors.ink : Colors.transparent,
              width: 1.8,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? colors.ink : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}
