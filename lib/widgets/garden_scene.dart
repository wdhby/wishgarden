import 'package:flutter/material.dart';

import '../config.dart';
import '../theme.dart';
import 'garden_life.dart';

/// 我的花园：整张花园图铺满屏幕，在长椅旁的石台上放一个会呼吸的光点，点它就打开我的愿望。
class GardenScene extends StatelessWidget {
  final bool night;
  final bool hasWish;
  final String label;
  final VoidCallback? onTapWish;

  /// 左右镜像：用来表现“另一座花园”，布局和自己的不一样
  final bool mirrored;

  /// 来访留下的痕迹：小花、纸灯、小旗
  final GardenTraces traces;
  const GardenScene({
    super.key,
    required this.night,
    required this.hasWish,
    required this.label,
    required this.onTapWish,
    this.mirrored = false,
    this.traces = GardenTraces.none,
  });

  @override
  Widget build(BuildContext context) {
    final p = Palette(night);
    return LayoutBuilder(builder: (context, box) {
      // 和 BoxFit.cover 相同的换算，好把光点放在图里长椅的位置
      final scale = [box.maxWidth / gardenImageWidth, box.maxHeight / gardenImageHeight]
          .reduce((a, b) => a > b ? a : b);
      final w = gardenImageWidth * scale, h = gardenImageHeight * scale;
      final dx = (box.maxWidth - w) / 2, dy = (box.maxHeight - h) / 2;
      final spot = Offset(dx + (mirrored ? 1 - wishSpotX : wishSpotX) * w, dy + wishSpotY * h);
      final r = (w * 0.075).clamp(26.0, 60.0);
      final tagW = (r * 4).clamp(200.0, 260.0);

      final background = ColoredBox(
        color: p.bg,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 800),
          child: Transform.flip(
            key: ValueKey(night),
            flipX: mirrored,
            child: Image.asset(gardenImage(night), fit: BoxFit.cover, width: double.infinity, height: double.infinity),
          ),
        ),
      );
      final spotWidget = Stack(children: [
        Positioned(
          left: spot.dx - tagW / 2,
          top: spot.dy - r * 2,
          width: tagW,
          height: r * 4 + 34,
          child: Semantics(
            button: true,
            label: label,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTapWish,
              child: Column(children: [
                SizedBox(width: r * 4, height: r * 4, child: _Glow(radius: r, lit: hasWish)),
                if (label.isNotEmpty) _Tag(label, p),
              ]),
            ),
          ),
        ),
      ]);
      return GardenLife(
        map: GardenMap(dx, dy, w, h, mirrored),
        night: night,
        traces: traces,
        background: background,
        foreground: spotWidget,
      );
    });
  }
}

/// 愿望的光：有愿望时是暖金色、慢慢呼吸；还没有愿望时只是一圈淡淡的虚线，表示“这里留给你”
class _Glow extends StatefulWidget {
  final double radius;
  final bool lit;
  const _Glow({required this.radius, required this.lit});
  @override
  State<_Glow> createState() => _GlowState();
}

class _GlowState extends State<_Glow> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => CustomPaint(painter: _GlowPainter(widget.radius, widget.lit, _c.value)),
    );
  }
}

class _GlowPainter extends CustomPainter {
  final double r;
  final bool lit;
  final double t;
  _GlowPainter(this.r, this.lit, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (lit) {
      final k = 0.85 + 0.25 * Curves.easeInOut.transform(t);
      canvas.drawCircle(
        c,
        r * 1.6 * k,
        Paint()
          ..shader = RadialGradient(colors: [
            Palette.gold.withAlpha(200),
            Palette.gold.withAlpha(70),
            Palette.gold.withAlpha(0),
          ], stops: const [0, 0.45, 1])
              .createShader(Rect.fromCircle(center: c, radius: r * 1.6 * k)),
      );
      canvas.drawCircle(c, r * 0.18, Paint()..color = const Color(0xFFFFF4D6));
    } else {
      final paint = Paint()
        ..color = Colors.white.withAlpha((120 + 80 * t).round())
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      const dashes = 16;
      for (var i = 0; i < dashes; i++) {
        final a0 = i * 2 * 3.14159 / dashes;
        canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.8), a0, 3.14159 / dashes, false, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GlowPainter old) => old.t != t || old.lit != lit;
}

class _Tag extends StatelessWidget {
  final String text;
  final Palette p;
  const _Tag(this.text, this.p);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: p.card.withAlpha(235),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.cardBorder),
      ),
      child: Text(text, maxLines: 1, style: sans(13, p.text, weight: FontWeight.w600, height: 1.2)),
    );
  }
}
