import 'package:flutter/material.dart';

/// 小国旗图片（来自开源的 flag-icons，MIT 许可，assets/flags/）。
/// 找不到这个国家时，显示一块浅色的空白旗面。
class FlagImage extends StatelessWidget {
  final String code;
  final double width;
  const FlagImage(this.code, {super.key, required this.width});

  @override
  Widget build(BuildContext context) {
    final h = width * 3 / 4;
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(width * 0.06),
        border: Border.all(color: const Color(0x33000000), width: 0.6),
        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 2, offset: Offset(0, 1))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/flags/${code.toLowerCase()}.png',
        width: width,
        height: h,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFFBF5EA)),
      ),
    );
  }
}
