import 'package:flutter/cupertino.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:lucide_icons_flutter/lucide_icons_500.dart';

/// Hệ thống icon nét mảnh đồng nhất (Lucide 300/500 + Cupertino Fill) cho thương hiệu thời trang nam SIMMEN
class AppIcons {
  AppIcons._();

  // Navigation & AppBar
  static const IconData menu = LucideIcons300.menu;
  static const IconData search = LucideIcons300.search;
  static const IconData searchOff = LucideIcons300.searchX;
  static const IconData close = LucideIcons300.x;
  static const IconData back = LucideIcons300.arrowLeft;
  static const IconData arrowRight = LucideIcons300.arrowRight;
  static const IconData chevronRight = LucideIcons300.chevronRight;
  static const IconData filter = LucideIcons300.slidersHorizontal;
  static const IconData zoomIn = LucideIcons300.zoomIn;
  static const IconData copy = LucideIcons300.copy;
  static const IconData check = LucideIcons300.check;

  // Bottom Navigation (thin outline vs weighted active / filled)
  static const IconData home = LucideIcons300.house;
  static const IconData homeActive = LucideIcons500.house;
  static const IconData catalog = LucideIcons300.shirt;
  static const IconData catalogActive = LucideIcons500.shirt;
  static const IconData heart = LucideIcons300.heart;
  static const IconData heartActive = CupertinoIcons.heart_fill;
  static const IconData bag = LucideIcons300.shoppingBag;
  static const IconData bagActive = LucideIcons500.shoppingBag;

  // Fashion & Commerce
  static const IconData bagAdd = LucideIcons300.shoppingBag;
  static const IconData hanger = LucideIcons300.shirt;
  static const IconData sparkles = LucideIcons300.sparkles;
  static const IconData saleTag = LucideIcons300.tag;
  static const IconData shipping = LucideIcons300.truck;
  static const IconData bank = LucideIcons300.landmark;
  static const IconData returns = LucideIcons300.refreshCw;
  static const IconData verified = LucideIcons300.badgeCheck;
  static const IconData orders = LucideIcons300.receiptText;
  static const IconData trash = LucideIcons300.trash2;
  static const IconData plus = LucideIcons300.plus;
  static const IconData minus = LucideIcons300.minus;

  // Account, Forms & Status
  static const IconData user = LucideIcons300.user;
  static const IconData edit = LucideIcons300.pencil;
  static const IconData logout = LucideIcons300.logOut;
  static const IconData eye = LucideIcons300.eye;
  static const IconData eyeOff = LucideIcons300.eyeOff;
  static const IconData checkCircle = LucideIcons300.circleCheck;
  static const IconData checkCircleFill =
      CupertinoIcons.check_mark_circled_solid;
  static const IconData cancelCircle = LucideIcons300.circleX;
  static const IconData info = LucideIcons300.info;
  static const IconData lock = LucideIcons300.lock;
  static const IconData shield = LucideIcons300.shield;
  static const IconData dashboard = LucideIcons300.layoutDashboard;
  static const IconData imagePlus = LucideIcons300.imagePlus;
  static const IconData package = LucideIcons300.package;
  static const IconData upload = LucideIcons300.upload;
  static const IconData star = LucideIcons300.star;
  static const IconData starFill = CupertinoIcons.star_fill;
  static const IconData qrCode = LucideIcons300.qrCode;
  static const IconData message = LucideIcons300.messageSquare;
  static const IconData sun = LucideIcons300.sun;
  static const IconData moon = LucideIcons300.moon;
  static const IconData layers = LucideIcons300.layers;
  static const IconData barChart = LucideIcons300.chartColumn;
}
