import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/clouds.dart';
import '../widgets/common.dart';

/// 穿过云雾后来到的陌生人花园：看到 TA 的愿望花（看不到写了什么），浇水，再从预设的话里送一句祝福。
class VisitScreen extends StatefulWidget {
  /// 这一趟里已经去过、跳过的愿望，不再分配
  final List<String> visited;
  const VisitScreen({super.key, this.visited = const []});
  @override
  State<VisitScreen> createState() => _VisitScreenState();
}

class _VisitScreenState extends State<VisitScreen> {
  final bool _night = isNightNow();
  StrangerWish? _wish;
  bool _loading = true;
  bool _watered = false;
  bool _busy = false;
  String? _picked; // 浇水前选中的那句（可以不选）
  String? _blessing; // 已经送出的那句
  bool _blessBusy = false;
  int _todayCount = 0;
  OnboardingStatus? _o;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        Api.nextWishToWater(exclude: widget.visited),
        Api.onboardingStatus(),
      ]);
      if (!mounted) return;
      setState(() {
        _wish = results[0] as StrangerWish?;
        _o = results[1] as OnboardingStatus;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showMessage(context, friendlyError(e));
    }
  }

  Future<void> _water() async {
    final w = _wish;
    if (w == null || _watered) return;
    setState(() => _busy = true);
    try {
      final r = await Api.waterWish(w.wishId);
      Sound.sfx('water_other');
      String? sent;
      if (_picked != null) {
        try {
          await Api.blessWish(w.wishId, _picked!);
          sent = _picked;
        } catch (_) {
          // 祝福没送出去也不影响浇水；用户还可以再点一次
        }
      }
      final o = await Api.onboardingStatus();
      if (!mounted) return;
      setState(() {
        _watered = true;
        _blessing = sent;
        _todayCount = r.strangersWateredToday;
        _o = o;
      });
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _bless(String code) async {
    final w = _wish;
    if (w == null || _blessBusy) return;
    setState(() => _blessBusy = true);
    try {
      await Api.blessWish(w.wishId, code);
      Sound.sfx('visit');
      if (mounted) setState(() => _blessing = code);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _blessBusy = false);
    }
  }

  void _next() {
    final visited = [...widget.visited, if (_wish != null) _wish!.wishId];
    goThroughClouds(context, VisitScreen(visited: visited), replace: true);
  }

  void _home() {
    Sound.sfx('cloud');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(_night);
    final w = _wish;
    final o = _o;
    final mustWaterMore = o != null && !o.hasGrowingWish && !o.canPlant;
    final readyToPlant = o != null && !o.hasGrowingWish && o.canPlant && _watered;

    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(children: [
        Positioned.fill(
          child: ColoredBox(
            color: p.bg,
            child: w == null
                ? Image.asset(gardenImage(_night), fit: BoxFit.cover)
                : Image.asset(plotImage(w.stage, _night), fit: BoxFit.cover),
          ),
        ),
        SafeArea(
          // 屏幕矮时可以上下滑动，不会挤出界
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextButton.icon(
                onPressed: _home,
                icon: Icon(Icons.arrow_back, color: p.text, size: 20),
                label: Text('回到我的花园', style: sans(15, p.text, weight: FontWeight.w600)),
              ),
              if (!_loading && w != null)
                _card(p, [
                  Text('${cityLabel(w.city)}的花园', style: serif(24, p.text)),
                  const SizedBox(height: 2),
                  Text(
                    '愿望种下第 ${w.dayNumber} 天 · ${categoryLabel(w.category)} · '
                    '${_watered ? (w.watered24h == 0 ? '你是今天第一个来的人' : '今天你也来过了') : (w.watered24h == 0 ? '今天还没人来过' : '今天已有 ${w.watered24h} 人来过')}',
                    style: sans(14, p.textSoft),
                  ),
                  const SizedBox(height: 6),
                  Text('你看不到 TA 许了什么，TA 也不会知道你是谁。', style: sans(14, p.text)),
                ]),
              const Spacer(),
              if (_loading)
                const SizedBox.shrink()
              else if (w == null)
                _card(p, [
                  Text('每座花园今天都有人陪着了', style: serif(22, p.text)),
                  const SizedBox(height: 4),
                  Text('过一会儿再来看看。', style: sans(15, p.textSoft)),
                ])
              else
                _card(p, [
                  Text(
                    _blessing != null
                        ? '你的祝福已经送到了'
                        : (_watered ? '想送 TA 一句祝福吗？' : '选一句祝福，随水滴一起留下（可以不选）'),
                    style: sans(15, p.text, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in blessingLabels.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: (_blessing ?? _picked) == e.key,
                        onSelected: _blessBusy || _blessing != null
                            ? null
                            : (_) {
                                if (_watered) {
                                  _bless(e.key);
                                } else {
                                  setState(() => _picked = _picked == e.key ? null : e.key);
                                }
                              },
                        labelStyle: sans(13.5, (_blessing ?? _picked) == e.key ? Colors.white : Palette.ink,
                            weight: FontWeight.w500),
                        selectedColor: Palette.navy,
                        disabledColor: Colors.white,
                        backgroundColor: Colors.white,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        shape: const StadiumBorder(),
                      ),
                  ]),
                  if (_blessing != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('TA 会在自己的花园里看到这句话，只知道它来自远方。', style: sans(13, p.textSoft)),
                    ),
                ]),
              const SizedBox(height: 12),
              if (mustWaterMore && !_loading)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, left: 4),
                  child: Text(
                    '再陪 ${(AppConfig.waterBeforePlanting - (o?.strangerWaterings ?? 0)).clamp(1, 99)} 个陌生人，就可以回去种下自己的愿望。',
                    style: sans(14, p.text, weight: FontWeight.w500),
                  ),
                ),
              if (readyToPlant) ...[
                PrimaryButton('回到我的花园，种下愿望', onPressed: _home, p: p),
                const SizedBox(height: 12),
              ],
              if (w != null && !_loading) ...[
                if (!_watered)
                  PrimaryButton(_picked == null ? '只浇水' : '浇水并送出这句祝福',
                      onPressed: _water, background: Palette.water, p: p, busy: _busy)
                else
                  Text(_todayCount > 0 ? '  今天你已经陪了 $_todayCount 个人' : '', style: sans(14, p.textSoft)),
                const SizedBox(height: 12),
                SecondaryButton('穿过云雾，去下一座花园', onPressed: _next, p: p),
              ] else if (!_loading)
                SecondaryButton('回到我的花园', onPressed: _home, p: p),
            ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _card(Palette p, List<Widget> children) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.card.withAlpha(235),
          border: Border.all(color: p.cardBorder, width: 1.5),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}
