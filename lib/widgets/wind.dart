import 'dart:math' as math;

/// 花园里的“风”：时间 t（秒）→ 0.25~1.0 的强度。
/// 平时是微风，隔一阵稍大一点，小旗和纸灯共用它，所以会一起轻轻摆动。
double gardenWind(double t) {
  final slow = 0.5 + 0.5 * math.sin(t * 0.37);
  final gust = math.max(0.0, math.sin(t * 0.91 + 1.3));
  return (0.25 + 0.5 * slow + 0.25 * gust * gust).clamp(0.25, 1.0).toDouble();
}
