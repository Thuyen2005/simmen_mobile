import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';

/// Các hàm định dạng tiền tệ, ngày tháng và mã hóa dùng chung
class AppFormatters {
  static final NumberFormat _vndFormat = NumberFormat('#,###', 'vi_VN');

  /// Định dạng tiền VNĐ chuẩn cửa hàng thời trang (vd: 399.000đ)
  static String formatVnd(int amount) => '${_vndFormat.format(amount)}đ';

  /// Định dạng ngày (dd/MM/yyyy)
  static String formatDate(DateTime date) =>
      DateFormat('dd/MM/yyyy').format(date.toLocal());

  /// Định dạng ngày giờ (dd/MM/yyyy HH:mm)
  static String formatDateTime(DateTime date) =>
      DateFormat('dd/MM/yyyy HH:mm').format(date.toLocal());

  /// Mã hóa MD5 32 ký tự chữ thường khớp dữ liệu mẫu SQL
  static String md5Hash(String input) =>
      md5.convert(utf8.encode(input)).toString();

  AppFormatters._();
}
