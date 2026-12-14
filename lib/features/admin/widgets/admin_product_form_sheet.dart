import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/app_icons.dart';
import 'package:simmen_mobile/core/network/storage_service.dart';
import 'package:simmen_mobile/core/theme/app_typography.dart';
import 'package:simmen_mobile/core/utils/validators.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/features/admin/data/admin_repository.dart';
import 'package:simmen_mobile/features/catalog/models/category.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';

/// BottomSheet Thêm mới / Chỉnh sửa sản phẩm kèm upload ảnh lên Supabase Storage
class AdminProductFormSheet extends StatefulWidget {
  final Product? product;
  final List<Category> categories;

  const AdminProductFormSheet({
    super.key,
    this.product,
    required this.categories,
  });

  @override
  State<AdminProductFormSheet> createState() => _AdminProductFormSheetState();
}

class _AdminProductFormSheetState extends State<AdminProductFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _originalPriceCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _sizeListCtrl;
  late final TextEditingController _imageCtrl;
  late final TextEditingController _descCtrl;

  late int _categoryId;
  late bool _isNewArrival;
  late bool _isClearance;
  late bool _active;

  Uint8List? _pickedBytes;
  bool _uploadingImage = false;
  bool _saving = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    _nameCtrl = TextEditingController(text: p?.productName ?? '');
    _priceCtrl = TextEditingController(text: p != null ? '${p.price}' : '');
    _originalPriceCtrl = TextEditingController(
      text: p?.originalPrice != null ? '${p!.originalPrice}' : '',
    );
    _stockCtrl = TextEditingController(text: p != null ? '${p.stock}' : '20');
    _sizeListCtrl = TextEditingController(text: p?.sizeList ?? 'M,L,XL,XXL');
    _imageCtrl = TextEditingController(text: p?.image ?? '');
    _descCtrl = TextEditingController(text: p?.description ?? '');

    _categoryId = p?.categoryId ??
        (widget.categories.isNotEmpty ? widget.categories.first.categoryId : 1);
    if (widget.categories.isNotEmpty &&
        !widget.categories.any((c) => c.categoryId == _categoryId)) {
      _categoryId = widget.categories.first.categoryId;
    }

    _isNewArrival = p?.isNewArrival ?? true;
    _isClearance = p?.isClearance ?? false;
    _active = p?.active ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _originalPriceCtrl.dispose();
    _stockCtrl.dispose();
    _sizeListCtrl.dispose();
    _imageCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  String _resolveMimeType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  String _resolveExtension(String mimeType) {
    if (mimeType == 'image/png') return 'png';
    if (mimeType == 'image/webp') return 'webp';
    return 'jpg';
  }

  Future<void> _pickAndUploadImage() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final mimeType = picked.mimeType ?? _resolveMimeType(picked.name);
      final ext = _resolveExtension(mimeType);
      final fileName = 'smn_${DateTime.now().millisecondsSinceEpoch}.$ext';

      if (!mounted) return;
      setState(() {
        _pickedBytes = bytes;
        _uploadingImage = true;
      });

      final uploadRes = await StorageService.uploadProductImage(
        bytes: bytes,
        fileName: fileName,
        contentType: mimeType,
      );

      if (!mounted) return;
      setState(() => _uploadingImage = false);

      if (uploadRes.success && uploadRes.data != null) {
        setState(() {
          _imageCtrl.text = uploadRes.data!;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã tải ảnh lên Supabase Storage!'),
            backgroundColor: AppColors.ink,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(uploadRes.message),
            backgroundColor: AppColors.saleRed,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploadingImage = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không thể mở thư viện ảnh trên thiết bị.'),
          backgroundColor: AppColors.saleRed,
        ),
      );
    }
  }

  Future<void> _submit() async {
    if (_uploadingImage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chờ tải ảnh lên hoàn tất.')),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
    final originalRaw = _originalPriceCtrl.text.trim();
    final originalPrice =
        originalRaw.isEmpty ? null : int.tryParse(originalRaw);
    final stock = int.tryParse(_stockCtrl.text.trim()) ?? 0;

    if (originalPrice != null && originalPrice < price) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Giá gốc phải lớn hơn hoặc bằng giá bán.'),
          backgroundColor: AppColors.saleRed,
        ),
      );
      return;
    }

    setState(() => _saving = true);

    final res = await AdminRepository.saveProduct(
      productId: widget.product?.productId,
      productName: _nameCtrl.text,
      price: price,
      originalPrice: originalPrice,
      stock: stock,
      sizeList: _sizeListCtrl.text,
      image: _imageCtrl.text,
      description: _descCtrl.text,
      categoryId: _categoryId,
      isNewArrival: _isNewArrival,
      isClearance: _isClearance,
      active: _active,
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (res.success) {
      Navigator.pop(context, res.data);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: AppColors.saleRed,
        ),
      );
    }
  }

  Widget _buildImagePreview() {
    if (_pickedBytes != null) {
      return Image.memory(_pickedBytes!, fit: BoxFit.cover);
    }
    final currentUrl = _imageCtrl.text.trim();
    if (currentUrl.isNotEmpty) {
      return AppImage(path: currentUrl, fit: BoxFit.cover);
    }
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.imagePlus, size: 22, color: AppColors.textMuted),
          SizedBox(height: 4),
          Text(
            'Chưa có ảnh',
            style: TextStyle(fontSize: 10.5, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.88;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing ? 'CHỈNH SỬA SẢN PHẨM' : 'THÊM SẢN PHẨM MỚI',
                    style: AppTypography.sectionTitle,
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(AppIcons.close, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Khu vực chọn & upload ảnh lên Supabase Storage
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 84,
                    height: 106,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      border: Border.all(color: AppColors.hairline),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildImagePreview(),
                        if (_uploadingImage)
                          Container(
                            color: Colors.white.withValues(alpha: 0.78),
                            alignment: Alignment.center,
                            child: const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.ink,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton.icon(
                          onPressed:
                              _uploadingImage ? null : _pickAndUploadImage,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.ink,
                            side: const BorderSide(color: AppColors.hairline),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(2),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          icon: const Icon(AppIcons.upload, size: 15),
                          label: Text(
                            _uploadingImage
                                ? 'Đang tải ảnh lên...'
                                : 'Chọn ảnh từ máy',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Ảnh tải lên sẽ tự động lưu vào bucket "products" trên Supabase Storage.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _imageCtrl,
                validator: (v) =>
                    AppValidators.requiredField(v, 'đường dẫn ảnh sản phẩm'),
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'URL ảnh sản phẩm (Supabase Storage) *',
                  hintText: 'https://.../products/smn_01.jpg',
                ),
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _nameCtrl,
                validator: (v) =>
                    AppValidators.requiredField(v, 'tên sản phẩm'),
                decoration: const InputDecoration(labelText: 'Tên sản phẩm *'),
              ),
              const SizedBox(height: 12),

              if (widget.categories.isNotEmpty) ...[
                DropdownButtonFormField<int>(
                  initialValue: _categoryId,
                  decoration: const InputDecoration(labelText: 'Danh mục *'),
                  items: widget.categories
                      .map(
                        (c) => DropdownMenuItem<int>(
                          value: c.categoryId,
                          child: Text(c.categoryName),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _categoryId = val);
                  },
                ),
                const SizedBox(height: 12),
              ],

              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final raw = v?.trim() ?? '';
                        final n = int.tryParse(raw);
                        if (n == null || n < 0) return 'Giá không hợp lệ';
                        return null;
                      },
                      decoration: const InputDecoration(labelText: 'Giá bán (đ) *'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _originalPriceCtrl,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final raw = v?.trim() ?? '';
                        if (raw.isEmpty) return null;
                        final n = int.tryParse(raw);
                        if (n == null || n < 0) return 'Giá gốc không hợp lệ';
                        return null;
                      },
                      decoration:
                          const InputDecoration(labelText: 'Giá gốc (tùy chọn)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _stockCtrl,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '');
                        if (n == null || n < 0) return 'Số lượng >= 0';
                        return null;
                      },
                      decoration: const InputDecoration(labelText: 'Tồn kho *'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _sizeListCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Size',
                        hintText: 'M,L,XL,XXL',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Mô tả chi tiết sản phẩm',
                ),
              ),
              const SizedBox(height: 14),

              const Divider(height: 1),
              _FlagToggleRow(
                label: 'Sản phẩm mới về (New Arrival)',
                value: _isNewArrival,
                onChanged: (v) => setState(() => _isNewArrival = v),
              ),
              const Divider(height: 1),
              _FlagToggleRow(
                label: 'Nhãn xả hàng (Clearance)',
                value: _isClearance,
                onChanged: (v) => setState(() => _isClearance = v),
              ),
              const Divider(height: 1),
              _FlagToggleRow(
                label: 'Hiển thị mở bán (Active)',
                value: _active,
                onChanged: (v) => setState(() => _active = v),
              ),
              const Divider(height: 1),
              const SizedBox(height: 18),

              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: (_saving || _uploadingImage) ? null : _submit,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isEditing ? 'LƯU THAY ĐỔI' : 'THÊM SẢN PHẨM'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlagToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _FlagToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Switch(
              value: value,
              activeThumbColor: AppColors.pureWhite,
              activeTrackColor: AppColors.ink,
              inactiveThumbColor: AppColors.textSecondary,
              inactiveTrackColor: AppColors.hairline,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
