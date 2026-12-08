import 'dart:ui' as ui;

import 'place.dart';

/// 危机内容识别：只在本机运行，命中时只给本人看求助热线，内容不上传。
/// 关键词识别一定会有漏判和误判，这只是尽力而为。
class Crisis {
  static const _phrases = <String>[
    '不想活', '想死', '去死', '自杀', '轻生', '活不下去', '结束生命', '了结自己', '结束自己',
    '割腕', '跳楼', '吃药死', '没有活下去',
    'kill myself', 'suicide', 'end my life', 'want to die', 'self harm', 'self-harm',
    'hurt myself', 'not worth living',
  ];

  static bool detect(String text) {
    final lower = text.toLowerCase();
    final compact = lower.replaceAll(RegExp(r'\s+'), '');
    for (final p in _phrases) {
      if (lower.contains(p) || compact.contains(p.replaceAll(' ', ''))) return true;
    }
    return false;
  }

  /// ⚠ 上线前请逐条核实号码。
  static List<Helpline> helplines() {
    // 按手机时区推出的国家选热线；系统语言地区（常设成美国英语）只作后备
    final cc = (Place.lastCountry ?? ui.PlatformDispatcher.instance.locale.countryCode)?.toUpperCase();
    switch (cc) {
      case 'GB':
      case 'IE':
        return const [
          Helpline('Samaritans（免费，24 小时）', '116123', '116 123'),
          Helpline('紧急情况', '999', '999'),
        ];
      case 'US':
        return const [
          Helpline('988 心理危机热线', '988', '988'),
          Helpline('紧急情况', '911', '911'),
        ];
      case 'CA':
        return const [
          Helpline('9-8-8 自杀危机热线', '988', '988'),
          Helpline('紧急情况', '911', '911'),
        ];
      case 'AU':
        return const [
          Helpline('Lifeline（24 小时）', '131114', '13 11 14'),
          Helpline('紧急情况', '000', '000'),
        ];
      case 'CN':
        return const [
          Helpline('心理援助热线（上线前请核实）', '12356', '12356'),
          Helpline('紧急情况', '120', '120'),
        ];
      default:
        return const [
          Helpline('请拨打当地的急救电话', '112', '112'),
        ];
    }
  }
}

class Helpline {
  final String name;
  final String dial;
  final String display;
  const Helpline(this.name, this.dial, this.display);
}
