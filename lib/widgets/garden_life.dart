import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../config.dart';
import '../services/api.dart';
import '../theme.dart';
import 'flag.dart';
import 'wind.dart';

/// 花园图上的一个位置：用图的宽高比例表示（和 config.dart 里 wishSpotX/Y 一样的坐标），
/// 再换算成屏幕上的点。镜像花园左右翻转。
class GardenMap {
  final double dx, dy, w, h;
  final bool mirrored;
  const GardenMap(this.dx, this.dy, this.w, this.h, this.mirrored);

  Offset at(double fx, double fy) => Offset(dx + (mirrored ? 1 - fx : fx) * w, dy + fy * h);
  double get unit => w;
}

/// 来访留下的痕迹
class GardenTraces {
  /// 小路边开出的小花数量（每位陌生人一朵，最多 [maxFlowers]）
  final int flowers;

  /// 从第几朵开始是“上次打开之后新开的”，这些花会慢慢长出来
  final int newFrom;

  /// 长椅上空的纸灯，每盏是一句收到的祝福
  final List<BlessingItem> lanterns;

  /// 凉亭下的小旗，每面是一个来访过的国家
  final List<String> countries;

  const GardenTraces({this.flowers = 0, this.newFrom = 0, this.lanterns = const [], this.countries = const []});
  static const none = GardenTraces();
}

const maxFlowers = 40;

/// 小花的位置：都在草地上、避开石板路（花园图的比例坐标）
const _flowerSpots = <List<double>>[
  [0.47, 0.565], [0.20, 0.58], [0.63, 0.485], [0.43, 0.455], [0.56, 0.56], [0.24, 0.60], [0.70, 0.60],
  [0.52, 0.475], [0.15, 0.49], [0.50, 0.62], [0.78, 0.49], [0.27, 0.62], [0.55, 0.64], [0.35, 0.47],
  [0.17, 0.56], [0.68, 0.495], [0.62, 0.645], [0.30, 0.635], [0.58, 0.41], [0.13, 0.535], [0.47, 0.47],
  [0.66, 0.625], [0.75, 0.58], [0.22, 0.49], [0.33, 0.65], [0.55, 0.46], [0.86, 0.51], [0.09, 0.52],
  [0.58, 0.66], [0.31, 0.49], [0.72, 0.48], [0.52, 0.585], [0.25, 0.47], [0.60, 0.425], [0.12, 0.50],
  [0.50, 0.445], [0.45, 0.60], [0.82, 0.50], [0.36, 0.665], [0.64, 0.665],
];

/// 纸灯挂在树冠下沿的枝上。每项 = [挂点x, 挂点y, 灯心x, 灯心y]（花园图的比例坐标）：
/// 挂点在树叶的边缘里，灯在它正下方，中间是一段吊绳。
/// 前几项分散在不同的树上，这样只收到几句祝福时也不会挤在一起。
const _lanternSpots = <List<double>>[
  [0.5833, 0.3576, 0.5889, 0.3928],
  [0.8222, 0.4403, 0.8278, 0.4744],
  [0.6926, 0.3628, 0.7000, 0.3969],
  [0.7259, 0.3990, 0.7315, 0.4331],
  [0.5481, 0.3276, 0.5426, 0.3607],
  [0.9028, 0.4393, 0.9093, 0.4729],
  [0.4352, 0.3090, 0.4315, 0.3432],
  [0.8611, 0.3835, 0.8667, 0.4165],
  [0.7731, 0.4083, 0.7796, 0.4434],
  [0.4815, 0.3307, 0.4870, 0.3649],
];

/// 凉亭前面两根柱子之间挂一串小旗
const _buntingFrom = [0.25, 0.405];
const _buntingTo = [0.39, 0.378];

/// 池塘、路灯（用来画水面波光和夜里的灯光）
const _pond = [0.73, 0.535, 0.06, 0.022];
const _lamps = <List<double>>[[0.66, 0.37], [0.16, 0.49]];

const _petalColors = [Color(0xFFF6C6D0), Color(0xFFFFFFFF), Color(0xFFF9DDE3), Color(0xFFFCE8C8)];
const _flowerColors = [
  Color(0xFFF2A7B8), Color(0xFFFFFFFF), Color(0xFFF7D37A), Color(0xFFB9C8F2),
  Color(0xFFE8836B), Color(0xFFD8B4E2),
];
const _flagColors = [
  Color(0xFFE8836B), Color(0xFFF0B85A), Color(0xFF8DB39A), Color(0xFF7FA7D0), Color(0xFFD8B4E2), Color(0xFFF2A7B8),
];

