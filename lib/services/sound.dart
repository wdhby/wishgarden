import 'package:just_audio/just_audio.dart';

import 'local_store.dart';

/// 背景音乐（白天/夜晚各一首，首尾已做成无缝循环）+ 交互音效。
/// 所有音效都在 D 五声音阶里，背景音乐为 E 小调 / G 大调，同时响也不冲突。
class Sound {
  static final _music = AudioPlayer();
  static final _sfx = AudioPlayer();
  static final _moment = AudioPlayer(); // 开花那一刻的音乐
  static String? _track;
  static bool _wantMusic = false;

  static Future<void> playMusicFor({required bool night}) async {
    _wantMusic = true;
    if (!LocalStore.musicOn) {
      await _music.pause();
      return;
    }
    final track = night ? 'assets/audio/music_night.mp3' : 'assets/audio/music_day.mp3';
    try {
      if (_track != track) {
        _track = track;
        await _music.setAsset(track);
        await _music.setLoopMode(LoopMode.one);
        await _music.setVolume(1.0); // 音乐文件已统一到 -16 LUFS
      }
      if (!_music.playing) {
        // play() 在播放结束才返回，所以不 await；网页上被浏览器拦截时安静失败，等用户第一次触摸再试
        _music.play().catchError((_) {});
      }
    } catch (_) {
      // 声音失败不影响使用
    }
  }

  /// 每次触摸屏幕时调用：如果应该在放音乐却没在放（网页版被浏览器拦截的情况），就补上
  static void userGesture({required bool night}) {
    if (_wantMusic && LocalStore.musicOn && !_music.playing && !_moment.playing) {
      playMusicFor(night: night);
    }
  }

  static Future<void> pauseAll() async {
    await _music.pause();
    await _moment.pause();
  }

  static Future<void> resume({required bool night}) async {
    if (_wantMusic) await playMusicFor(night: night);
  }

  static Future<void> applySettings({required bool night}) async {
    if (LocalStore.musicOn) {
      await playMusicFor(night: night);
    } else {
      await _music.pause();
    }
  }

  /// name: water_self / water_other / visit / bloom / release / cloud
  static Future<void> sfx(String name) async {
    if (!LocalStore.sfxOn) return;
    try {
      await _sfx.setAsset('assets/audio/sfx_$name.mp3');
      await _sfx.setVolume(0.7); // 音效比音乐轻约 7 dB
      _sfx.play().catchError((_) {});
    } catch (_) {}
  }

  /// 愿望开花：背景音乐让位给一段完整的开花音乐，结束后再回来
  static Future<void> playBloomMoment({required bool night}) async {
    await sfx('bloom');
    if (!LocalStore.musicOn) return;
    try {
      await _music.pause();
      await _moment.setAsset('assets/audio/music_bloom.mp3');
      await _moment.setVolume(1.0);
      _moment.play().then((_) => playMusicFor(night: night)).catchError((_) {});
    } catch (_) {}
  }
}
