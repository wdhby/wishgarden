import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api.dart';
import '../services/crisis.dart';
import '../theme.dart';

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Palette p;
  final Color? background;
  final bool busy;
  const PrimaryButton(this.label,
      {super.key, required this.onPressed, required this.p, this.background, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final bg = background ?? p.primaryBg;
    final fg = background != null ? Colors.white : p.primaryFg;
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: bg.withAlpha(150),
          disabledForegroundColor: fg.withAlpha(220),
          shape: const StadiumBorder(),
        ),
        child: busy
            ? SizedBox(
                width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: fg))
            : Text(label, style: sans(18, fg, weight: FontWeight.w700, height: 1.2)),
      ),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Palette p;
  const SecondaryButton(this.label, {super.key, required this.onPressed, required this.p});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: p.outline,
          side: BorderSide(color: p.outline, width: 1.5),
          shape: const StadiumBorder(),
        ),
        child: Text(label, style: sans(17, p.outline, weight: FontWeight.w700, height: 1.2)),
      ),
    );
  }
}

class LockLine extends StatelessWidget {
  final Palette p;
  final String text;
  const LockLine(this.p, {super.key, this.text = '你的愿望只有你看得见'});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.lock_outline, size: 15, color: p.textSoft),
      const SizedBox(width: 6),
      Flexible(child: Text(text, style: sans(14, p.textSoft))),
    ]);
  }
}

/// 全屏背景图。图片底色和页面底色一致，加载前也不会闪。
class SceneBackground extends StatelessWidget {
  final String asset;
  final Palette p;
  const SceneBackground(this.asset, this.p, {super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: p.bg,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 600),
          child: Image.asset(asset, key: ValueKey(asset), fit: BoxFit.cover, gaplessPlayback: true),
        ),
      ),
    );
  }
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}

/// 回音：你浇过的愿望实现了 / 被放下了
Future<void> showEchoes(BuildContext context, List<Echo> echoes, Palette p) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: p.card,
    showDragHandle: true,
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('来自花园的回音', style: serif(24, p.text)),
          const SizedBox(height: 16),
          for (final e in echoes.take(5)) ...[
            Text(
              e.kind == 'fulfilled' ? '你浇过的一个愿望，实现了。' : '你浇过的一个愿望，被轻轻放下了。',
              style: sans(17, p.text, weight: FontWeight.w500),
            ),
            if (e.thanksCode != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('TA 想对你说：${thanksLabels[e.thanksCode] ?? ''}', style: sans(15, p.textSoft)),
              ),
            const SizedBox(height: 14),
          ],
          if (echoes.length > 5) Text('还有 ${echoes.length - 5} 条回音', style: sans(14, p.textSoft)),
          const SizedBox(height: 8),
          PrimaryButton('收下', onPressed: () => Navigator.of(context).pop(), p: p),
        ]),
      ),
    ),
  );
}

/// 本机识别到危机内容时：只给本人看，内容不上传。返回 true = 用户仍想继续种下。
Future<bool> showCrisisSupport(BuildContext context, Palette p) async {
  final lines = Crisis.helplines();
  final r = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: p.card,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('你现在还好吗？', style: serif(24, p.text)),
          const SizedBox(height: 10),
          Text('你写下的话只在你的手机上，我们看不到。如果你正在经历很难熬的时刻，现在就可以和真人聊一聊：',
              style: sans(16, p.text)),
          const SizedBox(height: 14),
          for (final h in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.tonal(
                  onPressed: () => launchUrl(Uri(scheme: 'tel', path: h.dial)),
                  style: FilledButton.styleFrom(shape: const StadiumBorder()),
                  child: Text('${h.name}  ${h.display}', style: sans(16, Palette.ink, weight: FontWeight.w700)),
                ),
              ),
            ),
          const SizedBox(height: 8),
          SecondaryButton('我还是想种下这个愿望', onPressed: () => Navigator.of(ctx).pop(true), p: p),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('先不种了', style: sans(16, p.textSoft)),
            ),
          ),
        ]),
      ),
    ),
  );
  return r ?? false;
}