/// 让花园“活”起来：一层持续的环境动画（落花、蝴蝶、云影、萤火虫、波光、灯火），
/// 一层来访痕迹（小花、纸灯、小旗），整体随手机倾斜微微移动。
class GardenLife extends StatefulWidget {
  final GardenMap map;
  final bool night;
  final GardenTraces traces;
  final Widget background;
  final Widget foreground; // 愿望光点等需要一起移动的东西
  const GardenLife({
    super.key,
    required this.map,
    required this.night,
    required this.traces,
    required this.background,
    required this.foreground,
  });

  @override
  State<GardenLife> createState() => _GardenLifeState();
}

class _GardenLifeState extends State<GardenLife> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);
  final _tilt = ValueNotifier<Offset>(Offset.zero);
  StreamSubscription<AccelerometerEvent>? _sensor;
  bool _reduce = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) => _time.value = elapsed.inMicroseconds / 1e6)..start();
    try {
      _sensor = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen(
        (e) {
          if (_reduce) return;
          // 手机倾斜 → 画面向相反方向微移，低通滤波让它柔和
          final target = Offset((-e.x / 4).clamp(-1.0, 1.0), ((e.y - 6) / 4).clamp(-1.0, 1.0));
          _tilt.value = Offset.lerp(_tilt.value, target, 0.08)!;
        },
        onError: (_) {},
        cancelOnError: true,
      );
    } catch (_) {
      // 网页或没有传感器时，就不做倾斜效果
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 系统开了“减少动态效果”：环境动画放慢，不做倾斜
    _reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void dispose() {
    _sensor?.cancel();
    _ticker.dispose();
    _time.dispose();
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.map;
    final tr = widget.traces;
    final shownFlowers = tr.flowers.clamp(0, maxFlowers);

    final scene = Stack(children: [
      Positioned.fill(child: widget.background),
      // 小花
      for (var i = 0; i < shownFlowers; i++) _flower(m, i, i >= tr.newFrom),
      // 小旗
      if (tr.countries.isNotEmpty) _bunting(m, tr.countries),
      // 环境动画（不挡点击）
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(
            painter: _AmbientPainter(_time, m, widget.night, _reduce ? 0.3 : 1.0),
          ),
        ),
      ),
      // 纸灯
      for (var i = 0; i < tr.lanterns.length && i < _lanternSpots.length; i++) ..._lantern(m, i, tr.lanterns[i]),
      Positioned.fill(child: widget.foreground),
    ]);

    // 放大一点点，倾斜移动时边缘不会露底
    return ClipRect(
      child: ValueListenableBuilder<Offset>(
        valueListenable: _tilt,
        child: Transform.scale(scale: 1.04, child: scene),
        builder: (_, t, child) => Transform.translate(offset: t * 10, child: child),
      ),
    );
  }

  Widget _flower(GardenMap m, int i, bool isNew) {
    final s = _flowerSpots[i % _flowerSpots.length];
    final size = (m.unit * 0.026).clamp(9.0, 22.0);
    final p = m.at(s[0], s[1]);
    final color = _flowerColors[i % _flowerColors.length];
    final flower = CustomPaint(size: Size(size, size * 1.5), painter: _FlowerPainter(color));
    return Positioned(
      left: p.dx - size / 2,
      top: p.dy - size * 1.4,
      child: IgnorePointer(
        child: isNew
            ? TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 1400 + 250 * (i % 5)),
                curve: Curves.easeOutBack,
                builder: (_, v, child) => Transform.scale(
                  scale: v.clamp(0.0, 1.2),
                  alignment: Alignment.bottomCenter,
                  child: child,
                ),
                child: flower,
              )
            : flower,
      ),
    );
  }

  /// 一盏纸灯 = 收到的一句祝福。它用一根细绳吊在树枝上，随风像钟摆一样轻轻摆；
  /// 点一下看那句祝福。返回两层：下面是画面（不挡点击），上面是点击区域。
  List<Widget> _lantern(GardenMap m, int i, BlessingItem b) {
    final s = _lanternSpots[i];
    final a = m.at(s[0], s[1]); // 挂在树上的点
    final p = m.at(s[2], s[3]); // 灯心
    final size = (m.unit * 0.042).clamp(16.0, 30.0);
    final hit = math.max(44.0, size * 1.8);
    final left = math.min(a.dx, p.dx) - size * 2;
    final top = a.dy - size * 0.6;
    final right = math.max(a.dx, p.dx) + size * 2;
    final bottom = p.dy + size * 2;
    final origin = Offset(left, top);
    return [
      Positioned(
        left: left,
        top: top,
        width: right - left,
        height: bottom - top,
        child: IgnorePointer(
          child: CustomPaint(
            painter: _LanternPainter(
              time: _time,
              anchor: a - origin,
              center: p - origin,
              lanternSize: size,
              night: widget.night,
              color: _flagColors[i % _flagColors.length],
              phase: i * 1.7,
              calm: _reduce ? 0.2 : 1.0,
            ),
          ),
        ),
      ),
      Positioned(
        left: p.dx - hit / 2,
        top: p.dy - hit / 2,
        width: hit,
        height: hit,
        child: Semantics(
          button: true,
          label: '一句祝福',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _showBlessing(b),
          ),
        ),
      ),
    ];
  }

  Widget _bunting(GardenMap m, List<String> countries) {
    final shown = countries.take(12).toList();
    final a = m.at(_buntingFrom[0], _buntingFrom[1]);
    final b = m.at(_buntingTo[0], _buntingTo[1]);
    final len = (b - a).distance;
    final n = shown.length;
    // 国旗大小固定；国家多到挂不下时才缩小
    final fw = math.min((m.unit * 0.05).clamp(18.0, 34.0), len / (n + 0.5) * 0.9);
    final fh = fw * 3 / 4;
    final sag = len * 0.12;
    Offset point(double u) => Offset.lerp(a, b, u)! + Offset(0, math.sin(u * math.pi) * sag);
    final slope = math.atan2(b.dy - a.dy, b.dx - a.dx);

    final left = math.min(a.dx, b.dx) - fw, top = math.min(a.dy, b.dy) - 6;
    final width = (a.dx - b.dx).abs() + fw * 2, height = (a.dy - b.dy).abs() + sag + fh + 16;
    final origin = Offset(left, top);

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: math.max(height, 44.0),
      child: Semantics(
        button: true,
        label: '来访过的国家',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _showCountries(countries),
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: CustomPaint(painter: _StringPainter(a - origin, b - origin))),
            // 所有小旗放在同一层里统一做极轻的模糊（比每面旗各做一次省力）
            Positioned.fill(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(
                  sigmaX: FlagImage.softBlur,
                  sigmaY: FlagImage.softBlur,
                  tileMode: TileMode.decal,
                ),
                child: Stack(clipBehavior: Clip.none, children: [
                  for (var i = 0; i < n; i++)
                    Builder(builder: (_) {
                      final p = point((i + 1) / (n + 1)) - origin;
                      return Positioned(
                        left: p.dx - fw / 2,
                        top: p.dy,
                        child: WavingFlag(
                          code: shown[i],
                          width: fw,
                          time: _time,
                          phase: i * 0.9,
                          tilt: slope * 0.5,
                          calm: _reduce ? 0.2 : 1.0,
                        ),
                      );
                    }),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }


  void _showBlessing(BlessingItem b) {
    final p = Palette(widget.night);
    final from = b.gardener
        ? '园丁'
        : ((b.country ?? '').isEmpty ? '一位远方的旅人' : '来自${countryLabel(b.country!)}的旅人');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.card,
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$from留下的纸灯', style: sans(14, p.textSoft)),
          const SizedBox(height: 8),
          Text('“${blessingLabels[b.code] ?? ''}”', style: serif(20, p.text, weight: FontWeight.w600, height: 1.5)),
        ]),
        actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('收下'))],
      ),
    );
  }

  void _showCountries(List<String> countries) {
    final p = Palette(widget.night);
    showModalBottomSheet(
      context: context,
      backgroundColor: p.card,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('来自这些地方的旅人来过你的花园', style: serif(20, p.text)),
            const SizedBox(height: 4),
            Text('凉亭下每一面小旗，是一个国家或地区。', style: sans(14, p.textSoft)),
            const SizedBox(height: 14),
            Wrap(spacing: 10, runSpacing: 10, children: [
              for (final c in countries)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: p.bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.cardBorder),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    FlagImage(c, width: 24),
                    const SizedBox(width: 8),
                    Text(countryLabel(c), style: sans(16, p.text, height: 1.2)),
                  ]),
                ),
            ]),
          ]),
        ),
      ),
    );
  }

}

