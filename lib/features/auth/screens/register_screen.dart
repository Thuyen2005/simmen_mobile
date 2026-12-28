import 'package:flutter/material.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/constants/app_spacing.dart';
import 'package:simmen_mobile/core/utils/validators.dart';
import 'package:simmen_mobile/core/widgets/simmen_logo.dart';
import 'package:simmen_mobile/features/auth/data/auth_repository.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';

/// Màn hình Đăng ký tài khoản mới
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    final result = await AuthRepository.register(
      username: _usernameController.text,
      password: _passwordController.text,
      fullName: _fullNameController.text,
      phone: _phoneController.text,
      email: _emailController.text,
      address: _addressController.text,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: context.colors.ink,
        ),
      );
      Navigator.pop(context, AuthSession.instance.isLoggedIn);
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
    final colors = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: SimmenLogo(fontSize: 17, color: colors.ink),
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
              const Text(
                'ĐĂNG KÝ TÀI KHOẢN',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 22),
              TextFormField(
                controller: _fullNameController,
                validator: (v) => AppValidators.requiredField(v, 'họ và tên'),
                decoration: const InputDecoration(labelText: 'Họ và tên *'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _usernameController,
                validator: (v) => AppValidators.requiredField(v, 'tên đăng nhập'),
                decoration: const InputDecoration(labelText: 'Tên đăng nhập *'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                validator: AppValidators.phone,
                decoration: const InputDecoration(labelText: 'Số điện thoại *'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                validator: AppValidators.email,
                decoration: const InputDecoration(labelText: 'Email *'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _addressController,
                decoration:
                    const InputDecoration(labelText: 'Địa chỉ giao hàng'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscure,
                validator: (v) => AppValidators.password(v, minLength: 6),
                decoration: InputDecoration(
                  labelText: 'Mật khẩu (tối thiểu 6 ký tự) *',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? AppIcons.eyeOff : AppIcons.eye,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleRegister,
                  child: _isLoading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onInk,
                          ),
                        )
                      : const Text('TẠO TÀI KHOẢN'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
