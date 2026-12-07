import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api.dart';
import '../services/local_store.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'plant.dart';
import 'settings.dart';
import 'water.dart';

/// 还没有愿望时的首页：介绍 + 先为别人浇三次水，再种下自己的
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  OnboardingStatus? _status;
  String? _error;
  final bool _night = isNightNow();

  @override
  void initState() {
    super.initState();
    Sound.playMusicFor(night: _night);
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await Api.onboardingStatus();
      if (mounted) {
        setState(() {
          _status = s;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _goWater() async {
    LocalStore.introSeen = true;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WaterScreen(onboarding: true)));
    _load();
  }

  void _goPlant() {
    LocalStore.introSeen = true;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlantScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(_night);
    final s = _status;
    final remaining = s == null ? AppConfig.waterBeforePlanting : (AppConfig.waterBeforePlanting - s.strangerWaterings).clamp(0, 99);
    final returning = LocalStore.introSeen;

    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(children: [
        SceneBackground(gardenImage(_night), p),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('愿园', style: serif(26, p.text).copyWith(letterSpacing: 4)),
                const Spacer(),
                IconButton(
                  tooltip: '设置',
                  icon: Icon(Icons.tune, color: p.text),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ]),
              const SizedBox(height: 12),
              Text(returning ? '想再种下一个愿望吗？' : '种下一个只有你看得见的愿望',
                  style: serif(26, p.text)),
              const SizedBox(height: 8),
              Text(
                '世界各地的陌生人不知道它是什么，却会来帮你浇水。你也会为他们浇水。',
                style: sans(16, p.textSoft),
              ),
              const Spacer(),
              if (_error != null) ...[
                Text(_error!, style: sans(15, p.text)),
                const SizedBox(height: 8),
                SecondaryButton('再试一次', onPressed: _load, p: p),
              ] else if (s == null)
                Center(child: CircularProgressIndicator(color: p.textSoft))
              else if (s.canPlant) ...[
                if (s.strangerWaterings > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('你已经陪过 ${s.strangerWaterings} 个陌生人了。', style: sans(15, p.text)),
                  ),
                PrimaryButton('种下我的愿望', onPressed: _goPlant, p: p),
                const SizedBox(height: 12),
                SecondaryButton('先为别人浇水', onPressed: _goWater, p: p),
              ] else ...[
                Text('先为 $remaining 个陌生人浇一次水，就可以种下自己的愿望。',
                    style: sans(16, p.text, weight: FontWeight.w500)),
                const SizedBox(height: 12),
                PrimaryButton('去为陌生人浇水', onPressed: _goWater, p: p, background: Palette.water),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}
