import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本机存储。
/// - 愿望文字：只放在系统的加密存储里（iOS 钥匙串 / Android 加密存储），从不上传。
/// - 设置：普通偏好设置。
class LocalStore {
  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static late SharedPreferences _prefs;

  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // ── 愿望文字 ──
  static Future<void> saveWishText(String wishId, String text) =>
      _secure.write(key: 'wish_$wishId', value: text);
  static Future<String?> readWishText(String wishId) => _secure.read(key: 'wish_$wishId');
  static Future<void> deleteEverything() async {
    await _secure.deleteAll();
    await _prefs.clear();
  }

  // ── 设置 ──
  static bool get musicOn => _prefs.getBool('music_on') ?? true;
  static set musicOn(bool v) => _prefs.setBool('music_on', v);

  static bool get sfxOn => _prefs.getBool('sfx_on') ?? true;
  static set sfxOn(bool v) => _prefs.setBool('sfx_on', v);

  static bool get introSeen => _prefs.getBool('intro_seen') ?? false;
  static set introSeen(bool v) => _prefs.setBool('intro_seen', v);

  /// 上次打开时看到的累计来访人数，用来判断要不要响一声“有陌生人来过”
  static int lastSeenVisitors(String wishId) => _prefs.getInt('visitors_$wishId') ?? 0;
  static void setLastSeenVisitors(String wishId, int n) => _prefs.setInt('visitors_$wishId', n);
}
