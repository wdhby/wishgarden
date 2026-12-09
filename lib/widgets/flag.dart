import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import 'wind.dart';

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

  /// 同一套柔化参数，给会飘动的小旗（[WavingFlag]）复用。
  static ColorFilter get softFilter => _softFilter;
  static const double softBlur = _blur;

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

/// 挂在绳子上的小旗：上沿固定在绳上，旗面像布一样被风吹得轻轻起伏。
/// 柔化参数和 [FlagImage] 的 soft 模式相同。[time] 是花园的时钟（秒），[phase] 让每面旗错开节奏，
/// [tilt] 是旗子随绳子的倾斜（弧度），[calm] 是动态幅度（0~1，系统开了“减少动态效果”时调小）。
class WavingFlag extends StatefulWidget {
  final String code;
  final double width;
  final ValueListenable<double> time;
  final double phase;
  final double tilt;
  final double calm;
  const WavingFlag({
    super.key,
    required this.code,
    required this.width,
    required this.time,
    this.phase = 0,
    this.tilt = 0,
    this.calm = 1,
  });

  @override
  State<WavingFlag> createState() => _WavingFlagState();
}

class _WavingFlagState extends State<WavingFlag> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _image;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(WavingFlag old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) _resolve();
  }

  void _resolve() {
    final stream = AssetImage('assets/flags/${widget.code.toLowerCase()}.png')
        .resolve(createLocalImageConfiguration(context));
    if (_stream?.key == stream.key) return;
    _unlisten();
    _failed = false;
    _stream = stream;
    _listener = ImageStreamListener(
      (info, sync) {
        final old = _image;
        _image = info.image.clone();
        old?.dispose();
        // 同步回调发生在 build 之前，不需要再 setState
        if (!sync && mounted) setState(() {});
      },
      onError: (_, __) {
        if (mounted) setState(() => _failed = true);
      },
    );
    stream.addListener(_listener!);
  }

  void _unlisten() {
    final l = _listener;
    if (l != null) _stream?.removeListener(l);
    _listener = null;
    _stream = null;
  }

  @override
  void dispose() {
    _unlisten();
    _image?.dispose();
    _image = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.width,
      height: widget.width * 3 / 4,
      child: CustomPaint(
        painter: _WavePainter(
          image: _failed ? null : _image,
          time: widget.time,
          phase: widget.phase,
          tilt: widget.tilt,
          calm: widget.calm,
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  final ui.Image? image;
  final ValueListenable<double> time;
  final double phase, tilt, calm;
  _WavePainter({
    required this.image,
    required this.time,
    required this.phase,
    required this.tilt,
    required this.calm,
  }) : super(repaint: time);

  static const _rows = 12;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final w = size.width, h = size.height;
    final rowH = h / _rows;
    final wind = gardenWind(t) * calm;
    final amp = w * 0.14 * wind;

    // 每一行布向左右偏多少：越靠下越大，波从上往下传
    double dxAt(double v) => amp * math.pow(v, 1.3).toDouble() * math.sin(t * 2.6 - v * 3.6 + phase);

    final xs = List<double>.filled(_rows + 1, 0);
    final ys = List<double>.filled(_rows + 1, 0);
    for (var i = 0; i <= _rows; i++) {
      xs[i] = dxAt(i / _rows);
      if (i > 0) {
        // 布的长度不变：偏得越多，纵向就收得越多
        final step = xs[i] - xs[i - 1];
        ys[i] = ys[i - 1] + math.sqrt(math.max(rowH * rowH - step * step, rowH * rowH * 0.25));
      }
    }

    canvas.save();
    // 整面旗以上沿中点为轴，随绳子倾斜，并随风轻轻摆
    canvas.translate(w / 2, 0);
    canvas.rotate(tilt + math.sin(t * 0.9 + phase * 1.7) * 0.05 * calm);
    canvas.translate(-w / 2, 0);

    final outline = Path()..moveTo(xs[0], ys[0]);
    for (var i = 1; i <= _rows; i++) {
      outline.lineTo(xs[i], ys[i]);
    }
    for (var i = _rows; i >= 0; i--) {
      outline.lineTo(w + xs[i], ys[i]);
    }
    outline.close();

    // 淡淡的投影
    canvas.drawPath(
      outline.shift(const Offset(0, 1)),
      Paint()
        ..color = const Color(0x26000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );

    final img = image;
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true
      ..colorFilter = FlagImage.softFilter;
    // 取图时像 BoxFit.cover 一样裁成 4:3
    var srcX = 0.0, srcY = 0.0, srcW = 1.0, srcH = 1.0;
    if (img != null) {
      final iw = img.width.toDouble(), ih = img.height.toDouble();
      if (iw / ih > 4 / 3) {
        srcW = ih * 4 / 3;
        srcH = ih;
        srcX = (iw - srcW) / 2;
      } else {
        srcW = iw;
        srcH = iw * 3 / 4;
        srcY = (ih - srcH) / 2;
      }
    }

    for (var i = 0; i < _rows; i++) {
      final xc = (xs[i] + xs[i + 1]) / 2;
      final dst = Rect.fromLTRB(xc, ys[i], xc + w, ys[i + 1] + 0.6);
      if (img != null) {
        final src = Rect.fromLTWH(srcX, srcY + srcH * i / _rows, srcW, srcH / _rows);
        canvas.drawImageRect(img, src, dst, paint);
      } else {
        canvas.drawRect(dst, Paint()..color = const Color(0xFFFBF5EA));
      }
      // 布面的明暗：朝一边倾的地方略暗，朝另一边的略亮
      final slope = (xs[i + 1] - xs[i]) / rowH;
      final a = (slope.abs() * 70).clamp(0, 34).round();
      if (a > 2) {
        canvas.drawRect(
          dst,
          Paint()..color = (slope > 0 ? Colors.black : Colors.white).withAlpha(slope > 0 ? a ~/ 2 : a),
        );
      }
    }

    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = const Color(0x33000000),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) =>
      old.image != image || old.phase != phase || old.tilt != tilt || old.calm != calm;
}
