import 'package:flutter/material.dart';

import '../config.dart';
import '../screens/resolve.dart';
import '../services/api.dart';
import '../services/local_store.dart';
import '../services/sound.dart';
import '../theme.dart';
import 'common.dart';
import 'flag.dart';

/// 点开长椅旁的愿望：愿望花特写、愿望原话（只有自己看得见）、今天来过几人、来自哪些国家、收到的祝福
Future<void> showWishSheet(BuildContext context, WishSummary summary, {required bool night}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Palette(night).card,
    showDragHandle: true,
    builder: (_) => _WishSheet(initial: summary, night: night),
  );
}

class _WishSheet extends StatefulWidget {
  final WishSummary initial;
  final bool night;
  const _WishSheet({required this.initial, required this.night});
  @override
  State<_WishSheet> createState() => _WishSheetState();
}

class _WishSheetState extends State<_WishSheet> {
  late WishSummary _s = widget.initial;
  String? _text;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    LocalStore.readWishText(_s.wishId!).then((t) {
      if (mounted) setState(() => _text = t);
    });
  }

  Future<void> _water() async {
    setState(() => _busy = true);
    try {
      await Api.waterWish(_s.wishId!);
      Sound.sfx('water_self');
      final s = await Api.myWishSummary();
      if (mounted && s.hasWish) setState(() => _s = s);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(widget.night);
    final s = _s;
    // 今天没有新来访时，显示累计的国家和最近的祝福，卡片不会空着
    final countries = s.countriesToday.isNotEmpty ? s.countriesToday : s.countriesAll;
    final todayBlessings = s.blessingItemsToday.isNotEmpty;
    final blessings = todayBlessings ? s.blessingItemsToday : s.blessingItemsRecent;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          children: [
            // 愿望花特写：地块图的中间部分就是罐子和愿望花
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: SizedBox(
                  height: 260,
                  width: 260 * 3 / 4,
                  child: Image.asset(plotImage(s.stage, widget.night), fit: BoxFit.cover),
                ),
              ),
            ),
            const SizedBox(height: 16),
            LockLine(p, text: '只有你看得见'),
            const SizedBox(height: 8),
            Text(
              _text ?? '这台手机上没有保存这个愿望的原话（可能换过手机）。它还在继续生长。',
              style: serif(22, p.text, weight: FontWeight.w600, height: 1.5),
            ),
            const SizedBox(height: 20),
            Text(
              s.visitors24h > 0
                  ? '今天有 ${s.visitors24h} 位旅人来过'
                  : (s.visitorsTotal > 0 ? '今天还没有人来，之前来过 ${s.visitorsTotal} 位旅人' : '还没有旅人经过这里'),
              style: sans(17, p.text, weight: FontWeight.w700),
            ),
            Text('种下第 ${s.dayNumber} 天', style: sans(14, p.textSoft)),
            if (countries.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in countries) _chip(p, '来自${countryLabel(c)}', flag: c),
              ]),
            ],
            if (s.gardener24h)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('园丁今天也来看过它', style: sans(14, p.textSoft)),
              ),
            const SizedBox(height: 22),
            Text(todayBlessings ? '今天收到的祝福' : '收到的远方祝福', style: sans(17, p.text, weight: FontWeight.w700)),
            const SizedBox(height: 10),
            if (blessings.isEmpty)
              Text('有人穿过云雾来为你浇水时，留下的祝福会出现在这里。', style: sans(14, p.textSoft))
            else
              for (final b in blessings)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: p.bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.cardBorder),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      b.gardener
                          ? '园丁轻声说：'
                          : (b.country == null || b.country!.isEmpty
                              ? '一位远方的旅人轻声说：'
                              : '来自${countryLabel(b.country!)}的旅人轻声说：'),
                      style: sans(13, p.textSoft),
                    ),
                    const SizedBox(height: 4),
                    Text('“${blessingLabels[b.code] ?? ''}”', style: serif(17, p.text, weight: FontWeight.w600, height: 1.45)),
                  ]),
                ),
            const SizedBox(height: 20),
            PrimaryButton(
              s.selfWateredToday ? '今天浇过了，明天再来' : '给它浇水',
              onPressed: s.selfWateredToday ? null : _water,
              background: s.selfWateredToday ? Palette.moss : Palette.water,
              p: p,
              busy: _busy,
            ),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: () {
                  final nav = Navigator.of(context);
                  nav.pop();
                  nav.push(MaterialPageRoute(builder: (_) => ResolveScreen(summary: s)));
                },
                child: Text('这个愿望实现了，或想放下了', style: sans(15, p.textSoft)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(Palette p, String text, {String? flag}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.cardBorder),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (flag != null) ...[FlagImage(flag, width: 20), const SizedBox(width: 6)],
          Text(text, style: sans(14, p.text, height: 1.2)),
        ]),
      );
}