class _AmbientPainter extends CustomPainter {
  final ValueNotifier<double> time;
  final GardenMap m;
  final bool night;
  final double speed;
  _AmbientPainter(this.time, this.m, this.night, this.speed) : super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value * speed;
    if (night) {
      _lampGlow(canvas, t);
      _pondShimmer(canvas, t, const Color(0xFFE9EEFF));
      _fireflies(canvas, t);
    } else {
      _cloudShadows(canvas, t);
      _pondShimmer(canvas, t, Colors.white);
      _petals(canvas, t);
      _butterflies(canvas, t);
    }
  }

  // 白天：落花，从树梢飘到草地
  void _petals(Canvas canvas, double t) {
    for (var i = 0; i < 14; i++) {
      final period = 11.0 + (i * 37 % 9);
      final phase = (i * 0.173) % 1;
      final prog = (t / period + phase) % 1;
      final x0 = 0.08 + (i * 0.0713 % 0.84);
      final fx = x0 + 0.05 * math.sin(t * 0.7 + i) + 0.06 * prog;
      final fy = 0.27 + prog * 0.42;
      final p = m.at(fx, fy);
      final fade = math.sin(prog * math.pi); // 出现和消失都是渐变
      final r = m.unit * (0.006 + 0.002 * (i % 3));
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(t * (0.8 + i % 4 * 0.3) + i);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 1.3),
        Paint()..color = _petalColors[i % _petalColors.length].withAlpha((fade * 220).round()),
      );
      canvas.restore();
    }
  }

  // 白天：两只蝴蝶在草地上慢慢绕
  void _butterflies(Canvas canvas, double t) {
    const centers = [[0.50, 0.53], [0.30, 0.56]];
    const colors = [Color(0xFFF7D37A), Color(0xFFB9C8F2)];
    for (var i = 0; i < 2; i++) {
      final c = centers[i];
      final fx = c[0] + 0.09 * math.sin(t * 0.23 + i * 2) + 0.03 * math.sin(t * 0.9 + i);
      final fy = c[1] + 0.03 * math.sin(t * 0.31 + i) - 0.02 * math.cos(t * 0.7);
      final p = m.at(fx, fy);
      final s = m.unit * 0.012;
      final flap = 0.25 + 0.75 * (math.sin(t * 14 + i * 3)).abs();
      final paint = Paint()..color = colors[i].withAlpha(230);
      for (final dir in [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(center: p + Offset(dir * s * 0.55 * flap, -s * 0.2), width: s * 1.1 * flap, height: s * 1.4),
          paint,
        );
      }
      canvas.drawLine(p + Offset(0, -s * 0.6), p + Offset(0, s * 0.4),
          Paint()..color = const Color(0xFF5C564D)..strokeWidth = math.max(1.0, s * 0.15));
    }
  }

  // 白天：云的影子从草地上缓缓掠过
  void _cloudShadows(Canvas canvas, double t) {
    for (var i = 0; i < 2; i++) {
      final prog = (t / 70 + i * 0.5) % 1;
      final p = m.at(-0.3 + prog * 1.6, 0.44 + i * 0.11);
      final rx = m.unit * 0.32, ry = m.unit * 0.07;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.scale(1, ry / rx);
      canvas.drawCircle(
        Offset.zero,
        rx,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFF3E5A48).withAlpha(30),
            const Color(0xFF3E5A48).withAlpha(0),
          ]).createShader(Rect.fromCircle(center: Offset.zero, radius: rx)),
      );
      canvas.restore();
    }
  }

  // 池塘：几点一闪一闪的波光
  void _pondShimmer(Canvas canvas, double t, Color color) {
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.2, m.unit * 0.0025);
    for (var i = 0; i < 7; i++) {
      final a = i * 0.9;
      final fx = _pond[0] + _pond[2] * 0.8 * math.cos(a) * (0.3 + 0.7 * ((i * 0.37) % 1));
      final fy = _pond[1] + _pond[3] * 0.8 * math.sin(a) * (0.3 + 0.7 * ((i * 0.53) % 1));
      final tw = math.pow(math.max(0, math.sin(t * 1.3 + i * 1.9)), 3).toDouble();
      if (tw < 0.05) continue;
      final p = m.at(fx, fy);
      final len = m.unit * 0.008 * (0.5 + tw);
      paint.color = color.withAlpha((tw * 200).round());
      canvas.drawLine(p - Offset(len, 0), p + Offset(len, 0), paint);
    }
  }

  // 夜里：萤火虫，忽明忽暗地游走
  void _fireflies(Canvas canvas, double t) {
    for (var i = 0; i < 22; i++) {
      final cx = 0.08 + (i * 0.0437 % 0.84);
      final cy = 0.34 + (i * 0.0611 % 0.30);
      final fx = cx + 0.025 * math.sin(t * (0.3 + i % 5 * 0.07) + i);
      final fy = cy + 0.015 * math.cos(t * (0.25 + i % 3 * 0.09) + i * 2);
      final glow = math.pow(math.max(0, math.sin(t * (0.9 + i % 4 * 0.2) + i * 1.3)), 2).toDouble();
      if (glow < 0.03) continue;
      final p = m.at(fx, fy);
      final r = m.unit * 0.004;
      canvas.drawCircle(
        p,
        r * 5,
        Paint()
          ..shader = RadialGradient(colors: [
            const Color(0xFFF3F7B0).withAlpha((glow * 140).round()),
            const Color(0xFFF3F7B0).withAlpha(0),
          ]).createShader(Rect.fromCircle(center: p, radius: r * 5)),
      );
      canvas.drawCircle(p, r, Paint()..color = const Color(0xFFFFFFE0).withAlpha((glow * 255).round()));
    }
  }

  // 夜里：路灯的光轻轻跳动
  void _lampGlow(Canvas canvas, double t) {
    for (var i = 0; i < _lamps.length; i++) {
      final p = m.at(_lamps[i][0], _lamps[i][1]);
      final flick = 0.75 + 0.15 * math.sin(t * 3.1 + i) + 0.1 * math.sin(t * 7.3 + i * 2);
      final r = m.unit * 0.05;
      canvas.drawCircle(
        p,
        r,
        Paint()
          ..shader = RadialGradient(colors: [
            Palette.gold.withAlpha((flick * 120).round()),
            Palette.gold.withAlpha(0),
          ]).createShader(Rect.fromCircle(center: p, radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter old) =>
      old.m.dx != m.dx || old.m.w != m.w || old.night != night || old.speed != speed || old.m.mirrored != m.mirrored;
}

class _FlowerPainter extends CustomPainter {
  final Color color;
  _FlowerPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final head = Offset(w / 2, w * 0.5);
    // 茎和叶
    canvas.drawLine(Offset(w / 2, size.height), head,
        Paint()..color = const Color(0xFF5E8B67)..strokeWidth = math.max(1.0, w * 0.09));
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.68, size.height * 0.78), width: w * 0.36, height: w * 0.16),
        Paint()..color = const Color(0xFF6F9A74));
    // 花瓣
    final petal = Paint()..color = color;
    final edge = Paint()
      ..color = const Color(0xFF8A6A4A).withAlpha(60)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    for (var k = 0; k < 5; k++) {
      final a = k * 2 * math.pi / 5 - math.pi / 2;
      final c = head + Offset(math.cos(a), math.sin(a)) * w * 0.24;
      canvas.drawCircle(c, w * 0.2, petal);
      canvas.drawCircle(c, w * 0.2, edge);
    }
    canvas.drawCircle(head, w * 0.13, Paint()..color = const Color(0xFFF0B85A));
  }

  @override
  bool shouldRepaint(covariant _FlowerPainter old) => old.color != color;
}

