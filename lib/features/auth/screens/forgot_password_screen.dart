import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/validators.dart';
import 'package:simmen_mobile/features/auth/data/auth_repository.dart';

/// Màn hình Khôi phục mật khẩu qua email xác thực của Supabase Auth
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _identifierController.dispose();
    super.dispose();
  }

  Future<void> _handleReset() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final result = await AuthRepository.resetPassword(
      identifier: _identifierController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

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
    if (result.success) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: const Text('QUÊN MẬT KHẨU', style: AppTypography.appBarTitle),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Nhập Email, Số điện thoại hoặc Tên đăng nhập đã đăng ký. Hệ thống sẽ gửi liên kết đặt lại mật khẩu về email của bạn.',
                style: TextStyle(color: colors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _identifierController,
                validator: (v) =>
                    AppValidators.requiredField(v, 'thông tin tài khoản'),
                decoration: const InputDecoration(
                  labelText: 'Email / SĐT / Tên đăng nhập *',
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleReset,
                  child: _isLoading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onInk,
                          ),
                        )
                      : const Text('GỬI LIÊN KẾT ĐẶT LẠI'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
