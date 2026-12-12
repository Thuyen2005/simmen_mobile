import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmen_mobile/core/config/supabase_config.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/widgets/simmen_logo.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('AppFormatters.md5Hash khớp mật khẩu mẫu và định dạng VNĐ chuẩn', () {
    expect(
      AppFormatters.md5Hash('123'),
      '202cb962ac59075b964b07152d234b70',
    );
    expect(AppFormatters.formatVnd(399000), '399.000đ');
  });

  test('CartController phân biệt sản phẩm theo size và tính Freeship >= 500.000đ', () {
    SharedPreferences.setMockInitialValues({});
    final cart = CartController.instance;
    cart.clear();

    final product = Product(
      productId: 1,
      productName: 'SMN 001 Áo Polo Pique Đen Cổ Điển',
      price: 399000,
      stock: 5,
      image: SupabaseConfig.productImageUrl('smn_01.jpg'),
      categoryId: 1,
    );

    expect(cart.addItem(product, size: 'M', quantity: 1), isNull);
    expect(cart.addItem(product, size: 'L', quantity: 1), isNull);
    expect(cart.items.value.length, 2);
    expect(cart.totalCount, 2);
    expect(cart.subtotal, 798000);
    expect(cart.shippingFee, 0);

    cart.removeItem(1);
    expect(cart.subtotal, 399000);
    expect(cart.shippingFee, 30000);

    expect(cart.addItem(product, size: 'M', quantity: 10), isNotNull);
  });

  test('CartController kiểm tra tồn kho gộp chung giữa nhiều size', () {
    SharedPreferences.setMockInitialValues({});
    final cart = CartController.instance;
    cart.clear();

    final product = Product(
      productId: 99,
      productName: 'SMN 099 Áo Khoác Test',
      price: 550000,
      stock: 5,
      image: SupabaseConfig.productImageUrl('smn_01.jpg'),
      categoryId: 6,
    );

    expect(cart.addItem(product, size: 'M', quantity: 3), isNull);
    expect(cart.addItem(product, size: 'L', quantity: 2), isNull);
    expect(cart.totalCount, 5);

    // Vượt tổng tồn kho 5 khi cộng gộp các size
    expect(cart.addItem(product, size: 'XL', quantity: 1), isNotNull);
    expect(cart.updateQuantity(0, 1), isNotNull);
    expect(cart.totalCount, 5);
  });

  test('OrderModel.groupFromViewRows gom nhóm chi tiết đơn hàng đúng', () {
    final rows = [
      {
        'order_id': 1,
        'user_id': 2,
        'order_date': '2026-12-01T10:00:00Z',
        'receiver_name': 'Hoàng Thuyên',
        'receiver_phone': '0349901691',
        'shipping_address': '45 Lê Lợi, TP. Huế',
        'total_amount': 1297000,
        'shipping_fee': 0,
        'payment_method': 'COD',
        'status': 2,
        'detail_id': 1,
        'product_id': 1,
        'product_name': 'SMN 001 Áo Polo Pique Đen Cổ Điển',
        'image': SupabaseConfig.productImageUrl('smn_01.jpg'),
        'size': 'L',
        'quantity': 2,
        'unit_price': 399000,
        'sub_total': 798000,
      },
      {
        'order_id': 1,
        'user_id': 2,
        'order_date': '2026-12-01T10:00:00Z',
        'receiver_name': 'Hoàng Thuyên',
        'receiver_phone': '0349901691',
        'shipping_address': '45 Lê Lợi, TP. Huế',
        'total_amount': 1297000,
        'shipping_fee': 0,
        'payment_method': 'COD',
        'status': 2,
        'detail_id': 2,
        'product_id': 13,
        'product_name': 'SMN 013 Quần Tây Nam Sidetab Đen Tuyền',
        'image': SupabaseConfig.productImageUrl('smn_19.jpg'),
        'size': 'L',
        'quantity': 1,
        'unit_price': 499000,
        'sub_total': 499000,
      },
    ];

    final orders = OrderModel.groupFromViewRows(rows);
    expect(orders.length, 1);
    expect(orders.first.items.length, 2);
    expect(orders.first.totalQuantity, 3);
    expect(orders.first.statusLabel, 'Hoàn thành');
  });

  testWidgets('SimmenLogo hiển thị đúng biểu tượng SimmenMark và chữ SIMMEN', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: SimmenLogo())),
      ),
    );
    expect(find.byType(SimmenMark), findsOneWidget);
    expect(find.text('SIMMEN'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SimmenLogo(stacked: true, showSubtitle: true),
          ),
        ),
      ),
    );
    expect(find.byType(SimmenMark), findsOneWidget);
    expect(find.text('SIMMEN'), findsOneWidget);
    expect(find.text('ESSENTIAL MENSWEAR'), findsOneWidget);
  });

  test('WishlistController toggle và lưu trạng thái yêu thích', () async {
    SharedPreferences.setMockInitialValues({});
    final wishlist = WishlistController.instance;
    await wishlist.init();
    await wishlist.clear();

    expect(wishlist.count, 0);
    expect(wishlist.isFavorite(1), isFalse);

    await wishlist.toggle(1, haptic: false);
    expect(wishlist.isFavorite(1), isTrue);
    expect(wishlist.count, 1);

    await wishlist.toggle(5, haptic: false);
    expect(wishlist.count, 2);

    await wishlist.toggle(1, haptic: false);
    expect(wishlist.isFavorite(1), isFalse);
    expect(wishlist.count, 1);

    await wishlist.init();
    expect(wishlist.isFavorite(5), isTrue);
    expect(wishlist.isFavorite(1), isFalse);
  });

  test('SupabaseConfig.productImageUrl trả về đúng đường dẫn Supabase Storage', () {
    expect(
      SupabaseConfig.productImageUrl('smn_01.jpg'),
      'https://booffywtuvospjipylpg.supabase.co/storage/v1/object/public/products/smn_01.jpg',
    );
  });
}