class _LanternPainter extends CustomPainter {
  final ValueListenable<double> time;
  final Offset anchor; // 吊绳挂在树上的点（画布坐标）
  final Offset center; // 灯心静止时的位置
  final double lanternSize;
  final bool night;
  final Color color;
  final double phase;
  final double calm;
  _LanternPainter({
    required this.time,
    required this.anchor,
    required this.center,
    required this.lanternSize,
    required this.night,
    required this.color,
    required this.phase,
    required this.calm,
  }) : super(repaint: time);

  static const _wood = Color(0xFF8A6A4A);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final s = lanternSize;
    final wind = gardenWind(t) * calm;
    // 钟摆：绕挂点摆，幅度随风变化，两个频率叠起来更不规律
    final swing = (math.sin(t * 0.9 + phase) * 0.7 + math.sin(t * 1.9 + phase * 1.3) * 0.3) * 0.07 * wind;

    final bw = s * 0.9, bh = s * 1.12; // 灯身
    final rel = center - anchor; // 灯心相对挂点
    final top = rel + Offset(0, -bh / 2); // 灯顶，吊绳系在这里

    canvas.save();
    canvas.translate(anchor.dx, anchor.dy);
    canvas.rotate(swing);

    // 吊绳：上端渐隐，像是藏进了树叶里
    canvas.drawLine(
      Offset.zero,
      top,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..shader = ui.Gradient.linear(
          Offset.zero,
          top,
          [_wood.withAlpha(0), _wood.withAlpha(220)],
          const [0.0, 0.45],
        ),
    );

