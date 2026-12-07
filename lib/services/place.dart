import 'dart:ui' as ui;

import 'package:flutter_timezone/flutter_timezone.dart';

/// 不申请定位权限：城市取自手机时区（Europe/London → London），国家取自系统地区设置。
class Place {
  final String city;
  final String country;
  const Place(this.city, this.country);

  static Future<Place> detect() async {
    var tz = '';
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz = info.identifier;
    } catch (_) {}
    final city = tz.contains('/') ? tz.split('/').last.replaceAll('_', ' ') : '';
    final country = ui.PlatformDispatcher.instance.locale.countryCode ?? '';
    return Place(city, country);
  }
}
