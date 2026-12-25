# SIMMEN — Ứng dụng Thời trang Nam Tối giản (Flutter + Supabase)

Ứng dụng thương mại điện tử thời trang nam **SIMMEN** được xây dựng bằng **Flutter** kết nối **Supabase PostgreSQL REST API & RPC**, tổ chức theo kiến trúc mô-đun kết hợp tầng dùng chung (`core/`) và từng tính năng độc lập (`features/X/`).

---

## Tính năng chính

- **Trang chủ Lookbook**: Carousel banner, dải danh mục trực quan, kệ **New Arrivals**, bộ lọc gạch chân nhanh (`Tất cả`, `TOPS`, `BOTTOMS`, `Mới về`, `Xả hàng`) và hiệu ứng `Hero` chuyển cảnh sản phẩm.
- **Danh mục & Lọc nâng cao**: Lọc theo danh mục, khoảng giá, sắp xếp mới nhất / giá tăng-giảm / mức giảm giá, lọc hàng còn sẵn; hỗ trợ shimmer skeleton và xử lý trạng thái mất mạng có nút thử lại.
- **Chi tiết sản phẩm**: `SliverAppBar` thu gọn mượt với slide nhiều ảnh (`PageView`), chạm ảnh phóng to toàn màn hình (`InteractiveViewer`), chọn size theo tồn kho riêng từng size (`size_stocks`), bảng hướng dẫn chọn size, đánh giá sao & nhận xét khách hàng, kệ sản phẩm cùng danh mục.
- **Tìm kiếm thông minh**: Từ khóa phổ biến, gợi ý sản phẩm nổi bật khi chưa nhập, tìm kiếm debounce trực tiếp qua Supabase.
- **Yêu thích (Wishlist)**: Lưu bền vững trên thiết bị qua `SharedPreferences` và tự đồng bộ 2 chiều lên Supabase (`user_wishlists`) theo `user_id`, đồng bộ badge tức thì toàn app.
- **Giỏ hàng & Thanh toán**: Kiểm tra tồn kho chi tiết theo từng size, đồng bộ 2 chiều lên Supabase (`user_cart_items`), tự động tính Freeship cho đơn từ `500.000đ`, thu gọn địa chỉ đã lưu, hỗ trợ **COD** và **Chuyển khoản ngân hàng** kèm **mã QR VietQR động** gắn sẵn số tiền & mã đơn.
- **Đơn hàng, Đánh giá & Tài khoản**: Theo dõi tiến trình đơn 3 bước (`Đơn mới` → `Đang giao` → `Hoàn thành`), huỷ đơn bằng PostgreSQL RPC hoàn tồn kho tự động theo size, đánh giá 1–5 sao sản phẩm cho đơn đã hoàn thành, đăng nhập / đăng ký / chỉnh sửa thông tin / đổi mật khẩu / đặt lại mật khẩu.
- **Quản trị SIMMEN (`role = 1`)**: Bảng điều khiển thống kê doanh thu, duyệt và cập nhật trạng thái đơn hàng, thêm/sửa/ẩn sản phẩm (kèm upload ảnh từ thiết bị lên Supabase Storage), và quản lý tài khoản người dùng (tìm kiếm, khoá/mở khoá, phân quyền Admin/Khách).

---

## Kiến trúc thư mục

```text
lib/
├── core/
│   ├── config/        # Cấu hình Supabase REST API & Storage bucket ('products')
│   ├── constants/     # Bảng màu, khoảng cách, bộ icon Lucide (AppIcons), thông tin thương hiệu
│   ├── navigation/    # Hiệu ứng chuyển trang thống nhất (AppPageRoute)
│   ├── network/       # DioClient, StorageService (upload/xoá ảnh) & ApiResult
│   ├── theme/         # AppTheme (Be Vietnam Pro) & AppTypography (tabularFigures)
│   ├── utils/         # Định dạng VNĐ/ngày/MD5 & Validators form
│   └── widgets/       # Logo SimmenMark/SimmenLogo, AppImage, EmptyState, SectionHeader, Shimmer
├── features/
│   ├── admin/         # Bảng điều khiển quản trị đơn hàng, sản phẩm & upload ảnh Storage
│   ├── auth/          # Đăng nhập, Đăng ký, Quên mật khẩu, Đổi mật khẩu, AuthSession
│   ├── cart/          # Giỏ hàng & CartController
│   ├── catalog/       # Trang chủ, Danh mục, Tìm kiếm, Chi tiết sản phẩm & CatalogRepository
│   ├── orders/        # Thanh toán, Lịch sử đơn, Chi tiết đơn & OrderRepository (RPC)
│   ├── profile/       # Trang tài khoản & chỉnh sửa hồ sơ
│   ├── shell/         # MainShell (AppBar thống nhất, Drawer, BottomBar 4 tab)
│   ├── splash/        # Màn hình chào SplashScreen
│   └── wishlist/      # Danh sách yêu thích & WishlistController
└── main.dart
```

---

## Cơ sở dữ liệu Supabase (`supabase/simmen_supabase.sql`)

- **5 bảng cốt lõi chuẩn 3NF**: `categories`, `products` (36 sản phẩm nam thực tế), `users`, `orders`, `order_details`.
- **Views**: `view_order_details`, `view_daily_revenue`.
- **PostgreSQL RPC Transaction**:
  - `create_order(...)`: Kiểm tra tồn kho, tạo đơn hàng, chi tiết đơn và trừ tồn kho nguyên tử.
  - `cancel_order(...)`: Huỷ đơn ở trạng thái `Đơn mới` và tự động hoàn trả số lượng về kho.
- **Supabase Storage (Bucket `products`)**:
  - Toàn bộ 36 ảnh sản phẩm (`smn_01.jpg`–`smn_36.jpg`) được lưu trên Supabase Storage và phân phối qua Public URL kết hợp `CachedNetworkImage` (`AppImage`, fallback an toàn về `assets/images/products/default.jpg`).
  - Tích hợp sẵn [StorageService](lib/core/network/storage_service.dart) (`uploadProductImage` / `deleteProductImage`) để mở rộng quản trị sản phẩm.

---

## Trải nghiệm trực tiếp & Tải APK (CI/CD GitHub Actions)

- **Bản Web dùng thử ngay (GitHub Pages)**: `https://thuyen2005.github.io/simmen_mobile/` (tự động build & deploy khi push lên `main` qua `.github/workflows/deploy-web.yml`).
- **Tải APK & Tự cập nhật qua Obtainium**:
  - Trang Releases: `https://github.com/Thuyen2005/simmen_mobile/releases` (tự động build APK & tạo Release khi push tag `v*`, ví dụ `v1.1.0`, qua `.github/workflows/release-apk.yml`).
  - Trong **Obtainium** → *Add App* → dán link `https://github.com/Thuyen2005/simmen_mobile` để tự động nhận thông báo & tải bản cập nhật APK mới mỗi khi phát hành.

---

## Hướng dẫn cài đặt & chạy thử

```bash
flutter pub get
flutter run
```

Chạy kiểm thử đơn vị và phân tích tĩnh:

```bash
flutter analyze --no-fatal-infos
flutter test
```

### Tài khoản trải nghiệm nhanh
- **Khách hàng**: `thuyen` / `123`
- **Quản trị viên (Admin)**: `admin` / `123`
