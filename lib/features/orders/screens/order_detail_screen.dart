import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';
import 'package:simmen_mobile/features/orders/widgets/order_status_pill.dart';

/// Màn hình Chi tiết đơn hàng
class OrderDetailScreen extends StatefulWidget {
  final OrderModel order;

  const OrderDetailScreen({super.key, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late OrderModel _order;
  bool _isCancelling = false;

  @override
  void initState() {
    super.initState();
    _order = widget.order;
  }

  Future<void> _cancelOrder() async {
    final user = AuthSession.instance.user;
    if (user == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận huỷ đơn'),
        content: Text(
          'Bạn có chắc chắn muốn huỷ đơn hàng #${_order.orderId} không?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Không'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.saleRed),
            child: const Text('Huỷ đơn'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isCancelling = true);

    final result = await OrderRepository.cancelOrder(
      orderId: _order.orderId,
      userId: user.userId,
    );

    if (!mounted) return;
    setState(() => _isCancelling = false);

    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppColors.ink,
        ),
      );
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppColors.saleRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'ĐƠN HÀNG #${_order.orderId}',
          style: AppTypography.appBarTitle,
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: _OrderStatusStepper(status: _order.status),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Mã đơn #${_order.orderId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      OrderStatusPill(status: _order.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Ngày đặt: ${AppFormatters.formatDateTime(_order.orderDate)}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _InfoRow('Người nhận', _order.receiverName),
                  _InfoRow('Số điện thoại', _order.receiverPhone),
                  _InfoRow('Địa chỉ', _order.shippingAddress),
                  _InfoRow('Thanh toán', _order.paymentMethodLabel),
                  if (_order.note.isNotEmpty) _InfoRow('Ghi chú', _order.note),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SẢN PHẨM (${_order.items.length})',
                    style: AppTypography.microLabel,
                  ),
                  const SizedBox(height: 14),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _order.items.length,
                    separatorBuilder: (_, __) => const Divider(height: 22),
                    itemBuilder: (context, index) {
                      final item = _order.items[index];
                      return Row(
                        children: [
                          AppImage(
                            path: item.image,
                            width: 56,
                            height: 74,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.productName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 13.5,
                                    height: 1.32,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Size ${item.size}   SL: ${item.quantity}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            AppFormatters.formatVnd(item.subTotal),
                            style: AppTypography.priceRegular,
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Phí vận chuyển',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        _order.shippingFee == 0
                            ? 'Miễn phí'
                            : AppFormatters.formatVnd(_order.shippingFee),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'TỔNG THANH TOÁN',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        AppFormatters.formatVnd(_order.totalAmount),
                        style: AppTypography.priceLarge,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_order.canCancel &&
                AuthSession.instance.user?.userId == _order.userId)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: _isCancelling ? null : _cancelOrder,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.saleRed,
                      side: const BorderSide(color: AppColors.saleRed),
                    ),
                    child: _isCancelling
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.saleRed,
                            ),
                          )
                        : const Text('HUỶ ĐƠN HÀNG'),
                  ),
                ),
              )
            else
              const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              '$label:',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderStatusStepper extends StatelessWidget {
  final int status;

  const _OrderStatusStepper({required this.status});

  @override
  Widget build(BuildContext context) {
    if (status == 3) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.saleRed.withValues(alpha: 0.06),
          border: Border.all(color: AppColors.saleRed.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(2),
        ),
        child: const Row(
          children: [
            Icon(AppIcons.cancelCircle, color: AppColors.saleRed, size: 18),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Đơn hàng này đã được huỷ.',
                style: TextStyle(
                  color: AppColors.saleRed,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      );
    }

    const steps = [
      (label: 'Đơn mới', icon: AppIcons.orders),
      (label: 'Đang giao', icon: AppIcons.shipping),
      (label: 'Hoàn thành', icon: AppIcons.checkCircle),
    ];
    final currentStep = status.clamp(0, 2);

    return Row(
      children: List.generate(steps.length * 2 - 1, (index) {
          if (index.isOdd) {
            final leftStep = index ~/ 2;
            final active = leftStep < currentStep;
            return Expanded(
              child: Container(
                height: 1,
                margin: const EdgeInsets.only(bottom: 18),
                color: active ? AppColors.ink : AppColors.hairline,
              ),
            );
          }

          final stepIdx = index ~/ 2;
          final step = steps[stepIdx];
          final isDone = stepIdx <= currentStep;
          final isFinalCompleted = status == 2 && stepIdx == 2;
          final nodeColor = isFinalCompleted
              ? AppColors.successGreen
              : (isDone ? AppColors.ink : AppColors.hairline);

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? nodeColor : AppColors.pureWhite,
                  border: Border.all(
                    color: isDone ? nodeColor : AppColors.hairline,
                    width: 1.2,
                  ),
                ),
                child: Icon(
                  step.icon,
                  size: 14,
                  color: isDone ? Colors.white : AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                step.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isDone ? FontWeight.w600 : FontWeight.w400,
                  color: isDone ? AppColors.ink : AppColors.textMuted,
                ),
              ),
            ],
          );
        }),
    );
  }
}
