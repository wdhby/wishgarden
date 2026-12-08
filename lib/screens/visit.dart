import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/clouds.dart';
import '../widgets/common.dart';
import '../widgets/garden_life.dart';
import '../widgets/garden_scene.dart';

/// 穿过云雾后来到的陌生人花园：一座镜像的花园，长椅旁亮着 TA 的愿望光。
/// 点光可以看 TA 的愿望花特写（看不到写了什么）。先选一句祝福（可不选），再浇水。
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
  String? _picked; // 选中的那句（只是选中，不会马上送出）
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
      final results = await Future.wait<Object?>([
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
          // 祝福没送出去不影响浇水；下面会出现“送出这句祝福”可以再试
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

  Future<void> _sendBlessing() async {
    final w = _wish;
    final code = _picked;
    if (w == null || code == null || _blessBusy) return;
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

  void _showFlower() {
    final w = _wish;
    if (w == null) return;
    final p = Palette(_night);
    showModalBottomSheet(
      context: context,
      backgroundColor: p.card,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: SizedBox(
                height: 280,
                width: 280 * 3 / 4,
                child: Image.asset(plotImage(w.stage, _night), fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 14),
            Text('玻璃罐紧闭着。你看不到 TA 许了什么，TA 也不会知道你是谁。',
                textAlign: TextAlign.center, style: sans(15, p.text)),
          ]),
        ),
      ),
    );
  }

  String _title(StrangerWish w) {
    final hasCountry = (w.countryCode ?? '').isNotEmpty;
    final hasCity = (w.city ?? '').trim().isNotEmpty;
    if (hasCountry && hasCity) return '来自${countryLabel(w.countryCode!)} · ${cityLabel(w.city)}的花园';
    if (hasCountry) return '来自${countryLabel(w.countryCode!)}的花园';
    if (hasCity) return '来自${cityLabel(w.city)}的花园';
    return '一座远方的花园';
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
          child: GardenScene(
            night: _night,
            mirrored: true,
            hasWish: w != null,
            label: w == null ? '' : 'TA 的愿望',
            onTapWish: w == null ? null : _showFlower,
            // 别人的花园：按 TA 的愿望长到第几阶段，开出相应多的小花（看不到 TA 收到的祝福）
            traces: GardenTraces(flowers: const [0, 0, 3, 8, 16, 24].elementAt((w?.stage ?? 0).clamp(0, 5))),
          ),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _top(p, w),
                      // 中间留出来，看得到花园里 TA 的愿望光
                      const SizedBox(height: 160),
                      _bottom(p, w, o, mustWaterMore, readyToPlant),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _top(Palette p, StrangerWish? w) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextButton.icon(
        onPressed: _home,
        icon: Icon(Icons.arrow_back, color: p.text, size: 20),
        label: Text('回到我的花园', style: sans(15, p.text, weight: FontWeight.w600)),
      ),
      if (!_loading && w != null)
        _card(p, [
          Text(_title(w), style: serif(21, p.text)),
          const SizedBox(height: 2),
          Text(
            '愿望种下第 ${w.dayNumber} 天 · ${categoryLabel(w.category)} · '
            '${_watered ? (w.watered24h == 0 ? '你是今天第一个来的人' : '今天你也来过了') : (w.watered24h == 0 ? '今天还没人来过' : '今天已有 ${w.watered24h} 人来过')}',
            style: sans(13.5, p.textSoft),
          ),
        ]),
    ]);
  }

  Widget _bottom(Palette p, StrangerWish? w, OnboardingStatus? o, bool mustWaterMore, bool readyToPlant) {
    if (_loading) return const SizedBox.shrink();
    if (w == null) {
      return Column(children: [
        _card(p, [
          Text('每座花园今天都有人陪着了', style: serif(22, p.text)),
          const SizedBox(height: 4),
          Text('过一会儿再来看看。', style: sans(15, p.textSoft)),
        ]),
        const SizedBox(height: 12),
        SecondaryButton('回到我的花园', onPressed: _home, p: p),
      ]);
    }

    final String heading;
    if (_blessing != null) {
      heading = '你的祝福已经送到了';
    } else if (_watered) {
      heading = '想送 TA 一句祝福吗？';
    } else {
      heading = '选一句祝福，随水滴一起留下（可以不选）';
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _card(p, [
        Text(heading, style: sans(15, p.text, weight: FontWeight.w700)),
        const SizedBox(height: 10),
        // 一行横向滑动的祝福卡：点一下只是选中，不会马上送出，避免误触
        SizedBox(
          height: 96,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final e in blessingLabels.entries) _blessingCard(p, e.key, e.value),
            ],
          ),
        ),
        if (_blessing != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('TA 会在自己的花园里看到这句话，只知道它来自远方。', style: sans(13, p.textSoft)),
          ),
      ]),
      const SizedBox(height: 12),
      if (mustWaterMore)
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
      if (!_watered)
        PrimaryButton(_picked == null ? '只浇水' : '浇水并送出这句祝福',
            onPressed: _water, background: Palette.water, p: p, busy: _busy)
      else if (_blessing == null && _picked != null)
        PrimaryButton('送出这句祝福', onPressed: _sendBlessing, p: p, busy: _blessBusy)
      else if (_todayCount > 0)
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text('今天你已经陪了 $_todayCount 个人', style: sans(14, p.text)),
        ),
      const SizedBox(height: 12),
      SecondaryButton('穿过云雾，去下一座花园', onPressed: _next, p: p),
    ]);
  }

  Widget _blessingCard(Palette p, String code, String text) {
    final selected = (_blessing ?? _picked) == code;
    final locked = _blessing != null;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: selected ? Palette.navy : Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: locked ? null : () => setState(() => _picked = _picked == code ? null : code),
          child: Container(
            width: 196,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: selected ? Palette.navy : const Color(0xFFD9CDB6), width: 1.5),
            ),
            child: Text(
              text,
              maxLines: 3,
              style: sans(14, selected ? Colors.white : Palette.ink, weight: FontWeight.w500, height: 1.4),
            ),
          ),
        ),
      ),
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
