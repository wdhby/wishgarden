import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'plant.dart';

/// 为陌生人浇水：只看得到城市、种下第几天、大类
class WaterScreen extends StatefulWidget {
  /// 新用户种下愿望前的引导模式：浇满 3 次后出现“去种下我的愿望”
  final bool onboarding;
  const WaterScreen({super.key, this.onboarding = false});
  @override
  State<WaterScreen> createState() => _WaterScreenState();
}

class _WaterScreenState extends State<WaterScreen> {
  final bool _night = isNightNow();
  StrangerWish? _wish;
  bool _loading = true;
  bool _wateredThis = false;
  bool _busy = false;
  int _todayCount = 0;
  int _totalForOnboarding = 0;
  final List<String> _skipped = [];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (widget.onboarding) {
      try {
        _totalForOnboarding = (await Api.onboardingStatus()).strangerWaterings;
      } catch (_) {}
    }
    await _next(skip: false);
  }

  Future<void> _next({required bool skip}) async {
    if (skip && _wish != null && !_wateredThis) _skipped.add(_wish!.wishId);
    setState(() {
      _loading = true;
      _wateredThis = false;
    });
    try {
      final w = await Api.nextWishToWater(exclude: _skipped);
      if (mounted) {
        setState(() {
          _wish = w;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMessage(context, friendlyError(e));
    }
  }

  Future<void> _water() async {
    final w = _wish;
    if (w == null || _wateredThis) return;
    setState(() => _busy = true);
    try {
      final r = await Api.waterWish(w.wishId);
      Sound.sfx('water_other');
      if (!mounted) return;
      setState(() {
        _wateredThis = true;
        _todayCount = r.strangersWateredToday;
        if (r.inserted) _totalForOnboarding += 1;
      });
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(_night);
    final w = _wish;
    final canPlantNow = widget.onboarding && _totalForOnboarding >= AppConfig.waterBeforePlanting;
    final remaining = (AppConfig.waterBeforePlanting - _totalForOnboarding).clamp(0, 99);

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: p.text,
        elevation: 0,
        title: Text('为陌生人浇水', style: serif(20, p.text)),
      ),
      extendBodyBehindAppBar: true,
      body: Stack(children: [
        SceneBackground(gardenImage(_night), p),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, kToolbarHeight + 8, 24, 24), // 透明标题栏压在背景图上
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                widget.onboarding
                    ? (canPlantNow ? '谢谢你。现在可以种下自己的愿望了。' : '再陪 $remaining 个陌生人，就可以种下自己的愿望')
                    : '今天你已经陪了 $_todayCount 个人',
                style: sans(16, p.textSoft),
              ),
              const Spacer(),
              if (_loading)
                Center(child: CircularProgressIndicator(color: p.textSoft))
              else if (w == null)
                _card(p, [
                  Text('现在花园里的愿望都有人陪着了', style: serif(22, p.text)),
                  const SizedBox(height: 6),
                  Text('过一会儿再来看看。', style: sans(15, p.textSoft)),
                ])
              else
                _card(p, [
                  Text('一个来自${cityLabel(w.city)}的愿望', style: serif(24, p.text)),
                  const SizedBox(height: 4),
                  Text(
                    '种下第 ${w.dayNumber} 天 · ${categoryLabel(w.category)} · '
                    '${_wateredThis ? (w.watered24h == 0 ? '你是今天第一个来的人' : '今天你也来过了') : (w.watered24h == 0 ? '今天还没人来过' : '今天已有 ${w.watered24h} 人来过')}',
                    style: sans(15, p.textSoft),
                  ),
                  const SizedBox(height: 10),
                  Text('你看不到 TA 写了什么，TA 也不会知道你是谁。只会知道：今天有人来过。',
                      style: sans(14, p.text)),
                ]),
              const SizedBox(height: 16),
              if (canPlantNow) ...[
                PrimaryButton('去种下我的愿望', p: p, onPressed: () {
                  Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const PlantScreen()));
                }),
                const SizedBox(height: 12),
              ],
              if (w != null && !_loading) ...[
                PrimaryButton(
                  _wateredThis ? '浇好了 · TA 会知道今天有人来过' : '浇水',
                  onPressed: _wateredThis ? null : _water,
                  background: _wateredThis ? Palette.moss : Palette.water,
                  p: p,
                  busy: _busy,
                ),
                const SizedBox(height: 12),
                SecondaryButton('下一位', p: p, onPressed: () => _next(skip: true)),
              ] else if (!_loading)
                SecondaryButton('回去', p: p, onPressed: () => Navigator.of(context).pop()),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _card(Palette p, List<Widget> children) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: p.card.withAlpha(235),
          border: Border.all(color: p.cardBorder, width: 1.5),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}
