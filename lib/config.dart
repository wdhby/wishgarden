/// 服务器地址在运行时通过 --dart-define 传入，不写进代码：
/// flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  /// 编译时由 GitHub Actions 传入本次提交的编号，显示在设置页底部
  static const buildVersion = String.fromEnvironment('BUILD_VERSION', defaultValue: 'dev');
  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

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

/// 我的愿望种在花园里长椅旁边的石台上。坐标是在花园图里的比例位置（两张昼夜图布局相同）。
const wishSpotX = 0.685;
const wishSpotY = 0.452;
const gardenImageWidth = 1080.0;
const gardenImageHeight = 1935.0;

/// 预设祝福语：浇完水后，陌生人只能从这几句里选一句送给愿望的主人。
/// 代码要和数据库 bless_wish() 里的列表一致。
const blessingLabels = <String, String>{
  'not_alone': '无论你在经历什么，你都不是一个人。',
  'on_your_side': '虽然不认识你，但我站在你这边。',
  'getting_better': '慢慢来，一切都会好起来的。',
  'peace': '愿你平安喜乐，所愿皆成。',
  'be_gentle': '愿今天的阳光和微风都偏爱你。',
  'sweet_dreams': '愿你今晚有个好梦，醒来满心欢喜。',
};

const _countryZh = <String, String>{
  'GB': '英国', 'IE': '爱尔兰', 'FR': '法国', 'DE': '德国', 'AT': '奥地利', 'CH': '瑞士', 'NL': '荷兰',
  'BE': '比利时', 'ES': '西班牙', 'PT': '葡萄牙', 'IT': '意大利', 'SE': '瑞典', 'NO': '挪威', 'DK': '丹麦',
  'FI': '芬兰', 'PL': '波兰', 'GR': '希腊', 'CN': '中国', 'HK': '中国香港', 'MO': '中国澳门', 'TW': '中国台湾',
  'JP': '日本', 'KR': '韩国', 'SG': '新加坡', 'MY': '马来西亚', 'TH': '泰国', 'VN': '越南', 'ID': '印度尼西亚',
  'PH': '菲律宾', 'IN': '印度', 'AE': '阿联酋', 'TR': '土耳其', 'IL': '以色列', 'AU': '澳大利亚',
  'NZ': '新西兰', 'US': '美国', 'CA': '加拿大', 'MX': '墨西哥', 'BR': '巴西', 'AR': '阿根廷', 'CL': '智利',
  'ZA': '南非', 'KE': '肯尼亚', 'NG': '尼日利亚', 'EG': '埃及', 'RU': '俄罗斯', 'UA': '乌克兰',
};

/// 两位国家代码 → 国旗表情（GB → 🇬🇧）。不是两个字母时返回地球图标。
String flagEmoji(String code) {
  final c = code.toUpperCase();
  if (c.length != 2 || !RegExp(r'^[A-Z]{2}$').hasMatch(c)) return '🌍';
  return String.fromCharCodes(c.codeUnits.map((u) => 0x1F1E6 + u - 0x41));
}

String countryLabel(String code) => _countryZh[code.toUpperCase()] ?? code.toUpperCase();
