import 'dart:ui' as ui;

import 'package:flutter_timezone/flutter_timezone.dart';

import 'tz_country.dart';

/// 不申请定位权限：城市和国家都取自手机时区（Europe/London → 伦敦、英国）。
/// 只有时区认不出时，才退回用系统的语言地区设置（这个经常和人所在的地方不一致）。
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
    final country = tzCountry[tz] ?? ui.PlatformDispatcher.instance.locale.countryCode ?? '';
    return Place(city, country);
  }
}
