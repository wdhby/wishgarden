/// 服务器地址在运行时通过 --dart-define 传入，不写进代码：
/// flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// 新用户种下自己的愿望之前，要先为别人浇几次水（服务器端同样校验）
  static const waterBeforePlanting = 3;
}

/// 本地时间 06:00–18:59 为白天
bool isNightNow([DateTime? t]) {
  final h = (t ?? DateTime.now()).hour;
  return h < 6 || h >= 19;
}

String plotImage(int stage, bool night) =>
    'assets/images/plot_${night ? 'night' : 'day'}_${stage.clamp(1, 5)}.jpg';

String gardenImage(bool night) => 'assets/images/garden_${night ? 'night' : 'day'}.jpg';

const categoryLabels = <String, String>{
  'health': '健康',
  'family': '家人',
  'study': '学业',
  'work': '工作',
  'peace': '平安',
};

String categoryLabel(String? c) => categoryLabels[c] ?? '没有说';

/// 常见城市的中文名；没有收录的直接显示英文名
const _cityZh = <String, String>{
  'London': '伦敦', 'Manchester': '曼彻斯特', 'Edinburgh': '爱丁堡', 'Dublin': '都柏林',
  'Paris': '巴黎', 'Berlin': '柏林', 'Vienna': '维也纳', 'Zurich': '苏黎世', 'Madrid': '马德里',
  'Lisbon': '里斯本', 'Rome': '罗马', 'Amsterdam': '阿姆斯特丹', 'Stockholm': '斯德哥尔摩',
  'Shanghai': '上海', 'Chongqing': '重庆', 'Urumqi': '乌鲁木齐', 'Hong Kong': '香港', 'Macau': '澳门',
  'Taipei': '台北', 'Tokyo': '东京', 'Seoul': '首尔', 'Singapore': '新加坡', 'Bangkok': '曼谷',
  'Kuala Lumpur': '吉隆坡', 'Sydney': '悉尼', 'Melbourne': '墨尔本', 'Auckland': '奥克兰',
  'New York': '纽约', 'Los Angeles': '洛杉矶', 'Chicago': '芝加哥', 'Toronto': '多伦多',
  'Vancouver': '温哥华', 'Nairobi': '内罗毕', 'Dubai': '迪拜', 'Sao Paulo': '圣保罗',
};

String cityLabel(String? city) {
  if (city == null || city.isEmpty) return '远方';
  return _cityZh[city] ?? city;
}
