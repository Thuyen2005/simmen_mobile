/// Thông tin thương hiệu & chính sách bán hàng SIMMEN Menswear
class BrandInfo {
  static const String name = 'SIMMEN';
  static const String tagline = 'Essential Menswear';
  static const String promoStrip =
      'Freeship đơn từ 500.000đ  •  Đổi trả linh hoạt 14 ngày';
  static const String hotline = '0349 901 691';
  static const String email = 'hoangthuyen@gmail.com';
  static const String storeAddress = '45 Lê Lợi, TP. Huế  •  9:00 - 21:00';

  static const int freeShippingThreshold = 500000;
  static const int standardShippingFee = 30000;

  // Thông tin chuyển khoản ngân hàng & VietQR
  static const String bankName = 'MB Bank';
  static const String bankBin = '970422';
  static const String bankAccountNumber = '0349901691';
  static const String bankAccountNumberDisplay = '0349 901 691';
  static const String bankAccountHolder = 'SIMMEN MENSWEAR';

  /// Sinh URL ảnh VietQR động (chuẩn Napas 247 qua img.vietqr.io) kèm số tiền & nội dung
  static String vietQrUrl({
    required int amount,
    required String addInfo,
  }) {
    final safeAmount = amount < 0 ? 0 : amount;
    final params = Uri(
      queryParameters: {
        'amount': '$safeAmount',
        'addInfo': addInfo,
        'accountName': bankAccountHolder,
      },
    ).query;
    return 'https://img.vietqr.io/image/$bankBin-$bankAccountNumber-compact2.png?$params';
  }

  BrandInfo._();
}
