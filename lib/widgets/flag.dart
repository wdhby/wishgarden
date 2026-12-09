import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// 小国旗图片（来自开源的 flag-icons，MIT 许可，assets/flags/）。
/// 找不到这个国家时，显示一块浅色的空白旗面。
///
/// [soft] 为 true 时把旗面稍微柔化：极轻的模糊，亮度、饱和度略降，
/// 再叠一点点暖色，让旗子融进花园的暖色调，不那么刺眼。
/// 只用在花园里挂的那一串小旗上；列表、标签里的国旗保持原样，方便辨认。
class FlagImage extends StatelessWidget {
  final String code;
  final double width;
  final bool soft;
  const FlagImage(this.code, {super.key, required this.width, this.soft = false});

  // 柔化参数（亮度 97%、饱和度 92%、对比度 98%、暖色 3%、模糊 0.5）
  static const double _brightness = 0.97;
  static const double _saturation = 0.92;
  static const double _contrast = 0.98;
  static const double _warm = 0.03;
  static const double _blur = 0.5;
  static const List<double> _warmRgb = [222, 196, 170];

  /// 5x4 色彩矩阵：先调饱和度，再调对比度和亮度，最后混入一点暖色。
  static final ColorFilter _softFilter = ColorFilter.matrix(_softMatrix());

  static List<double> _softMatrix() {
    const rw = 0.299, gw = 0.587, bw = 0.114;
    const s = _saturation;
    // 对比度围绕中灰（128）缩放，亮度整体乘一个系数，暖色按比例混入。
    const k = _brightness * _contrast * (1 - _warm);
    const mid = 128.0 * (1 - _contrast) * _brightness * (1 - _warm);
    double off(int i) => mid + _warm * _warmRgb[i];

    List<double> row(int ch) {
      final r = (ch == 0 ? 1 : 0) * s + rw * (1 - s);
      final g = (ch == 1 ? 1 : 0) * s + gw * (1 - s);
      final b = (ch == 2 ? 1 : 0) * s + bw * (1 - s);
      return [
        r * k,
        g * k,
        b * k,
        0,
        off(ch),
      ];
    }

    return [
      ...row(0),
      ...row(1),
      ...row(2),
      0, 0, 0, 1, 0,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final h = width * 3 / 4;
    Widget img = Image.asset(
      'assets/flags/${code.toLowerCase()}.png',
      width: width,
      height: h,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFFBF5EA)),
    );
    if (soft) {
      img = ColorFiltered(
        colorFilter: _softFilter,
        child: ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: _blur, sigmaY: _blur, tileMode: TileMode.clamp),
          child: img,
        ),
      );
    }
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.06),
        border: Border.all(color: const Color(0x33000000), width: 0.6),
        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 2, offset: Offset(0, 1))],
      ),
      clipBehavior: Clip.antiAlias,
      child: img,
    );
  }
}
