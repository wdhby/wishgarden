import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// 颜色取自素材图本身：白天奶油底、夜晚深蓝底
class Palette {
  final bool night;
  const Palette(this.night);

  static const dayBg = Color(0xFFF2E1C9);
  static const nightBg = Color(0xFF1F273D);
  static const ink = Color(0xFF26231F);
  static const inkSoft = Color(0xFF5C564D);
  static const paper = Color(0xFFF7F2E8);
  static const paperSoft = Color(0xFFC9C2B3);
  static const navy = Color(0xFF1E2A47);
  static const moss = Color(0xFF4E7A5C);
  static const water = Color(0xFF2F6E9E);
  static const gold = Color(0xFFF0B85A);
  static const coral = Color(0xFFE8836B);

  Color get bg => night ? nightBg : dayBg;
  Color get text => night ? paper : ink;
  Color get textSoft => night ? paperSoft : inkSoft;
  Color get card => night ? const Color(0xFF283352) : const Color(0xFFFBF5EA);
  Color get cardBorder => night ? const Color(0xFF3A4668) : const Color(0xFFE3D5BE);

  /// 主按钮：白天深蓝底白字，夜晚纸白底深蓝字（对比度均 > 7:1）
  Color get primaryBg => night ? paper : navy;
  Color get primaryFg => night ? navy : Colors.white;
  Color get outline => night ? paper : navy;
}

TextStyle serif(double size, Color color, {FontWeight weight = FontWeight.w700, double height = 1.35}) =>
    GoogleFonts.notoSerifSc(fontSize: size, color: color, fontWeight: weight, height: height);

TextStyle sans(double size, Color color, {FontWeight weight = FontWeight.w400, double height = 1.5}) =>
    GoogleFonts.notoSansSc(fontSize: size, color: color, fontWeight: weight, height: height);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: Palette.navy, surface: Palette.dayBg),
    scaffoldBackgroundColor: Palette.dayBg,
  );
  return base.copyWith(textTheme: GoogleFonts.notoSansScTextTheme(base.textTheme));
}
