import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/constants/brand_info.dart';
import 'package:simmen_mobile/core/navigation/app_page_route.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/utils/validators.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/features/auth/screens/login_screen.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';
import 'package:simmen_mobile/features/orders/screens/order_history_screen.dart';

/// Màn hình Thanh toán SIMMEN (tự điền thông tin khách, COD / Chuyển khoản)
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _noteController = TextEditingController();

  String _paymentMethod = 'COD';
  bool _isSubmitting = false;
  bool _editingAddress = true;
  bool _copiedAccount = false;
  Timer? _copiedTimer;

  bool get _hasCompleteAddress =>
      _nameController.text.trim().isNotEmpty &&
      _phoneController.text.trim().isNotEmpty &&
      _addressController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _prefillUser();
  }

  void _prefillUser() {
    final user = AuthSession.instance.user;
    if (user != null) {
      _nameController.text = user.fullName;
      _phoneController.text = user.phone;
      _addressController.text = user.address;
    }
    _editingAddress = !_hasCompleteAddress;
  }

  @override
  void dispose() {
    _copiedTimer?.cancel();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _copyAccountNumber() async {
    await Clipboard.setData(
      const ClipboardData(text: BrandInfo.bankAccountNumber),
    );
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _copiedAccount = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedAccount = false);
    });
  }

  Future<void> _submitOrder() async {
    final cart = CartController.instance;
    if (cart.items.value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Giỏ hàng của bạn đang trống.')),
      );
      return;
    }

    if (!AuthSession.instance.isLoggedIn) {
      final loggedIn = await AppPageRoute.push<bool>(
        context,
        const LoginScreen(),
      );
      if (loggedIn != true || !AuthSession.instance.isLoggedIn) return;
      _prefillUser();
      setState(() {});
    }

    if (!_editingAddress && !_hasCompleteAddress) {
      setState(() => _editingAddress = true);
      return;
    }
    if (_editingAddress && !(_formKey.currentState?.validate() ?? true)) {
      return;
    }

    setState(() => _isSubmitting = true);

    final payloadItems = cart.items.value
        .map(
          (e) => {
            'product_id': e.product.productId,
            'size': e.size,
            'quantity': e.quantity,
          },
        )
        .toList();

    final result = await OrderRepository.createOrder(
      userId: AuthSession.instance.user!.userId,
      receiverName: _nameController.text,
      receiverPhone: _phoneController.text,
      shippingAddress: _addressController.text,
      note: _noteController.text,
      paymentMethod: _paymentMethod,
      items: payloadItems,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result.success) {
      HapticFeedback.mediumImpact();
      final newOrderId = result.data ?? 0;
      final orderTotal = cart.total;
      final isBankTransfer = _paymentMethod == 'BANK_TRANSFER';
      final transferMemo = 'SIMMEN DH$newOrderId';
      cart.clear();

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(AppIcons.checkCircleFill, color: AppColors.successGreen),
              SizedBox(width: 8),
              Text('Đặt hàng thành công'),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Đơn hàng #$newOrderId đã được ghi nhận và đang chờ xác nhận.\nCảm ơn bạn đã lựa chọn SIMMEN.',
                ),
                if (isBankTransfer) ...[
                  const SizedBox(height: 14),
                  Builder(
                    builder: (dialogCtx) {
                      final dColors = dialogCtx.colors;
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: dColors.subtle,
                          border: Border.all(color: dColors.hairline),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'QUÉT MÃ VIETQR ĐỂ THANH TOÁN',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(6),
                              color: Colors.white,
                              child: AppImage(
                                path: BrandInfo.vietQrUrl(
                                  amount: orderTotal,
                                  addInfo: transferMemo,
                                ),
                                width: 170,
                                height: 170,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Số tiền: ${AppFormatters.formatVnd(orderTotal)}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Nội dung CK: $transferMemo',
                              style: TextStyle(
                                fontSize: 12,
                                color: dColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: const Text('Về trang chủ'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                AppPageRoute.pushReplacement(
                  context,
                  const OrderHistoryScreen(),
                );
              },
              child: const Text('Xem đơn hàng'),
            ),
          ],
        ),
      );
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
    final cart = CartController.instance;
    final items = cart.items.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('THANH TOÁN', style: AppTypography.appBarTitle),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: items.isEmpty
          ? const Center(child: Text('Không có sản phẩm để thanh toán.'))
          : SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Tóm tắt sản phẩm trực tiếp trên nền trắng tinh
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TÓM TẮT ĐƠN HÀNG (${cart.totalCount} SẢN PHẨM)',
                            style: AppTypography.microLabel,
                          ),
                          const SizedBox(height: 16),
                          ...items.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                children: [
                                  Badge(
                                    label: Text('${item.quantity}'),
                                    backgroundColor: context.colors.ink,
                                    textColor: context.colors.onInk,
                                    child: AppImage(
                                      path: item.product.image,
                                      width: 50,
                                      height: 64,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.product.productName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w500,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Size ${item.size}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: context.colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.formatVnd(item.lineTotal),
                                    style: AppTypography.priceRegular,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const Divider(height: 18),
                          _Row('Tạm tính', AppFormatters.formatVnd(cart.subtotal)),
                          const SizedBox(height: 6),
                          _Row(
                            'Phí giao hàng',
                            cart.shippingFee == 0
                                ? 'Miễn phí'
                                : AppFormatters.formatVnd(cart.shippingFee),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),

                    // 2. Địa chỉ nhận hàng (thu gọn khi đã đủ thông tin)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'THÔNG TIN GIAO HÀNG',
                                style: AppTypography.microLabel,
                              ),
                              if (!_editingAddress)
                                GestureDetector(
                                  onTap: () =>
                                      setState(() => _editingAddress = true),
                                  child: Text(
                                    'Thay đổi',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: context.colors.ink,
                                    ),
                                  ),
                                )
                              else if (_hasCompleteAddress)
                                GestureDetector(
                                  onTap: () {
                                    if (_formKey.currentState?.validate() ??
                                        false) {
                                      setState(() => _editingAddress = false);
                                    }
                                  },
                                  child: Text(
                                    'Thu gọn',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: context.colors.textSecondary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (!_editingAddress) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: context.colors.surface,
                                border: Border.all(color: context.colors.hairline),
                                borderRadius: BorderRadius.circular(2),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _nameController.text.trim(),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: context.colors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _phoneController.text.trim(),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: context.colors.textSecondary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _addressController.text.trim(),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: context.colors.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _noteController,
                              decoration: const InputDecoration(
                                labelText: 'Ghi chú (không bắt buộc)',
                              ),
                            ),
                          ] else ...[
                            TextFormField(
                              controller: _nameController,
                              validator: (v) => AppValidators.requiredField(
                                v,
                                'tên người nhận',
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Họ tên người nhận *',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              validator: AppValidators.phone,
                              decoration: const InputDecoration(
                                labelText: 'Số điện thoại nhận hàng *',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _addressController,
                              maxLines: 2,
                              validator: (v) => AppValidators.requiredField(
                                v,
                                'địa chỉ giao hàng',
                              ),
                              decoration: const InputDecoration(
                                labelText: 'Địa chỉ giao hàng chi tiết *',
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _noteController,
                              decoration: const InputDecoration(
                                labelText: 'Ghi chú (không bắt buộc)',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Divider(height: 1),

                    // 3. Phương thức thanh toán (radio tối giản tự vẽ)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PHƯƠNG THỨC THANH TOÁN',
                            style: AppTypography.microLabel,
                          ),
                          const SizedBox(height: 12),
                          _PaymentOption(
                            selected: _paymentMethod == 'COD',
                            icon: AppIcons.shipping,
                            title: 'Thanh toán khi nhận hàng (COD)',
                            onTap: () => setState(() => _paymentMethod = 'COD'),
                          ),
                          const SizedBox(height: 8),
                          _PaymentOption(
                            selected: _paymentMethod == 'BANK_TRANSFER',
                            icon: AppIcons.bank,
                            title: 'Chuyển khoản ngân hàng',
                            onTap: () =>
                                setState(() => _paymentMethod = 'BANK_TRANSFER'),
                          ),
                          AnimatedCrossFade(
                            firstChild: const SizedBox(width: double.infinity),
                            secondChild: Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(top: 10),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: context.colors.surface,
                                border: Border.all(color: context.colors.hairline),
                                borderRadius: BorderRadius.circular(2),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        AppIcons.info,
                                        size: 15,
                                        color: context.colors.ink,
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'THÔNG TIN CHUYỂN KHOẢN',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 1.0,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Divider(height: 18),
                                  _BankRow('Ngân hàng', BrandInfo.bankName),
                                  const SizedBox(height: 6),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'Số tài khoản',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: context.colors.textSecondary,
                                        ),
                                      ),
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Text(
                                            BrandInfo.bankAccountNumberDisplay,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              fontFeatures: [
                                                FontFeature.tabularFigures()
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          GestureDetector(
                                            onTap: _copyAccountNumber,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                border: Border.all(
                                                  color: context.colors.hairline,
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(2),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    _copiedAccount
                                                        ? AppIcons.check
                                                        : AppIcons.copy,
                                                    size: 12,
                                                    color: _copiedAccount
                                                        ? AppColors.successGreen
                                                        : context.colors.ink,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    _copiedAccount
                                                        ? 'Đã chép'
                                                        : 'Sao chép',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: _copiedAccount
                                                          ? AppColors
                                                              .successGreen
                                                          : context.colors.ink,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  _BankRow(
                                    'Chủ tài khoản',
                                    BrandInfo.bankAccountHolder,
                                  ),
                                  const SizedBox(height: 6),
                                  _BankRow(
                                    'Số tiền',
                                    AppFormatters.formatVnd(cart.total),
                                  ),
                                  const SizedBox(height: 6),
                                  _BankRow(
                                    'Nội dung',
                                    'SIMMEN ${_phoneController.text.trim().isEmpty ? 'THANHTOAN' : _phoneController.text.trim()}',
                                  ),
                                  const Divider(height: 20),
                                  Center(
                                    child: Column(
                                      children: [
                                        const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(AppIcons.qrCode, size: 15),
                                            SizedBox(width: 6),
                                            Text(
                                              'MÃ VIETQR THANH TOÁN NHANH',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.7,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            border: Border.all(
                                              color: context.colors.hairline,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(2),
                                          ),
                                          child: AppImage(
                                            path: BrandInfo.vietQrUrl(
                                              amount: cart.total,
                                              addInfo:
                                                  'SIMMEN ${_phoneController.text.trim().isEmpty ? 'THANHTOAN' : _phoneController.text.trim()}',
                                            ),
                                            width: 170,
                                            height: 170,
                                            fit: BoxFit.contain,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Mã QR gắn sẵn số tiền & sẽ cập nhật kèm mã đơn sau khi xác nhận',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            crossFadeState: _paymentMethod == 'BANK_TRANSFER'
                                ? CrossFadeState.showSecond
                                : CrossFadeState.showFirst,
                            duration: const Duration(milliseconds: 220),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: items.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                12,
                AppSpacing.md,
                AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: context.colors.surface,
                border: Border(top: BorderSide(color: context.colors.hairline)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'TỔNG THANH TOÁN',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: context.colors.textSecondary,
                          ),
                        ),
                        Text(
                          AppFormatters.formatVnd(cart.total),
                          style: AppTypography.priceLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                _submitOrder();
                              },
                        child: _isSubmitting
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: context.colors.onInk,
                                ),
                              )
                            : const Text('HOÀN TẤT ĐƠN HÀNG'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;

  const _Row(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: colors.textSecondary)),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _PaymentOption extends StatelessWidget {
  final bool selected;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  const _PaymentOption({
    required this.selected,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(
            color: selected ? colors.ink : colors.hairline,
            width: selected ? 1.2 : 0.9,
          ),
          borderRadius: BorderRadius.circular(2),
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? colors.ink : colors.hairline,
                  width: selected ? 1.5 : 1.0,
                ),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.ink,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Icon(icon, size: 18, color: colors.ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BankRow extends StatelessWidget {
  final String label;
  final String value;

  const _BankRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colors.ink,
            ),
          ),
        ),
      ],
    );
  }
}
