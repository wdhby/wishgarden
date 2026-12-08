import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api.dart';
import '../services/local_store.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/clouds.dart';
import '../widgets/common.dart';
import '../widgets/garden_life.dart';
import '../widgets/garden_scene.dart';
import '../widgets/wish_sheet.dart';
import 'plant.dart';
import 'settings.dart';
import 'visit.dart';

/// 主界面：我自己的花园。长椅旁的石台是我种愿望的地方，点它看愿望；
/// 下面的按钮穿过云雾，去别人的花园浇水。
class HomeScreen extends StatefulWidget {
  final bool justPlanted;
  const HomeScreen({super.key, this.justPlanted = false});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  WishSummary? _s;
  OnboardingStatus? _o;
  String? _error;
  bool _night = isNightNow();
  int _seenBefore = 1 << 30; // 上次打开时已经有几位访客：之后来的人开出的小花会“长出来”

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Sound.playMusicFor(night: _night);
    _load(first: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load({bool first = false}) async {
    try {
      final s = await Api.myWishSummary();
      final o = s.hasWish ? null : await Api.onboardingStatus();
      if (!mounted) return;
      final night = isNightNow();
      if (night != _night) Sound.playMusicFor(night: night);
      setState(() {
        _s = s;
        _o = o;
        _error = null;
        _night = night;
      });
      if (s.hasWish) {
        // 有新的陌生人来过：远处一声小钟
        final seen = LocalStore.lastSeenVisitors(s.wishId!);
        if (first) setState(() => _seenBefore = seen);
        if (s.visitorsTotal > seen) {
          if (!first || seen > 0 || !widget.justPlanted) Sound.sfx('visit');
          LocalStore.setLastSeenVisitors(s.wishId!, s.visitorsTotal);
        }
      }
      final echoes = await Api.myEchoes();
      if (echoes.isNotEmpty && mounted) {
        await showEchoes(context, echoes, Palette(_night));
        await Api.markEchoesSeen();
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  void _tapWishSpot() async {
    final s = _s;
    if (s == null) return;
    if (s.hasWish) {
      await showWishSheet(context, s, night: _night);
      _load();
      return;
    }
    final o = _o;
    if (o != null && o.canPlant) {
      _plant();
    } else {
      final left = (AppConfig.waterBeforePlanting - (o?.strangerWaterings ?? 0)).clamp(1, 99);
      showMessage(context, '这里留给你的愿望。先去别人的花园陪 $left 个陌生人，就可以种下了。');
    }
  }

  Future<void> _plant() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlantScreen()));
    _load();
  }

  Future<void> _visit() async {
    await goThroughClouds(context, const VisitScreen());
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(_night);
    final s = _s;
    final o = _o;
    final hasWish = s?.hasWish == true;

    String headline;
    String sub;
    if (s == null) {
      headline = '';
      sub = '';
    } else if (hasWish) {
      headline = s.visitors24h > 0 ? '今天有 ${s.visitors24h} 位旅人来过你的花园' : '你的愿望在长椅旁慢慢长着';
      final parts = <String>[];
      if (s.countriesToday.isNotEmpty) {
        final names = s.countriesToday.take(3).map(countryLabel).join('、');
        parts.add(s.countriesToday.length > 3 ? '来自$names等 ${s.countriesToday.length} 国' : '来自$names');
      }
      if (s.blessingCountToday > 0) parts.add('收到 ${s.blessingCountToday} 句祝福');
      parts.add('点长椅旁的光看看');
      sub = parts.join(' · ');
    } else {
      headline = '这是你的花园';
      sub = (o?.canPlant ?? false)
          ? '长椅旁的位置留给你的愿望，点它就可以种下。'
          : '长椅旁的位置留给你的愿望。先去别人的花园陪 '
              '${(AppConfig.waterBeforePlanting - (o?.strangerWaterings ?? 0)).clamp(1, 99)} 个陌生人吧。';
    }

    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(children: [
        Positioned.fill(
          child: GardenScene(
            night: _night,
            hasWish: hasWish,
            label: !hasWish
                ? '种下愿望'
                : ((s?.blessingCountToday ?? 0) > 0 ? '我的愿望 · ${s?.blessingCountToday} 句新祝福' : '我的愿望'),
            onTapWish: _tapWishSpot,
            traces: hasWish
                ? GardenTraces(
                    flowers: s!.visitorsTotal,
                    newFrom: _seenBefore,
                    lanterns: s!.blessingItemsRecent,
                    countries: s!.countriesAll,
                  )
                : GardenTraces.none,
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 16, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('愿园', style: serif(26, p.text).copyWith(letterSpacing: 4)),
                const Spacer(),
                IconButton(
                  tooltip: '设置',
                  icon: Icon(Icons.tune, color: p.text),
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ]),
              const SizedBox(height: 6),
              if (_error != null) ...[
                Text(_error!, style: sans(15, p.text)),
                TextButton(onPressed: _load, child: const Text('再试一次')),
              ] else if (s != null) ...[
                Text(headline, style: serif(24, p.text)),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(sub, style: sans(15, p.textSoft)),
                ),
              ],
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(children: [
                  if (!hasWish && (o?.canPlant ?? false)) ...[
                    PrimaryButton('在长椅旁种下我的愿望', onPressed: _plant, p: p),
                    const SizedBox(height: 12),
                    SecondaryButton('穿过云雾，去别人的花园', onPressed: _visit, p: p),
                  ] else
                    PrimaryButton('穿过云雾，去别人的花园', onPressed: _visit, p: p, background: Palette.water),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