    // 光晕：夜里更亮，并带一点点忽明忽暗
    final flick = 0.9 + 0.1 * math.sin(t * 2.3 + phase * 2);
    final gr = s * 1.4;
    canvas.drawCircle(
      rel,
      gr,
      Paint()
        ..shader = RadialGradient(colors: [
          Palette.gold.withAlpha(((night ? 150 : 55) * flick).round()),
          Palette.gold.withAlpha(0),
        ]).createShader(Rect.fromCircle(center: rel, radius: gr)),
    );

    // 灯身：中间透着暖光，边缘是纸的颜色
    final body = Rect.fromCenter(center: rel, width: bw, height: bh);
    final paper = Color.lerp(color, Colors.white, night ? 0.3 : 0.2)!;
    canvas.drawOval(
      body,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, 0.15),
          radius: 0.75,
          colors: [const Color(0xFFFFF4D6), paper.withAlpha(235)],
          stops: const [0.15, 1.0],
        ).createShader(body),
    );
    // 灯骨：几道细细的竖线
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = _wood.withAlpha(70);
    canvas.drawOval(Rect.fromCenter(center: rel, width: bw * 0.55, height: bh), rib);
    canvas.drawLine(rel + Offset(0, -bh / 2), rel + Offset(0, bh / 2), rib);
    canvas.drawOval(body, rib);

    // 上下的小木圈
    final woodPaint = Paint()..color = _wood;
    for (final dy in [-bh / 2, bh / 2]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: rel + Offset(0, dy), width: bw * 0.38, height: s * 0.1),
          Radius.circular(s * 0.04),
        ),
        woodPaint,
      );
    }

    // 流苏：比灯身多摆一点，有拖尾的感觉
    final tasselTop = rel + Offset(0, bh / 2 + s * 0.05);
    final tsw = math.sin(t * 2.2 + phase) * 0.3 * wind - swing * 0.6;
    final len = s * 0.34;
    final tip = tasselTop + Offset(math.sin(tsw) * len, math.cos(tsw) * len);
    final tassel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round
      ..color = _wood.withAlpha(200);
    canvas.drawLine(tasselTop, tip, tassel);
    for (final k in [-1.0, 0.0, 1.0]) {
      canvas.drawLine(tip, tip + Offset(math.sin(tsw + k * 0.35) * s * 0.16, math.cos(tsw + k * 0.35) * s * 0.16), tassel);
    }
    canvas.drawCircle(tip, s * 0.04, Paint()..color = paper);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LanternPainter old) =>
      old.anchor != anchor ||
      old.center != center ||
      old.lanternSize != lanternSize ||
      old.night != night ||
      old.color != color ||
      old.phase != phase ||
      old.calm != calm;
}

class _StringPainter extends CustomPainter {
  final Offset a, b;
  _StringPainter(this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    // 一条微微下垂的绳子，两头系在凉亭柱子上
    final sag = (b - a).distance * 0.12;
    final path = Path()..moveTo(a.dx, a.dy);
    for (var k = 1; k <= 20; k++) {
      final u = k / 20;
      final q = Offset.lerp(a, b, u)! + Offset(0, math.sin(u * math.pi) * sag);
      path.lineTo(q.dx, q.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF8A6A4A)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(covariant _StringPainter old) => old.a != a || old.b != b;
}
