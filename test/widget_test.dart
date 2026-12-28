import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:simmen_mobile/core/config/supabase_config.dart';
import 'package:simmen_mobile/core/constants/app_colors.dart';
import 'package:simmen_mobile/core/constants/brand_info.dart';
import 'package:simmen_mobile/core/network/dio_client.dart';
import 'package:simmen_mobile/core/theme/app_theme.dart';
import 'package:simmen_mobile/core/theme/theme_controller.dart';
import 'package:simmen_mobile/core/utils/formatters.dart';
import 'package:simmen_mobile/core/utils/validators.dart';
import 'package:simmen_mobile/core/widgets/app_image.dart';
import 'package:simmen_mobile/core/widgets/simmen_logo.dart';
import 'package:simmen_mobile/features/admin/data/admin_repository.dart';
import 'package:simmen_mobile/features/admin/screens/admin_dashboard_screen.dart';
import 'package:simmen_mobile/features/admin/widgets/admin_product_form_sheet.dart';
import 'package:simmen_mobile/features/auth/data/auth_repository.dart';
import 'package:simmen_mobile/features/auth/models/user_model.dart';
import 'package:simmen_mobile/features/auth/screens/login_screen.dart';
import 'package:simmen_mobile/features/auth/services/auth_session.dart';
import 'package:simmen_mobile/features/cart/services/cart_controller.dart';
import 'package:simmen_mobile/features/catalog/data/catalog_repository.dart';
import 'package:simmen_mobile/features/catalog/data/review_repository.dart';
import 'package:simmen_mobile/features/catalog/models/category.dart';
import 'package:simmen_mobile/features/catalog/models/product.dart';
import 'package:simmen_mobile/features/catalog/models/product_review.dart';
import 'package:simmen_mobile/features/catalog/widgets/product_card.dart';
import 'package:simmen_mobile/features/orders/data/order_repository.dart';
import 'package:simmen_mobile/features/orders/models/order_model.dart';
import 'package:simmen_mobile/features/orders/screens/checkout_screen.dart';
import 'package:simmen_mobile/features/profile/screens/profile_screen.dart';
import 'package:simmen_mobile/features/shell/main_shell.dart';
import 'package:simmen_mobile/features/wishlist/services/wishlist_controller.dart';

typedef MockRouteHandler = Future<ResponseBody> Function(RequestOptions options);

class _MockHttpClientAdapter implements HttpClientAdapter {
  final MockRouteHandler handler;
  final List<RequestOptions> requests = [];

