import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api.dart';
import '../services/local_store.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'onboarding.dart';
import 'resolve.dart';
import 'settings.dart';
import 'water.dart';

/// 我的愿望：地块图随生长阶段和昼夜切换
class HomeScreen extends StatefulWidget {
  final bool justPlanted;
  const HomeScreen({super.key, this.justPlanted = false});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  WishSummary? _s;
  String? _error;
  bool _watering = false;
  bool _night = isNightNow();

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
      if (!mounted) return;
      if (!s.hasWish) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const OnboardingScreen()));
        return;
      }
      final night = isNightNow();
      if (night != _night) Sound.playMusicFor(night: night);
      setState(() {
        _s = s;
        _error = null;
        _night = night;
      });
      // 有新的陌生人来过：远处一声小钟
      final seen = LocalStore.lastSeenVisitors(s.wishId!);
      if (s.visitorsTotal > seen) {
        if (!first || seen > 0 || !widget.justPlanted) Sound.sfx('visit');
        LocalStore.setLastSeenVisitors(s.wishId!, s.visitorsTotal);
      }
      // 回音
      final echoes = await Api.myEchoes();
      if (echoes.isNotEmpty && mounted) {
        await showEchoes(context, echoes, Palette(_night));
        await Api.markEchoesSeen();
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  Future<void> _waterSelf() async {
    final s = _s;
    if (s == null || s.selfWateredToday) return;
    setState(() => _watering = true);
    try {
      await Api.waterWish(s.wishId!);
      Sound.sfx('water_self');
      await _load();
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _watering = false);
    }
  }

  Future<void> _showMyWish() async {
    final s = _s;
    if (s == null) return;
    final text = await LocalStore.readWishText(s.wishId!);
    if (!mounted) return;
    final p = Palette(_night);
    showModalBottomSheet(
      context: context,
      backgroundColor: p.card,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            LockLine(p, text: '只有你看得见'),
            const SizedBox(height: 12),
            Text(text ?? '这台手机上没有保存这个愿望的文字（可能换过手机）。它还在继续生长。',
                style: serif(22, p.text, weight: FontWeight.w600, height: 1.5)),
          ]),
        ),
      ),
    );
  }

  String _headline(WishSummary s) {
    if (s.visitors24h > 0) return '今天有 ${s.visitors24h} 位陌生人来过';
    if (s.visitorsTotal > 0) return '已经有 ${s.visitorsTotal} 位陌生人来过';
    return _night ? '夜里也有人醒着，很快会有人来' : '愿望种下了，第一位陌生人很快会来';
  }

  String _subline(WishSummary s) {
    final parts = <String>[];
    final countries = s.visitors24h > 0 ? s.countries24h : s.countriesTotal;
    if (countries > 0) parts.add('来自 $countries 个国家');
    parts.add('种下第 ${s.dayNumber} 天');
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(_night);
    final s = _s;
    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(children: [
        SceneBackground(plotImage(s?.stage ?? 1, _night), p),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 16, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('愿园', style: serif(26, p.text).copyWith(letterSpacing: 4)),
                const Spacer(),
                IconButton(
                  tooltip: '这个愿望',
                  icon: Icon(Icons.spa_outlined, color: p.text),
                  onPressed: s == null
                      ? null
                      : () async {
                          await Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => ResolveScreen(summary: s)));
                          _load();
                        },
                ),
                IconButton(
                  tooltip: '设置',
                  icon: Icon(Icons.tune, color: p.text),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ]),
              GestureDetector(onTap: _showMyWish, child: LockLine(p, text: '你的愿望只有你看得见 · 点这里看看')),
              const SizedBox(height: 14),
              if (s != null) ...[
                Text(_headline(s), style: serif(26, p.text)),
                const SizedBox(height: 4),
                Text(_subline(s), style: sans(15, p.textSoft)),
                if (s.gardener24h)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('园丁今天也来看过它', style: sans(14, p.textSoft)),
                  ),
              ] else if (_error != null) ...[
                Text(_error!, style: sans(16, p.text)),
                TextButton(onPressed: _load, child: const Text('再试一次')),
              ],
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(children: [
                  PrimaryButton(
                    s?.selfWateredToday == true ? '今天浇过了，明天再来' : '给它浇水',
                    onPressed: s == null || s.selfWateredToday ? null : _waterSelf,
                    background: s?.selfWateredToday == true ? Palette.moss : Palette.water,
                    p: p,
                    busy: _watering,
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton('去为别人浇水', p: p, onPressed: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WaterScreen()));
                    _load();
                  }),
                ]),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
