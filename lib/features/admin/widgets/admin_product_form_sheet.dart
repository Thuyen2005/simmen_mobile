import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:simmen_mobile/core/config/supabase_config.dart';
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
  late final TextEditingController _extraImagesCtrl;
  late final TextEditingController _descCtrl;

  final Map<String, TextEditingController> _sizeStockCtrls = {};
  late int _categoryId;
  late bool _isNewArrival;
  late bool _isClearance;
  late bool _active;

  Uint8List? _pickedBytes;
  bool _uploadingImage = false;
  bool _saving = false;
  String? _errorMessage;
  String? _uploadStatusMessage;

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
    final extraImages = (p?.galleryImages ?? const [])
        .where((e) => e != (p?.image ?? ''))
        .join('\n');
    _extraImagesCtrl = TextEditingController(text: extraImages);
    _descCtrl = TextEditingController(text: p?.description ?? '');

    _syncSizeStockControllers(initialMap: p?.sizeStocks);
    _sizeListCtrl.addListener(_onSizeListChanged);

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
    _sizeListCtrl.removeListener(_onSizeListChanged);
    for (final ctrl in _sizeStockCtrls.values) {
      ctrl.dispose();
    }
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _originalPriceCtrl.dispose();
    _stockCtrl.dispose();
    _sizeListCtrl.dispose();
    _imageCtrl.dispose();
    _extraImagesCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  List<String> get _parsedSizes => _sizeListCtrl.text
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toSet()
      .toList();

  void _onSizeListChanged() {
    setState(() {
      _syncSizeStockControllers();
    });
  }

  void _syncSizeStockControllers({Map<String, int>? initialMap}) {
    final sizes = _parsedSizes;
    final defaultMap = initialMap ??
        Product.distributeStock(
          sizes,
          int.tryParse(_stockCtrl.text.trim()) ?? 20,
        );

    final toRemove =
        _sizeStockCtrls.keys.where((k) => !sizes.contains(k)).toList();
    for (final k in toRemove) {
      _sizeStockCtrls.remove(k)?.dispose();
    }

    for (final size in sizes) {
      if (!_sizeStockCtrls.containsKey(size)) {
        final qty = defaultMap[size] ?? 5;
        final ctrl = TextEditingController(text: '$qty');
        ctrl.addListener(_recalculateTotalStock);
        _sizeStockCtrls[size] = ctrl;
      }
    }
    _recalculateTotalStock();
  }

  void _recalculateTotalStock() {
    if (_sizeStockCtrls.isEmpty) return;
    final total = _sizeStockCtrls.values.fold<int>(
      0,
      (sum, ctrl) => sum + (int.tryParse(ctrl.text.trim()) ?? 0),
    );
    if (_stockCtrl.text != '$total') {
      _stockCtrl.text = '$total';
    }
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
        _errorMessage = null;
        _uploadStatusMessage = null;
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
          _uploadStatusMessage = 'Đã tải ảnh lên Supabase Storage!';
        });
      } else {
        setState(() {
          _errorMessage = uploadRes.message;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _uploadingImage = false;
        _errorMessage = 'Không thể mở thư viện ảnh trên thiết bị.';
      });
    }
  }

  Future<void> _submit() async {
    if (_uploadingImage) {
      setState(() => _errorMessage = 'Vui lòng chờ tải ảnh lên hoàn tất.');
      return;
    }
    if (widget.categories.isEmpty) {
      setState(() {
        _errorMessage =
            'Chưa có danh mục sản phẩm. Vui lòng tạo danh mục trước khi thêm sản phẩm.';
      });
      return;
    }
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
    final originalRaw = _originalPriceCtrl.text.trim();
    final originalPrice =
        originalRaw.isEmpty ? null : int.tryParse(originalRaw);
    final sizeStocks = <String, int>{};
    for (final size in _parsedSizes) {
      final qty = int.tryParse(_sizeStockCtrls[size]?.text.trim() ?? '') ?? 0;
      sizeStocks[size] = qty < 0 ? 0 : qty;
    }
    final stock = sizeStocks.isNotEmpty
        ? sizeStocks.values.fold<int>(0, (sum, v) => sum + v)
        : (int.tryParse(_stockCtrl.text.trim()) ?? 0);
    final extraImages = _extraImagesCtrl.text
        .split(RegExp(r'[\n,]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (originalPrice != null && originalPrice < price) {
      setState(() {
        _errorMessage = 'Giá gốc phải lớn hơn hoặc bằng giá bán.';
      });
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
      sizeStocks: sizeStocks,
      image: _imageCtrl.text,
      images: extraImages,
      description: _descCtrl.text,
      categoryId: _categoryId,
      isNewArrival: _isNewArrival,
      isClearance: _isClearance,
      active: _active,
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (res.success) {
      final oldImage = widget.product?.image.trim() ?? '';
      final newImage = _imageCtrl.text.trim();
      // Dọn ảnh cũ trên Storage nếu là ảnh Admin từng upload, đã thay mới và không nằm trong ảnh phụ
      if (oldImage.isNotEmpty &&
          oldImage != newImage &&
          !extraImages.contains(oldImage) &&
          oldImage.startsWith(SupabaseConfig.storageBaseUrl) &&
          RegExp(r'/smn_\d{10,}\.\w+$').hasMatch(oldImage)) {
        await StorageService.deleteProductImage(oldImage);
      }
      if (!mounted) return;
      Navigator.pop(context, res.data);
    } else {
      setState(() => _errorMessage = res.message);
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
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.imagePlus, size: 22, color: context.colors.textMuted),
          const SizedBox(height: 4),
          Text(
            'Chưa có ảnh',
            style: TextStyle(fontSize: 10.5, color: context.colors.textMuted),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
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
                      color: colors.surface,
                      border: Border.all(color: colors.hairline),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        _buildImagePreview(),
                        if (_uploadingImage)
                          Container(
                            color: colors.surface.withValues(alpha: 0.78),
                            alignment: Alignment.center,
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.ink,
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
                            foregroundColor: colors.ink,
                            side: BorderSide(color: colors.hairline),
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
                        Text(
                          _uploadStatusMessage ??
                              'Ảnh tải lên sẽ tự động lưu vào bucket "products" trên Supabase Storage.',
                          style: TextStyle(
                            fontSize: 11,
                            color: _uploadStatusMessage != null
                                ? AppColors.successGreen
                                : colors.textSecondary,
                            fontWeight: _uploadStatusMessage != null
                                ? FontWeight.w600
                                : FontWeight.w400,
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
                onChanged: (_) => setState(() {
                  _pickedBytes = null;
                  _uploadStatusMessage = null;
                  _errorMessage = null;
                }),
                decoration: const InputDecoration(
                  labelText: 'URL ảnh chính (Supabase Storage) *',
                  hintText: 'https://.../products/smn_01.jpg',
                ),
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _extraImagesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'URL ảnh phụ cho slide (mỗi dòng 1 URL, tùy chọn)',
                  hintText: 'https://.../smn_02.jpg\nhttps://.../smn_03.jpg',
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
                      readOnly: _sizeStockCtrls.isNotEmpty,
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '');
                        if (n == null || n < 0) return 'Số lượng >= 0';
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText: _sizeStockCtrls.isNotEmpty
                            ? 'Tổng tồn kho (tự tính)'
                            : 'Tồn kho *',
                      ),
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
              if (_parsedSizes.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'Tồn kho chi tiết theo từng size:',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _parsedSizes.map((size) {
                    return SizedBox(
                      width: 74,
                      child: TextFormField(
                        controller: _sizeStockCtrls[size],
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          final n = int.tryParse(v?.trim() ?? '');
                          if (n == null || n < 0) return '>=0';
                          return null;
                        },
                        decoration: InputDecoration(
                          labelText: size,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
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
              const SizedBox(height: 14),
              if (_errorMessage != null) ...[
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
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        AppIcons.info,
                        size: 16,
                        color: AppColors.saleRed,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.saleRed,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: (_saving || _uploadingImage) ? null : _submit,
                  child: _saving
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.onInk,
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
    final colors = context.colors;
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: colors.textPrimary,
                ),
              ),
            ),
            Switch(
              value: value,
              activeThumbColor: colors.onInk,
              activeTrackColor: colors.ink,
              inactiveThumbColor: colors.textSecondary,
              inactiveTrackColor: colors.hairline,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
