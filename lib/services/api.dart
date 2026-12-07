import 'package:supabase_flutter/supabase_flutter.dart';

/// 所有服务器交互都在这里。客户端不直接读写表，只调用数据库函数。
/// 注意：愿望文字永远不会出现在这个文件里。
class Api {
  static SupabaseClient get _c => Supabase.instance.client;

  static Future<void> signInIfNeeded() async {
    if (_c.auth.currentSession == null) {
      await _c.auth.signInAnonymously();
    }
  }

  static Future<void> ensureProfile(String city, String country) async {
    await _c.rpc('ensure_profile', params: {'p_city': city, 'p_country': country});
  }

  static Future<void> logOpen() async {
    await _c.rpc('log_open');
  }

  static Future<OnboardingStatus> onboardingStatus() async {
    final r = await _c.rpc('onboarding_status');
    return OnboardingStatus.fromJson(Map<String, dynamic>.from(r as Map));
  }

  /// 返回新愿望的 id。category 为 null 表示“不说”。
  static Future<String> plantWish(String? category) async {
    final r = await _c.rpc('plant_wish', params: {'p_category': category ?? ''});
    return r as String;
  }

  static Future<StrangerWish?> nextWishToWater({List<String> exclude = const []}) async {
    final r = await _c.rpc('next_wish_to_water', params: {'p_exclude': exclude});
    final list = (r as List?) ?? const [];
    if (list.isEmpty) return null;
    return StrangerWish.fromJson(Map<String, dynamic>.from(list.first as Map));
  }

  static Future<WaterResult> waterWish(String wishId) async {
    final r = await _c.rpc('water_wish', params: {'p_wish': wishId});
    return WaterResult.fromJson(Map<String, dynamic>.from(r as Map));
  }

  /// 浇过水之后，从预设的几句里选一句祝福送给对方
  static Future<void> blessWish(String wishId, String code) async {
    await _c.rpc('bless_wish', params: {'p_wish': wishId, 'p_code': code});
  }

  static Future<WishSummary> myWishSummary() async {
    final r = await _c.rpc('my_wish_summary');
    return WishSummary.fromJson(Map<String, dynamic>.from(r as Map));
  }

  /// kind: 'fulfilled' 实现了 / 'released' 放下了
  static Future<ResolveResult> resolveWish(String kind, String? thanks) async {
    final r = await _c.rpc('resolve_wish', params: {'p_kind': kind, 'p_thanks': thanks});
    return ResolveResult.fromJson(Map<String, dynamic>.from(r as Map));
  }

