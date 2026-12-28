import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/brand_info.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/catalog/data/review_repository.dart';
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
  Set<int> _reviewedProductIds = {};

  @override
  void initState() {
    super.initState();
    _order = widget.order;
    if (_order.status == 2) {
      _loadReviewedProducts();
    }
  }

  Future<void> _loadReviewedProducts() async {
    final user = AuthSession.instance.user;
    if (user == null || user.userId != _order.userId) return;
    final ids = await ReviewRepository.getReviewedProductIdsForOrder(
      orderId: _order.orderId,
      userId: user.userId,
    );
    if (mounted) {
      setState(() => _reviewedProductIds = ids);
    }
  }

  Future<void> _openReviewSheet(OrderDetailItem item) async {
    final user = AuthSession.instance.user;
    if (user == null) return;

    int selectedRating = 5;
    final commentCtrl = TextEditingController();
    bool submitting = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final sColors = ctx.colors;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ĐÁNH GIÁ SẢN PHẨM',
                  style: AppTypography.sectionTitle,
                ),
                const SizedBox(height: 6),
                Text(
                  item.productName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (index) {
                    final starVal = index + 1;
                    final active = starVal <= selectedRating;
                    return IconButton(
                      onPressed: () =>
                          setSheetState(() => selectedRating = starVal),
                      icon: Icon(
                        active ? AppIcons.starFill : AppIcons.star,
                        size: 28,
                        color: active
                            ? const Color(0xFFD97706)
                            : sColors.textMuted,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: commentCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Nhận xét của bạn về chất vải, form dáng...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setSheetState(() => submitting = true);
                            final res = await ReviewRepository.submitReview(
                              productId: item.productId,
                              userId: user.userId,
                              orderId: _order.orderId,
                              rating: selectedRating,
                              comment: commentCtrl.text,
                            );
                            if (!ctx.mounted) return;
                            setSheetState(() => submitting = false);
                            if (res.success) {
                              Navigator.pop(ctx, true);
                            } else {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    res.message,
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  backgroundColor: AppColors.saleRed,
                                ),
                              );
                            }
                          },
                    child: submitting
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: sColors.onInk,
                            ),
                          )
                        : const Text('GỬI ĐÁNH GIÁ'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    commentCtrl.dispose();
    if (submitted == true && mounted) {
      setState(() {
        _reviewedProductIds = {..._reviewedProductIds, item.productId};
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Cảm ơn bạn đã đánh giá sản phẩm!'),
          backgroundColor: context.colors.ink,
        ),
      );
    }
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
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.saleRed,
              foregroundColor: Colors.white,
            ),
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
          backgroundColor: context.colors.ink,
        ),
      );
      Navigator.pop(context, true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.message,
            style: const TextStyle(color: Colors.white),
          ),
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
                    style: TextStyle(
                      fontSize: 12,
                      color: context.colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _InfoRow('Người nhận', _order.receiverName),
                  _InfoRow('Số điện thoại', _order.receiverPhone),
                  _InfoRow('Địa chỉ', _order.shippingAddress),
                  _InfoRow('Thanh toán', _order.paymentMethodLabel),
                  if (_order.note.isNotEmpty) _InfoRow('Ghi chú', _order.note),
                  if (_order.paymentMethod == 'BANK_TRANSFER' &&
                      _order.status == 0) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.colors.subtle,
                        border: Border.all(color: context.colors.hairline),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            color: Colors.white,
                            child: AppImage(
                              path: BrandInfo.vietQrUrl(
                                amount: _order.totalAmount,
                                addInfo: 'SIMMEN DH${_order.orderId}',
                              ),
                              width: 88,
                              height: 88,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'MÃ VIETQR THANH TOÁN',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${BrandInfo.bankName} • ${BrandInfo.bankAccountNumberDisplay}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Nội dung: SIMMEN DH${_order.orderId}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: context.colors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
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
                      final canReview = _order.status == 2 &&
                          AuthSession.instance.user?.userId == _order.userId;
                      final alreadyReviewed =
                          _reviewedProductIds.contains(item.productId);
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
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: context.colors.textSecondary,
                                  ),
                                ),
                                if (canReview) ...[
                                  const SizedBox(height: 6),
                                  alreadyReviewed
                                      ? const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              AppIcons.checkCircleFill,
                                              size: 13,
                                              color: AppColors.successGreen,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'Đã đánh giá',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.successGreen,
                                              ),
                                            ),
                                          ],
                                        )
                                      : GestureDetector(
                                          onTap: () => _openReviewSheet(item),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: context.colors.ink,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  AppIcons.star,
                                                  size: 12,
                                                  color: context.colors.ink,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Đánh giá',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: context.colors.ink,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                ],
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
                      Text(
                        'Phí vận chuyển',
                        style: TextStyle(
                          fontSize: 13,
                          color: context.colors.textSecondary,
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
              style: TextStyle(
                color: context.colors.textSecondary,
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

    final colors = context.colors;
    return Row(
      children: List.generate(steps.length * 2 - 1, (index) {
          if (index.isOdd) {
            final leftStep = index ~/ 2;
            final active = leftStep < currentStep;
            return Expanded(
              child: Container(
                height: 1,
                margin: const EdgeInsets.only(bottom: 18),
                color: active ? colors.ink : colors.hairline,
              ),
            );
          }

          final stepIdx = index ~/ 2;
          final step = steps[stepIdx];
          final isDone = stepIdx <= currentStep;
          final isFinalCompleted = status == 2 && stepIdx == 2;
          final nodeColor = isFinalCompleted
              ? AppColors.successGreen
              : (isDone ? colors.ink : colors.hairline);

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDone ? nodeColor : colors.surface,
                  border: Border.all(
                    color: isDone ? nodeColor : colors.hairline,
                    width: 1.2,
                  ),
                ),
                child: Icon(
                  step.icon,
                  size: 14,
                  color: isDone
                      ? (isFinalCompleted ? Colors.white : colors.onInk)
                      : colors.textMuted,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                step.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isDone ? FontWeight.w600 : FontWeight.w400,
                  color: isDone ? colors.ink : colors.textMuted,
                ),
              ),
            ],
          );
        }),
    );
  }
}
