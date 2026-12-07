import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'onboarding.dart';

/// 愿望的三种结局：实现了（开花）/ 放下了（化作星星）/ 还在等（什么都不做）
class ResolveScreen extends StatefulWidget {
  final WishSummary summary;
  const ResolveScreen({super.key, required this.summary});
  @override
  State<ResolveScreen> createState() => _ResolveScreenState();
}

class _ResolveScreenState extends State<ResolveScreen> {
  final bool _night = isNightNow();
  String? _kind; // 'fulfilled' / 'released'
  String _thanks = 'thanks';
  bool _busy = false;
  ResolveResult? _result;

  Future<void> _confirm() async {
    if (_kind == null) return;
    setState(() => _busy = true);
    try {
      final r = await Api.resolveWish(_kind!, _thanks);
      if (_kind == 'fulfilled') {
        Sound.playBloomMoment(night: _night);
      } else {
        Sound.sfx('release');
      }
      if (mounted) setState(() => _result = r);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toNewWish() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const OnboardingScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(_night || (_result != null && _kind == 'released'));
    if (_result != null) return _kind == 'fulfilled' ? _bloom(p) : _star(p);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg, foregroundColor: p.text, elevation: 0,
          title: Text('这个愿望', style: serif(20, p.text))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 8, 24, 32), children: [
          Text('已经有 ${widget.summary.visitorsTotal} 位陌生人陪它走了 ${widget.summary.dayNumber} 天。',
              style: sans(16, p.textSoft)),
          const SizedBox(height: 18),
          _option(p, 'fulfilled', '实现了', '它会开成一朵花。每一位浇过水的人都会收到回音。'),
          const SizedBox(height: 12),
          _option(p, 'released', '放下了', '它会化作花园夜空里的一颗星星。放下不是失败。'),
          const SizedBox(height: 12),
          Text('还在等的话，什么都不用做，它会继续长。', style: sans(14, p.textSoft)),
          if (_kind != null) ...[
            const SizedBox(height: 22),
            Text('想对陪过你的人说一句吗？', style: sans(16, p.text, weight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final e in thanksLabels.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: _thanks == e.key,
                  onSelected: (_) => setState(() => _thanks = e.key),
                  labelStyle: sans(15, _thanks == e.key ? Colors.white : Palette.ink, weight: FontWeight.w500),
                  selectedColor: Palette.navy,
                  backgroundColor: Colors.white,
                  showCheckmark: false,
                  shape: const StadiumBorder(),
                ),
            ]),
            const SizedBox(height: 6),
            Text('他们不会知道你许的是什么。', style: sans(13, p.textSoft)),
            const SizedBox(height: 22),
            PrimaryButton(_kind == 'fulfilled' ? '让它开花' : '轻轻放下', onPressed: _confirm, p: p, busy: _busy),
          ],
        ]),
      ),
    );
  }

  Widget _option(Palette p, String kind, String title, String body) {
    final on = _kind == kind;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => setState(() {
        _kind = kind;
        _thanks = kind == 'fulfilled' ? 'thanks' : 'wish_you_well';
      }),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? p.outline : p.cardBorder, width: on ? 2.5 : 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: serif(22, p.text)),
          const SizedBox(height: 4),
          Text(body, style: sans(15, p.textSoft)),
        ]),
      ),
    );
  }

  Widget _bloom(Palette p) {
    final r = _result!;
    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(children: [
        SceneBackground(plotImage(5, _night), p),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('你的愿望开花了', style: serif(30, p.text)),
              const SizedBox(height: 6),
              Text(
                '${r.visitorsTotal} 位陌生人陪你走过 ${r.days} 天'
                '${r.countriesTotal > 0 ? '，来自 ${r.countriesTotal} 个国家' : ''}。',
                style: sans(16, p.textSoft),
              ),
              if (r.echoesSent > 0)
                Text('“${thanksLabels[_thanks]}”已经送到他们那里。', style: sans(15, p.textSoft)),
              const Spacer(),
              PrimaryButton('种下新的愿望', onPressed: _toNewWish, p: p),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _star(Palette p) {
    final r = _result!;
    return Scaffold(
      backgroundColor: Palette.nightBg,
      body: Stack(children: [
        const Positioned.fill(child: CustomPaint(painter: _StarsPainter())),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('它化作了一颗星星', style: serif(30, Palette.paper)),
              const SizedBox(height: 6),
              Text('${r.visitorsTotal} 位陌生人曾经陪着它。放下不是失败。', style: sans(16, Palette.paperSoft)),
              const Spacer(),
              PrimaryButton('种下新的愿望', onPressed: _toNewWish, p: const Palette(true)),
              const SizedBox(height: 12),
              SecondaryButton('先休息一下', onPressed: _toNewWish, p: const Palette(true)),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// 放下的愿望：夜空里一颗亮一点的星，周围是安静的小星星（固定种子，每次画得一样）
class _StarsPainter extends CustomPainter {
  const _StarsPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(7);
    final dot = Paint()..color = Palette.paper.withAlpha(170);
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(
          Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.75), rnd.nextDouble() * 1.4 + 0.4, dot);
    }
    final c = Offset(size.width * 0.62, size.height * 0.36);
    canvas.drawCircle(c, 46, Paint()..color = Palette.gold.withAlpha(40));
    canvas.drawCircle(c, 18, Paint()..color = Palette.gold.withAlpha(110));
    canvas.drawCircle(c, 6, Paint()..color = const Color(0xFFFFF4D6));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