  static Future<List<Echo>> myEchoes() async {
    final r = await _c.rpc('my_echoes');
    return ((r as List?) ?? const [])
        .map((e) => Echo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> markEchoesSeen() async {
    await _c.rpc('mark_echoes_seen');
  }

  static Future<void> deleteMyData() async {
    await _c.rpc('delete_my_data');
    await _c.auth.signOut();
  }
}

int _i(dynamic v) => (v as num?)?.toInt() ?? 0;
bool _b(dynamic v) => v == true;
List<String> _strList(dynamic v) =>
    ((v as List?) ?? const []).map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
List<BlessingItem> _items(dynamic v) => ((v as List?) ?? const [])
    .map((e) => BlessingItem.fromJson(Map<String, dynamic>.from(e as Map)))
    .where((b) => b.code.isNotEmpty)
    .toList();

/// 收到的一句祝福：只知道来自哪个国家、是不是园丁，不知道是谁
class BlessingItem {
  final String? country;
  final String code;
  final bool gardener;
  BlessingItem(this.country, this.code, this.gardener);
  factory BlessingItem.fromJson(Map<String, dynamic> j) =>
      BlessingItem(j['country'] as String?, (j['code'] ?? '').toString(), _b(j['gardener']));
}

class OnboardingStatus {
  final int strangerWaterings;
  final bool hasGrowingWish;
  final bool othersAvailable;
  final bool canPlant;
  OnboardingStatus(this.strangerWaterings, this.hasGrowingWish, this.othersAvailable, this.canPlant);
  factory OnboardingStatus.fromJson(Map<String, dynamic> j) => OnboardingStatus(
      _i(j['stranger_waterings']), _b(j['has_growing_wish']), _b(j['others_available']), _b(j['can_plant']));
}

class WishSummary {
  final bool hasWish;
  final String? wishId;
  final String? category;
  final int stage;
  final int dayNumber;
  final int visitors24h;
  final int countries24h;
  final int visitorsTotal;
  final int countriesTotal;
  final bool gardener24h;
  final bool selfWateredToday;
  final List<String> countriesToday;
  final List<String> countriesAll;
  final List<MapEntry<String, int>> blessingsToday;
  final List<BlessingItem> blessingItemsToday;
  final List<BlessingItem> blessingItemsRecent;
  WishSummary({
    required this.hasWish,
    this.wishId,
    this.category,
    this.stage = 1,
    this.dayNumber = 1,
    this.visitors24h = 0,
    this.countries24h = 0,
    this.visitorsTotal = 0,
    this.countriesTotal = 0,
    this.gardener24h = false,
    this.selfWateredToday = false,
    this.countriesToday = const [],
    this.countriesAll = const [],
    this.blessingsToday = const [],
    this.blessingItemsToday = const [],
    this.blessingItemsRecent = const [],
  });

  int get blessingCountToday => blessingItemsToday.isNotEmpty
      ? blessingItemsToday.length
      : blessingsToday.fold(0, (a, e) => a + e.value);
  factory WishSummary.fromJson(Map<String, dynamic> j) => WishSummary(
        hasWish: _b(j['has_wish']),
        wishId: j['wish_id'] as String?,
        category: j['category'] as String?,
        stage: j['stage'] == null ? 1 : _i(j['stage']),
        dayNumber: j['day_number'] == null ? 1 : _i(j['day_number']),
        visitors24h: _i(j['visitors_24h']),
        countries24h: _i(j['countries_24h']),
        visitorsTotal: _i(j['visitors_total']),
        countriesTotal: _i(j['countries_total']),
        gardener24h: _b(j['gardener_24h']),
        selfWateredToday: _b(j['self_watered_today']),
        countriesToday: _strList(j['countries_24h_list']),
        countriesAll: _strList(j['countries_total_list']),
        blessingItemsToday: _items(j['blessing_items_24h']),
        blessingItemsRecent: _items(j['blessing_items_recent']),
        blessingsToday: ((j['blessings_24h'] as List?) ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .map((m) => MapEntry(m['code'].toString(), _i(m['n'])))
            .toList(),
      );
}

class StrangerWish {
  final String wishId;
  final String? city;
  final String? countryCode;
  final String? category;
  final int dayNumber;
  final int watered24h;
  final int stage;
  StrangerWish(this.wishId, this.city, this.countryCode, this.category, this.dayNumber, this.watered24h, this.stage);
  factory StrangerWish.fromJson(Map<String, dynamic> j) => StrangerWish(
      j['wish_id'] as String,
      j['city'] as String?,
      j['country_code'] as String?,
      j['category'] as String?,
      _i(j['day_number']),
      _i(j['watered_24h']),
      j['stage'] == null ? 2 : _i(j['stage']));
}

class WaterResult {
  final bool inserted;
  final int strangersWateredToday;
  WaterResult(this.inserted, this.strangersWateredToday);
  factory WaterResult.fromJson(Map<String, dynamic> j) =>
      WaterResult(_b(j['inserted']), _i(j['strangers_watered_today']));
}

class ResolveResult {
  final int echoesSent;
  final int visitorsTotal;
  final int countriesTotal;
  final int days;
  ResolveResult(this.echoesSent, this.visitorsTotal, this.countriesTotal, this.days);
  factory ResolveResult.fromJson(Map<String, dynamic> j) => ResolveResult(
      _i(j['echoes_sent']), _i(j['visitors_total']), _i(j['countries_total']), _i(j['days']));
}

class Echo {
  final int id;
  final String kind;
  final String? thanksCode;
  Echo(this.id, this.kind, this.thanksCode);
  factory Echo.fromJson(Map<String, dynamic> j) =>
      Echo(_i(j['id']), j['kind'] as String, j['thanks_code'] as String?);
}

const thanksLabels = <String, String>{
  'thanks': '谢谢你们',
  'did_it': '我做到了',
  'wish_you_well': '愿你们也好',
};

/// 把服务器错误翻译成用户看得懂的话
String friendlyError(Object e) {
  final msg = e is PostgrestException ? e.message : e.toString();
  if (msg.contains('water_others_first')) return '先为别人浇几次水，就可以种下自己的愿望了。';
  if (msg.contains('already_has_wish')) return '你已经有一个正在生长的愿望了。';
  if (msg.contains('wish_not_available')) return '这个愿望刚刚被它的主人放下或实现了。';
  if (msg.contains('daily_limit')) return '今天已经浇了很多水了，明天再来吧。';
  if (msg.contains('no_growing_wish')) return '没有找到正在生长的愿望。';
  if (msg.contains('water_first')) return '先浇一次水，再送祝福。';
  if (msg.contains('Could not find the function') || msg.contains('PGRST202')) {
    return '花园的服务器需要更新：请在 Supabase 里运行最新的数据库脚本。';
  }
  if (e is AuthException || msg.contains('SocketException') || msg.contains('Failed host lookup')) {
    return '连不上花园，请检查网络后再试。';
  }
  final code = e is PostgrestException ? (e.code ?? '') : e.runtimeType.toString();
  final short = msg.length > 120 ? '${msg.substring(0, 120)}…' : msg;
  return '出了点问题，请稍后再试。\n（$code $short）';
}
