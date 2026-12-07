import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config.dart';
import '../services/sound.dart';

/// 穿过云雾：云从四周涌来遮住画面，新的花园在云后面出现，云再向外散开。
/// 前进（去别人的花园）和返回都用它。
Route<T> cloudRoute<T>(Widget page) => _CloudRoute<T>(page);

class _CloudRoute<T> extends PageRouteBuilder<T> {
  _CloudRoute(Widget page)
      : super(
          opaque: false,
          transitionDuration: const Duration(milliseconds: 1900),
          reverseTransitionDuration: const Duration(milliseconds: 1500),
          pageBuilder: (_, __, ___) => page,
          transitionsBuilder: (context, animation, _, child) {
            return AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (context, child) {
                final t = animation.value;
                // 新页面在云最浓的时候才出现
                final show = ((t - 0.42) / 0.16).clamp(0.0, 1.0);
                return Stack(fit: StackFit.expand, children: [
                  Opacity(opacity: show, child: child),
                  IgnorePointer(
                    child: CustomPaint(painter: _CloudPainter(t, isNightNow())),
                  ),
                ]);
              },
            );
          },
        );

  /// 系统开了“减少动态效果”时，Flutter 会把动画压缩到原来的 1/20（不到 0.1 秒，看起来就像没有动画）。
  /// 穿过云雾是这个 App 的核心体验，所以这里保留原来的时长。
  @override
  AnimationController createAnimationController() {
    return AnimationController(
      duration: transitionDuration,
      reverseDuration: reverseTransitionDuration,
      debugLabel: 'cloud',
      vsync: navigator!,
      animationBehavior: AnimationBehavior.preserve,
    );
  }
}

/// 推入一个云雾页面，并播放风声
Future<T?> goThroughClouds<T>(BuildContext context, Widget page, {bool replace = false}) {
  Sound.sfx('cloud');
  final nav = Navigator.of(context);
  return replace ? nav.pushReplacement<T, dynamic>(cloudRoute<T>(page)) : nav.push<T>(cloudRoute<T>(page));
}

class _Puff {
  final double angle, dist, size, speed;
  _Puff(this.angle, this.dist, this.size, this.speed);
}

final List<_Puff> _puffs = () {
  final r = math.Random(11);
  return List.generate(26, (_) {
    return _Puff(r.nextDouble() * math.pi * 2, 0.15 + r.nextDouble() * 0.55, 0.18 + r.nextDouble() * 0.22,
        0.7 + r.nextDouble() * 0.6);
  });
}();

class _CloudPainter extends CustomPainter {
  final double t;
  final bool night;
  _CloudPainter(this.t, this.night);

  @override
  void paint(Canvas canvas, Size size) {
    // 浓度：0 → 1（遮住）→ 0（散开）
    final double density;
    if (t < 0.42) {
      density = Curves.easeIn.transform(t / 0.42);
    } else if (t < 0.6) {
      density = 1;
    } else {
      density = 1 - Curves.easeOut.transform((t - 0.6) / 0.4);
    }
    if (density <= 0.001) return;

    final base = night ? const Color(0xFF8D97B3) : const Color(0xFFFFFBF4);
    final puffColor = night ? const Color(0xFFB9C1D8) : Colors.white;
    final c = size.center(Offset.zero);
    final unit = size.shortestSide;

    // 一层均匀的雾
    canvas.drawRect(Offset.zero & size, Paint()..color = base.withAlpha((density * 225).round()));

    // 一团团的云：从中心向外飘，越来越大，像是从云中穿过
    for (final p in _puffs) {
      final travel = 0.35 + t * 1.3 * p.speed;
      final pos = c + Offset(math.cos(p.angle), math.sin(p.angle) * 1.4) * (p.dist * travel * unit);
      final radius = p.size * unit * (0.7 + t * 1.8);
      canvas.drawCircle(
        pos,
        radius,
        Paint()
          ..color = puffColor.withAlpha((density * 210).round())
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.45),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CloudPainter old) => old.t != t || old.night != night;
}