  _MockHttpClientAdapter(this.handler);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(Object? body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    DioClient.reset();
    CatalogRepository.invalidateProductsCache();
    CatalogRepository.invalidateCategoriesCache();
    await ThemeController.instance.setThemeMode(ThemeMode.light);
    AppImage.networkImageBuilder = (_, url, width, height, __) => SizedBox(
          key: ValueKey('mock_net_img_$url'),
          width: width,
          height: height,
        );
    await AuthSession.instance.logout();
    CartController.instance.clear(syncRemote: false);
    await WishlistController.instance.clear(syncRemote: false);
  });

  tearDown(() {
    AppImage.networkImageBuilder = null;
    DioClient.reset();
  });

  group('Core utilities & Models', () {
    test('AppFormatters.md5Hash khớp mật khẩu mẫu và định dạng VNĐ chuẩn', () {
      expect(
        AppFormatters.md5Hash('123'),
        '202cb962ac59075b964b07152d234b70',
      );
      expect(AppFormatters.formatVnd(399000), '399.000đ');
    });

    test('AppValidators kiểm tra đầy đủ requiredField, phone, email, password', () {
      expect(AppValidators.requiredField('', 'họ tên'), isNotNull);
      expect(AppValidators.requiredField('   ', 'họ tên'), isNotNull);
      expect(AppValidators.requiredField('Hoàng Thuyên', 'họ tên'), isNull);

      expect(AppValidators.phone(''), isNotNull);
      expect(AppValidators.phone('123456'), isNotNull);
      expect(AppValidators.phone('0349901691'), isNull);

      expect(AppValidators.email(''), isNotNull);
      expect(AppValidators.email('sai-dinh-dang'), isNotNull);
      expect(AppValidators.email('thuyen@gmail.com'), isNull);

      expect(AppValidators.password(''), isNotNull);
      expect(AppValidators.password('12'), isNotNull);
      expect(AppValidators.password('123'), isNull);
      expect(AppValidators.password('12345', minLength: 6), isNotNull);
    });

    test('Product hỗ trợ sizeStocks, galleryImages & phân bổ tồn kho', () {
      final product = Product.fromJson({
        'product_id': 1,
        'product_name': 'SMN 001 Áo Polo Pique',
        'price': 399000,
        'original_price': 499000,
        'stock': 10,
        'size_list': 'M,L,XL',
        'size_stocks': {'M': 2, 'L': 0, 'XL': 3},
        'image': 'https://example.com/main.jpg',
        'images': [
          'https://example.com/main.jpg',
          'https://example.com/side.jpg',
          'https://example.com/back.jpg',
        ],
        'category_id': 1,
      });

      expect(product.effectiveStock, 5);
      expect(product.stockForSize('M'), 2);
      expect(product.stockForSize('L'), 0);
      expect(product.isSizeInStock('L'), isFalse);
      expect(product.isSizeInStock('XL'), isTrue);
      expect(product.galleryImages, [
        'https://example.com/main.jpg',
        'https://example.com/side.jpg',
        'https://example.com/back.jpg',
      ]);

      final distributed = Product.distributeStock(['M', 'L', 'XL', 'XXL'], 10);
      expect(distributed, {'M': 3, 'L': 3, 'XL': 2, 'XXL': 2});
    });

    test('BrandInfo.vietQrUrl tạo URL VietQR động đúng BIN, STK & số tiền', () {
      final url = BrandInfo.vietQrUrl(amount: 429000, addInfo: 'SIMMEN DH15');
      expect(url, contains('https://img.vietqr.io/image/970422-0349901691-compact2.png'));
      expect(url, contains('amount=429000'));
      expect(url, contains('SIMMEN+DH15'));
    });

    test('ProductReview.fromJson ánh xạ đúng tên hiển thị & giới hạn sao 1..5', () {
      final review = ProductReview.fromJson({
        'review_id': 9,
        'product_id': 1,
        'user_id': 2,
        'order_id': 1,
        'rating': 7,
        'comment': 'Vải đẹp',
        'created_at': '2026-12-01T10:00:00Z',
        'full_name': 'Hoàng Thuyên',
        'username': 'thuyen',
      });
      expect(review.rating, 5);
      expect(review.displayAuthor, 'Hoàng Thuyên');
    });

    test('SupabaseConfig.productImageUrl trả về đúng đường dẫn Supabase Storage', () {
      expect(
        SupabaseConfig.productImageUrl('smn_01.jpg'),
        'https://booffywtuvospjipylpg.supabase.co/storage/v1/object/public/products/smn_01.jpg',
      );
    });

    test('UserModel.isAdmin nhận diện đúng quyền quản trị và khách hàng', () {
      const customer = UserModel(userId: 2, username: 'thuyen', fullName: 'Hoàng Thuyên', role: 0);
      const admin = UserModel(userId: 1, username: 'admin', fullName: 'Quản Trị Viên', role: 1);
      expect(customer.isAdmin, isFalse);
      expect(admin.isAdmin, isTrue);
    });

    test('AdminRepository.computeSummary tính đúng doanh thu và trạng thái đơn', () {
      final orders = [
        OrderModel(
          orderId: 1,
          userId: 2,
          orderDate: DateTime(2026, 12, 1),
          receiverName: 'A',
          receiverPhone: '0901000001',
          shippingAddress: 'Huế',
          totalAmount: 1000000,
          status: 2,
          items: const [],
        ),
        OrderModel(
          orderId: 2,
          userId: 3,
          orderDate: DateTime(2026, 12, 2),
          receiverName: 'B',
          receiverPhone: '0901000002',
          shippingAddress: 'Huế',
          totalAmount: 500000,
          status: 0,
          items: const [],
        ),
        OrderModel(
          orderId: 3,
          userId: 4,
          orderDate: DateTime(2026, 12, 3),
          receiverName: 'C',
          receiverPhone: '0901000003',
          shippingAddress: 'Huế',
          totalAmount: 400000,
          status: 3,
          items: const [],
        ),
      ];

      final products = [
        const Product(productId: 1, productName: 'P1', price: 300000, stock: 5, image: '', categoryId: 1),
        const Product(productId: 2, productName: 'P2', price: 400000, stock: 25, image: '', categoryId: 1),
        const Product(productId: 3, productName: 'P3', price: 400000, stock: 3, image: '', categoryId: 1, active: false),
      ];

      final users = [
        const UserModel(userId: 1, username: 'admin', fullName: 'Admin', role: 1, active: true),
        const UserModel(userId: 5, username: 'khachkhoa', fullName: 'Khách khoá', role: 0, active: false),
      ];

      final summary = AdminRepository.computeSummary(orders, products, users: users);
      expect(summary.totalRevenue, 1000000);
      expect(summary.pendingOrdersCount, 1);
      expect(summary.completedOrdersCount, 1);
      expect(summary.totalProducts, 3);
      expect(summary.lowStockProducts, 1);
      expect(summary.totalUsers, 2);
      expect(summary.lockedUsers, 1);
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
  });

  group('CartController & WishlistController', () {
    test('CartController phân biệt sản phẩm theo size và tính Freeship >= 500.000đ', () {
      final cart = CartController.instance;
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

    test('CartController kiểm tra tồn kho riêng theo từng size khi có sizeStocks', () {
      final cart = CartController.instance;
      const product = Product(
        productId: 99,
        productName: 'SMN 099 Áo Khoác Test',
        price: 550000,
        stock: 5,
        sizeList: 'M,L,XL',
        sizeStocks: {'M': 2, 'L': 0, 'XL': 3},
        image: '',
        categoryId: 6,
      );

      expect(cart.addItem(product, size: 'L', quantity: 1), isNotNull);
      expect(cart.addItem(product, size: 'M', quantity: 2), isNull);
      expect(cart.addItem(product, size: 'M', quantity: 1), isNotNull);
      expect(cart.addItem(product, size: 'XL', quantity: 2), isNull);
      expect(cart.updateQuantity(0, 1), isNotNull);
      expect(cart.totalCount, 4);
    });

    test('WishlistController toggle và lưu trạng thái yêu thích', () async {
      final wishlist = WishlistController.instance;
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
  });

  group('Repository & JWT Interceptor tests with mocked Dio', () {
    test('DioClient Interceptor tự gắn publishableKey khi chưa login và JWT khi đã login', () async {
      String? seenAuthHeader;
      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        seenAuthHeader = options.headers['Authorization']?.toString();
        return _jsonResponse([]);
      });

      await DioClient.dio.get<dynamic>('/products');
      expect(seenAuthHeader, 'Bearer ${SupabaseConfig.publishableKey}');

      await AuthSession.instance.saveSession(
        const UserModel(
          userId: 2,
          authUid: 'uid-thuyen',
          username: 'thuyen',
          fullName: 'Hoàng Thuyên',
        ),
        accessToken: 'jwt-user-token-123',
        refreshToken: 'refresh-token-123',
        expiresIn: 3600,
        syncRemote: false,
      );

      await DioClient.dio.get<dynamic>('/orders');
      expect(seenAuthHeader, 'Bearer jwt-user-token-123');
    });

    test('DioClient Interceptor tự làm mới JWT khi gặp 401 và gọi lại request', () async {
      await AuthSession.instance.saveSession(
        const UserModel(
          userId: 2,
          authUid: 'uid-thuyen',
          username: 'thuyen',
          fullName: 'Hoàng Thuyên',
        ),
        accessToken: 'expired-jwt',
        refreshToken: 'valid-refresh-token',
        expiresIn: 3600,
        syncRemote: false,
      );

      int orderAttempts = 0;
      DioClient.authDio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/token' &&
            options.queryParameters['grant_type'] == 'refresh_token') {
          return _jsonResponse({
            'access_token': 'fresh-jwt-999',
            'refresh_token': 'new-refresh-999',
            'expires_in': 3600,
          });
        }
        return _jsonResponse({}, statusCode: 400);
      });

      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/orders') {
          orderAttempts++;
          if (orderAttempts == 1) {
            return _jsonResponse({'message': 'JWT expired'}, statusCode: 401);
          }
          expect(options.headers['Authorization'], 'Bearer fresh-jwt-999');
          return _jsonResponse([
            {'order_id': 1}
          ]);
        }
        return _jsonResponse([]);
      });

      final res = await DioClient.dio.get<dynamic>('/orders');
      expect(res.statusCode, 200);
      expect(orderAttempts, 2);
      expect(AuthSession.instance.accessToken, 'fresh-jwt-999');
    });

    test('AuthRepository.login xử lý thành công qua Supabase Auth JWT, sai mật khẩu và tài khoản khóa', () async {
      String? usersAuthHeader;
      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/rpc/resolve_login_email') {
          final id = (options.data as Map)['p_identifier'];
          if (id == 'thuyen') return _jsonResponse('thuyen@gmail.com');
          if (id == 'khachkhoa') return _jsonResponse('khachkhoa@gmail.com');
          return _jsonResponse(null);
        }
        if (options.path == '/users') {
          usersAuthHeader = options.headers['Authorization']?.toString();
          return _jsonResponse([
            {
              'user_id': 2,
              'auth_uid': 'uid-2',
              'username': 'thuyen',
              'full_name': 'Hoàng Thuyên',
              'phone': '0349901691',
              'email': 'thuyen@gmail.com',
              'address': '45 Lê Lợi, TP. Huế',
              'role': 0,
              'active': true,
            }
          ]);
        }
        return _jsonResponse([]);
      });

      DioClient.authDio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/token') {
          final body = options.data as Map;
          if (body['email'] == 'thuyen@gmail.com' && body['password'] == '123') {
            return _jsonResponse({
              'access_token': 'jwt-thuyen-abc',
              'refresh_token': 'ref-thuyen-abc',
              'expires_in': 3600,
              'user': {'id': 'uid-2', 'email': 'thuyen@gmail.com'},
            });
          }
          return _jsonResponse(
            {'error_description': 'Invalid login credentials'},
            statusCode: 400,
          );
        }
        return _jsonResponse({});
      });

      final wrongPass = await AuthRepository.login(
        identifier: 'thuyen',
        password: 'wrong',
      );
      expect(wrongPass.success, isFalse);
      expect(wrongPass.message, contains('không chính xác'));

      final ok = await AuthRepository.login(
        identifier: 'thuyen',
        password: '123',
      );
      expect(ok.success, isTrue);
      expect(usersAuthHeader, 'Bearer jwt-thuyen-abc');
      expect(AuthSession.instance.user?.username, 'thuyen');
      expect(AuthSession.instance.accessToken, 'jwt-thuyen-abc');

      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/rpc/resolve_login_email') {
          return _jsonResponse({
            'message': 'Tài khoản của bạn đang bị khóa. Vui lòng liên hệ SIMMEN.',
          }, statusCode: 400);
        }
        return _jsonResponse([]);
      });

      final locked = await AuthRepository.login(
        identifier: 'khachkhoa',
        password: '123',
      );
      expect(locked.success, isFalse);
      expect(locked.message, contains('bị khóa'));
    });

    test('AuthRepository.register, changePassword & resetPassword gọi đúng Supabase Auth endpoints', () async {
      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/rpc/resolve_login_email') {
          final id = (options.data as Map)['p_identifier'];
          if (id == 'thuyen') return _jsonResponse('thuyen@gmail.com');
          return _jsonResponse(null);
        }
        if (options.path == '/users') {
          return _jsonResponse([
            {
              'user_id': 10,
              'auth_uid': 'uid-10',
              'username': 'newguy',
              'full_name': 'Nguyễn Mới',
              'phone': '0901234567',
              'email': 'newguy@gmail.com',
              'role': 0,
              'active': true,
            }
          ]);
        }
        return _jsonResponse([]);
      });

      DioClient.authDio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/signup') {
          return _jsonResponse({
            'access_token': 'jwt-newguy',
            'refresh_token': 'ref-newguy',
            'expires_in': 3600,
            'user': {'id': 'uid-10', 'email': 'newguy@gmail.com'},
          });
        }
        if (options.path == '/token') {
          return _jsonResponse({
            'access_token': 'jwt-verified',
            'refresh_token': 'ref-verified',
            'expires_in': 3600,
          });
        }
        if (options.path == '/user' && options.method == 'PUT') {
          expect(options.headers['Authorization'], 'Bearer jwt-verified');
          return _jsonResponse({'id': 'uid-10'});
        }
        if (options.path == '/recover') {
          return _jsonResponse({});
        }
        return _jsonResponse({});
      });

      final regRes = await AuthRepository.register(
        username: 'newguy',
        password: 'password123',
        fullName: 'Nguyễn Mới',
        phone: '0901234567',
        email: 'newguy@gmail.com',
      );
      expect(regRes.success, isTrue);
      expect(AuthSession.instance.accessToken, 'jwt-newguy');

      final chgRes = await AuthRepository.changePassword(
        userId: 10,
        currentPassword: 'password123',
        newPassword: 'newpassword123',
      );
      expect(chgRes.success, isTrue);

      final resetRes = await AuthRepository.resetPassword(identifier: 'thuyen');
      expect(resetRes.success, isTrue);
      expect(resetRes.message, contains('thuyen@gmail.com'));
    });

    test('CatalogRepository.getProducts và getCategories parse dữ liệu mock Dio', () async {
      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/categories') {
          return _jsonResponse([
            {'category_id': 1, 'category_name': 'Áo Polo Nam', 'group_type': 'TOPS'},
          ]);
        }
        if (options.path == '/products') {
          return _jsonResponse([
            {
              'product_id': 1,
              'product_name': 'Áo Polo Test',
              'price': 399000,
              'stock': 8,
              'size_list': 'M,L',
              'size_stocks': {'M': 3, 'L': 5},
              'image': 'https://example.com/p1.jpg',
              'images': ['https://example.com/p1.jpg', 'https://example.com/p2.jpg'],
              'category_id': 1,
            },
          ]);
        }
        return _jsonResponse([]);
      });

      final cats = await CatalogRepository.getCategories(forceRefresh: true);
      final prods = await CatalogRepository.getProducts(forceRefresh: true);
      expect(cats.length, 1);
      expect(prods.length, 1);
      expect(prods.first.stockForSize('M'), 3);
      expect(prods.first.galleryImages.length, 2);
    });

    test('OrderRepository & ReviewRepository gọi đúng RPC/REST endpoint', () async {
      final mockAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/rpc/create_order') {
          return _jsonResponse({'order_id': 42, 'status': 0});
        }
        if (options.path == '/rpc/cancel_order') {
          return _jsonResponse({'order_id': 42, 'status': 3});
        }
        if (options.path == '/view_product_reviews') {
          return _jsonResponse([
            {
              'review_id': 1,
              'product_id': 1,
              'user_id': 2,
              'order_id': 42,
              'rating': 5,
              'comment': 'Rất ưng ý',
              'full_name': 'Hoàng Thuyên',
              'username': 'thuyen',
            },
          ]);
        }
        if (options.path == '/product_reviews') {
          return _jsonResponse([], statusCode: 201);
        }
        return _jsonResponse([]);
      });
      DioClient.dio.httpClientAdapter = mockAdapter;

      final createRes = await OrderRepository.createOrder(
        userId: 2,
        receiverName: 'Hoàng Thuyên',
        receiverPhone: '0349901691',
        shippingAddress: '45 Lê Lợi',
        note: '',
        paymentMethod: 'BANK_TRANSFER',
        items: [
          {'product_id': 1, 'size': 'L', 'quantity': 1},
        ],
      );
      expect(createRes.success, isTrue);
      expect(createRes.data, 42);

      final cancelRes = await OrderRepository.cancelOrder(orderId: 42, userId: 2);
      expect(cancelRes.success, isTrue);

      final reviewRes = await ReviewRepository.submitReview(
        productId: 1,
        userId: 2,
        orderId: 42,
        rating: 5,
        comment: 'Tuyệt vời',
      );
      expect(reviewRes.success, isTrue);

      final reviews = await ReviewRepository.getProductReviews(1);
      expect(reviews.length, 1);
      expect(reviews.first.comment, 'Rất ưng ý');
    });

    test('WishlistController & CartController đồng bộ 2 chiều với Supabase', () async {
      final adapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/user_wishlists' && options.method == 'GET') {
          return _jsonResponse([
            {'product_id': 3},
            {'product_id': 7},
          ]);
        }
        if (options.path == '/user_cart_items' && options.method == 'GET') {
          return _jsonResponse([
            {
              'product_id': 1,
              'size': 'L',
              'quantity': 2,
              'products': {
                'product_id': 1,
                'product_name': 'Áo Polo Remote',
                'price': 399000,
                'stock': 10,
                'size_list': 'M,L',
                'size_stocks': {'M': 4, 'L': 6},
                'image': '',
                'category_id': 1,
              },
            },
          ]);
        }
        return _jsonResponse([], statusCode: 201);
      });
      DioClient.dio.httpClientAdapter = adapter;

      await WishlistController.instance.toggle(1, haptic: false);
      await WishlistController.instance.syncWithUser(2);
      expect(WishlistController.instance.favoriteIds.value, {1, 3, 7});

      await CartController.instance.syncWithUser(2);
      expect(CartController.instance.items.value.length, 1);
      expect(CartController.instance.totalCount, 2);
      expect(CartController.instance.items.value.first.product.productName, 'Áo Polo Remote');
    });

    test('ThemeController chuyển đổi & lưu chế độ Sáng/Tối qua SharedPreferences', () async {
      await ThemeController.instance.init();
      expect(ThemeController.instance.themeMode.value, ThemeMode.light);
      expect(ThemeController.instance.isDark, isFalse);

      await ThemeController.instance.toggle();
      expect(ThemeController.instance.themeMode.value, ThemeMode.dark);
      expect(ThemeController.instance.isDark, isTrue);

      await ThemeController.instance.setThemeMode(ThemeMode.light);
      expect(ThemeController.instance.themeMode.value, ThemeMode.light);
      await ThemeController.instance.setThemeMode(ThemeMode.dark);

      // Giả lập khởi động lại app: init() phải đọc lại 'dark' từ SharedPreferences
      await ThemeController.instance.init();
      expect(ThemeController.instance.themeMode.value, ThemeMode.dark);
    });

    test('AdminRepository hỗ trợ CRUD danh mục, doanh thu ngày & kiểm duyệt đánh giá', () async {
      final adapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/categories' && options.method == 'POST') {
          return _jsonResponse([
            {
              'category_id': 9,
              'category_name': 'Phụ kiện da',
              'description': 'Thắt lưng & ví',
              'group_type': 'BOTTOMS',
            }
          ], statusCode: 201);
        }
        if (options.path == '/categories' && options.method == 'PATCH') {
          return _jsonResponse([
            {
              'category_id': 9,
              'category_name': 'Phụ kiện cao cấp',
              'description': 'Thắt lưng & ví da',
              'group_type': 'BOTTOMS',
            }
          ]);
        }
        if (options.path == '/categories' && options.method == 'DELETE') {
          if (options.queryParameters['category_id'] == 'eq.1') {
            return _jsonResponse(
              {
                'code': '23503',
                'message':
                    'update or delete on table "categories" violates foreign key constraint "products_category_id_fkey"',
              },
              statusCode: 409,
            );
          }
          return _jsonResponse([], statusCode: 204);
        }
        if (options.path == '/view_daily_revenue') {
          return _jsonResponse([
            {
              'revenue_date': '2026-12-26',
              'completed_orders': 3,
              'daily_revenue': 1750000,
            }
          ]);
        }
        if (options.path == '/view_product_reviews') {
          return _jsonResponse([
            {
              'review_id': 12,
              'product_id': 1,
              'user_id': 2,
              'order_id': 88,
              'rating': 5,
              'comment': 'Form đẹp, vải mát',
              'created_at': '2026-12-26T10:00:00Z',
              'full_name': 'Hoàng Thuyên',
              'username': 'thuyen',
            }
          ]);
        }
        if (options.path == '/product_reviews' && options.method == 'DELETE') {
          return _jsonResponse([], statusCode: 204);
        }
        return _jsonResponse([]);
      });
      DioClient.dio.httpClientAdapter = adapter;

      final createRes = await AdminRepository.saveCategory(
        categoryName: 'Phụ kiện da',
        description: 'Thắt lưng & ví',
        groupType: 'BOTTOMS',
      );
      expect(createRes.success, isTrue);
      expect(createRes.data?.categoryId, 9);

      final editRes = await AdminRepository.saveCategory(
        categoryId: 9,
        categoryName: 'Phụ kiện cao cấp',
        description: 'Thắt lưng & ví da',
        groupType: 'BOTTOMS',
      );
      expect(editRes.success, isTrue);
      expect(editRes.data?.categoryName, 'Phụ kiện cao cấp');

      final fkFailRes = await AdminRepository.deleteCategory(1);
      expect(fkFailRes.success, isFalse);
      expect(fkFailRes.message, contains('đang có sản phẩm'));

      final delCatRes = await AdminRepository.deleteCategory(9);
      expect(delCatRes.success, isTrue);

      final revenues = await AdminRepository.getDailyRevenue();
      expect(revenues.length, 1);
      expect(revenues.first.completedOrders, 3);
      expect(revenues.first.dailyRevenue, 1750000);

      final reviews = await AdminRepository.getAllReviews();
      expect(reviews.length, 1);
      expect(reviews.first.reviewId, 12);

      final delRevRes = await AdminRepository.deleteReview(12);
      expect(delRevRes.success, isTrue);
    });

    test('CatalogRepository.catalogRevision tăng khi làm mới & AdminRepository tách lỗi độc lập', () async {
      final beforeRev = CatalogRepository.catalogRevision.value;
      CatalogRepository.invalidateProductsCache();
      CatalogRepository.invalidateCategoriesCache();
      expect(CatalogRepository.catalogRevision.value, beforeRev + 2);

      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/view_order_details') {
          return _jsonResponse({'message': 'Lỗi tải đơn'}, statusCode: 500);
        }
        if (options.path == '/products') {
          return _jsonResponse([]);
        }
        return _jsonResponse([]);
      });

      await AdminRepository.getAllOrders();
      await AdminRepository.getAllProducts();
      expect(AdminRepository.ordersError, isNotNull);
      expect(AdminRepository.productsError, isNull);
    });

    test('AuthRepository.refreshCurrentUser cập nhật role và đăng xuất nếu bị khoá', () async {
      await AuthSession.instance.saveSession(
        const UserModel(
          userId: 2,
          authUid: 'uid-2',
          username: 'thuyen',
          fullName: 'Hoàng Thuyên',
          role: 0,
          active: true,
        ),
        accessToken: 'jwt-valid',
        refreshToken: 'ref-valid',
        expiresIn: 3600,
        syncRemote: false,
      );

      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/users') {
          return _jsonResponse([
            {
              'user_id': 2,
              'auth_uid': 'uid-2',
              'username': 'thuyen',
              'full_name': 'Hoàng Thuyên',
              'role': 1,
              'active': true,
            }
          ]);
        }
        return _jsonResponse([]);
      });

      await AuthRepository.refreshCurrentUser();
      expect(AuthSession.instance.user?.isAdmin, isTrue);

      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/users') {
          return _jsonResponse([
            {
              'user_id': 2,
              'auth_uid': 'uid-2',
              'username': 'thuyen',
              'full_name': 'Hoàng Thuyên',
              'role': 1,
              'active': false,
            }
          ]);
        }
        return _jsonResponse([]);
      });

      await AuthRepository.refreshCurrentUser();
      expect(AuthSession.instance.isLoggedIn, isFalse);
    });
  });

  group('Widget tests', () {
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

    testWidgets('LoginScreen validate lỗi, điền nhanh & đăng nhập thành công với mock Dio', (
      tester,
    ) async {
      DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/rpc/resolve_login_email') {
          return _jsonResponse('thuyen@gmail.com');
        }
        if (options.path == '/users') {
          return _jsonResponse([
            {
              'user_id': 2,
              'auth_uid': 'uid-2',
              'username': 'thuyen',
              'full_name': 'Hoàng Thuyên',
              'phone': '0349901691',
              'email': 'thuyen@gmail.com',
              'address': '45 Lê Lợi, TP. Huế',
              'role': 0,
              'active': true,
            }
          ]);
        }
        return _jsonResponse([]);
      });

      DioClient.authDio.httpClientAdapter = _MockHttpClientAdapter((options) async {
        if (options.path == '/token') {
          return _jsonResponse({
            'access_token': 'jwt-widget-login',
            'refresh_token': 'ref-widget-login',
            'expires_in': 3600,
            'user': {'id': 'uid-2', 'email': 'thuyen@gmail.com'},
          });
        }
        return _jsonResponse({});
      });

      bool? poppedResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  poppedResult = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                  );
                },
                child: const Text('OPEN_LOGIN'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN_LOGIN'));
      await tester.pumpAndSettle();

      // Nhấn đăng nhập khi chưa nhập gì -> hiện lỗi validator
      await tester.tap(find.widgetWithText(ElevatedButton, 'ĐĂNG NHẬP'));
      await tester.pump();
      expect(find.text('Vui lòng nhập tài khoản đăng nhập'), findsOneWidget);
      expect(find.text('Vui lòng nhập mật khẩu'), findsOneWidget);

      // Chạm chip tài khoản mẫu -> tự điền & đăng nhập thành công
      await tester.ensureVisible(find.text('Khách: thuyen / 123'));
      await tester.tap(find.text('Khách: thuyen / 123'));
      await tester.pump();

      await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'ĐĂNG NHẬP'));
      await tester.tap(find.widgetWithText(ElevatedButton, 'ĐĂNG NHẬP'));
      await tester.pumpAndSettle();

      expect(poppedResult, isTrue);
      expect(AuthSession.instance.isLoggedIn, isTrue);
      expect(AuthSession.instance.user?.username, 'thuyen');
    });

    testWidgets(
      'CheckoutScreen hiển thị VietQR khi chọn Chuyển khoản & đặt đơn thành công',
      timeout: const Timeout(Duration(seconds: 15)),
      (tester) async {
        DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
          if (options.path == '/rpc/create_order') {
            return _jsonResponse({'order_id': 88, 'status': 0});
          }
          return _jsonResponse([]);
        });

        await tester.runAsync(() async {
          await AuthSession.instance.saveSession(
            const UserModel(
              userId: 2,
              username: 'thuyen',
              fullName: 'Hoàng Thuyên',
              phone: '0349901691',
              address: '45 Lê Lợi, TP. Huế',
            ),
          );
        });
        CartController.instance.addItem(
          const Product(
            productId: 1,
            productName: 'SMN 001 Áo Polo Pique',
            price: 399000,
            stock: 10,
            sizeList: 'M,L',
            sizeStocks: {'M': 5, 'L': 5},
            image: 'https://example.com/polo.jpg',
            categoryId: 1,
          ),
          size: 'L',
          quantity: 1,
        );

        await tester.pumpWidget(const MaterialApp(home: CheckoutScreen()));
        await tester.pumpAndSettle();

        expect(find.text('TÓM TẮT ĐƠN HÀNG (1 SẢN PHẨM)'), findsOneWidget);
        expect(find.text('Hoàng Thuyên'), findsOneWidget);

        // Chọn phương thức Chuyển khoản ngân hàng -> hiện VietQR động
        await tester.ensureVisible(find.text('Chuyển khoản ngân hàng'));
        await tester.tap(find.text('Chuyển khoản ngân hàng'));
        await tester.pumpAndSettle();

        expect(find.text('MÃ VIETQR THANH TOÁN NHANH'), findsOneWidget);

        // Hoàn tất đơn hàng -> gọi RPC mock & hiện dialog kèm VietQR mã đơn #88
        await tester.tap(find.text('HOÀN TẤT ĐƠN HÀNG'));
        await tester.pumpAndSettle();

        expect(find.text('Đặt hàng thành công'), findsOneWidget);
        expect(find.text('QUÉT MÃ VIETQR ĐỂ THANH TOÁN'), findsOneWidget);
        expect(find.text('Nội dung CK: SIMMEN DH88'), findsOneWidget);
        expect(CartController.instance.items.value, isEmpty);
      },
    );

    testWidgets(
      'ProfileScreen chuyển đổi Dark Mode và cập nhật nền tối tức thì',
      timeout: const Timeout(Duration(seconds: 15)),
      (tester) async {
        await tester.pumpWidget(
          ValueListenableBuilder<ThemeMode>(
            valueListenable: ThemeController.instance.themeMode,
            builder: (context, mode, _) => MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: const ProfileScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(ThemeController.instance.isDark, isFalse);
        final lightScaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(
          Theme.of(tester.element(find.byType(ProfileScreen))).scaffoldBackgroundColor,
          AppColors.canvas,
        );
        expect(lightScaffold, isNotNull);

        await tester.tap(find.byTooltip('Chuyển giao diện tối'));
        await tester.pumpAndSettle();

        expect(ThemeController.instance.isDark, isTrue);
        expect(
          Theme.of(tester.element(find.byType(ProfileScreen))).scaffoldBackgroundColor,
          AppColors.darkCanvas,
        );
      },
    );

    testWidgets(
      'AdminDashboardScreen bảo vệ quyền Admin & hiển thị tab Danh mục, Doanh thu, Đánh giá',
      timeout: const Timeout(Duration(seconds: 15)),
      (tester) async {
        // 1. Tài khoản thường bị chặn ngay ở UI guard
        await tester.runAsync(() async {
          await AuthSession.instance.saveSession(
            const UserModel(
              userId: 2,
              username: 'thuyen',
              fullName: 'Hoàng Thuyên',
              role: 0,
            ),
          );
        });
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AdminDashboardScreen(
              key: ValueKey('admin_dashboard_guest'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Không có quyền truy cập'), findsOneWidget);

        // 2. Tài khoản Admin tải đủ Đơn hàng, Sản phẩm, Danh mục, Doanh thu, Đánh giá
        DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((options) async {
          if (options.path == '/categories') {
            return _jsonResponse([
              {
                'category_id': 1,
                'category_name': 'Áo Polo Nam',
                'description': 'Thoáng mát',
                'group_type': 'TOPS',
              }
            ]);
          }
          if (options.path == '/products') {
            return _jsonResponse([
              {
                'product_id': 1,
                'product_name': 'SMN 001 Polo',
                'price': 399000,
                'stock': 12,
                'size_list': 'M,L',
                'image': '',
                'category_id': 1,
              }
            ]);
          }
          if (options.path == '/view_daily_revenue') {
            return _jsonResponse([
              {
                'revenue_date': '2026-12-26',
                'completed_orders': 2,
                'daily_revenue': 798000,
              }
            ]);
          }
          if (options.path == '/view_product_reviews') {
            return _jsonResponse([
              {
                'review_id': 5,
                'product_id': 1,
                'user_id': 2,
                'order_id': 10,
                'rating': 5,
                'comment': 'Rất ưng ý',
                'created_at': '2026-12-26T09:00:00Z',
                'full_name': 'Hoàng Thuyên',
                'username': 'thuyen',
              }
            ]);
          }
          return _jsonResponse([]);
        });

        await tester.runAsync(() async {
          await AuthSession.instance.saveSession(
            const UserModel(
              userId: 1,
              username: 'admin',
              fullName: 'SIMMEN Admin',
              role: 1,
            ),
          );
        });
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const AdminDashboardScreen(
              key: ValueKey('admin_dashboard_authed'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('DANH MỤC (1)'), findsOneWidget);
        expect(find.text('DOANH THU'), findsOneWidget);
        expect(find.text('ĐÁNH GIÁ (1)'), findsOneWidget);

        await tester.tap(find.text('DANH MỤC (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Áo Polo Nam'), findsOneWidget);

        await tester.tap(find.text('DOANH THU'));
        await tester.pumpAndSettle();
        expect(find.text('2 đơn hoàn thành'), findsOneWidget);

        await tester.tap(find.text('ĐÁNH GIÁ (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Rất ưng ý'), findsOneWidget);
      },
    );

    testWidgets(
      'MainShell bỏ Drawer & ProductCard giữ đúng chiều cao ảnh 3:4 thẳng hàng',
      timeout: const Timeout(Duration(seconds: 15)),
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        DioClient.dio.httpClientAdapter = _MockHttpClientAdapter((_) async {
          return _jsonResponse([]);
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const MainShell(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byTooltip('Danh mục'), findsNothing);
        expect(tester.widget<Scaffold>(find.byType(Scaffold)).drawer, isNull);

        const pSale = Product(
          productId: 24,
          productName: 'SMN 024 Áo Blazer Kẻ Caro Xanh Quý Ông',
          price: 1150000,
          originalPrice: 1690000,
          stock: 8,
          isClearance: true,
          image: 'https://example.com/a.jpg',
          categoryId: 6,
        );
        const pRegular = Product(
          productId: 23,
          productName: 'SMN 023 Áo Khoác Bomber Chần Bông Đen',
          price: 850000,
          stock: 8,
          image: 'https://example.com/b.jpg',
          categoryId: 6,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: GridView.count(
                padding: const EdgeInsets.all(16),
                crossAxisCount: 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 12,
                childAspectRatio: 0.50,
                children: [
                  ProductCard(
                    product: pSale,
                    onTap: () {},
                    onQuickAdd: () {},
                  ),
                  ProductCard(
                    product: pRegular,
                    onTap: () {},
                    onQuickAdd: () {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final ratios = find.byType(AspectRatio);
        expect(ratios, findsNWidgets(2));
        final boxLeft = tester.getRect(ratios.at(0));
        final boxRight = tester.getRect(ratios.at(1));
        expect(boxLeft.height, closeTo(boxRight.height, 0.1));
        expect(boxLeft.bottom, closeTo(boxRight.bottom, 0.1));
      },
    );

    testWidgets(
      'AdminProductFormSheet hiển thị lỗi inline ngay trong sheet khi giá gốc < giá bán',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: AdminProductFormSheet(
                categories: const [
                  Category(
                    categoryId: 1,
                    categoryName: 'Áo Polo Nam',
                    groupType: 'TOPS',
                  ),
                ],
                product: const Product(
                  productId: 1,
                  productName: 'SMN 001 Polo',
                  price: 500000,
                  originalPrice: 300000,
                  stock: 10,
                  sizeList: 'M,L',
                  image: 'https://example.com/a.jpg',
                  categoryId: 1,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final saveBtn = find.widgetWithText(ElevatedButton, 'LƯU THAY ĐỔI');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('Giá gốc phải lớn hơn hoặc bằng giá bán.'),
          findsOneWidget,
        );
      },
    );
  });
}
