import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../main.dart';
import '../services/api.dart';
import '../services/crisis.dart';
import '../services/local_store.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final bool _night = isNightNow();

  Future<void> _deleteAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除我的全部数据？'),
        content: const Text('你的愿望、浇水记录和回音都会从服务器上删除，这台手机上的愿望文字也会清除。删除后无法恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('删除')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await Api.deleteMyData();
      await LocalStore.deleteEverything();
      await LocalStore.init();
      await Sound.pauseAll();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Boot()), (_) => false);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(_night);
    final lines = Crisis.helplines();
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(backgroundColor: p.bg, foregroundColor: p.text, elevation: 0,
          title: Text('设置', style: serif(20, p.text))),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
        SwitchListTile(
          title: Text('背景音乐', style: sans(17, p.text)),
          value: LocalStore.musicOn,
          onChanged: (v) {
            setState(() => LocalStore.musicOn = v);
            Sound.applySettings(night: _night);
          },
        ),
        SwitchListTile(
          title: Text('音效', style: sans(17, p.text)),
          subtitle: Text('浇水、有人来过、开花时的声音', style: sans(14, p.textSoft)),
          value: LocalStore.sfxOn,
          onChanged: (v) => setState(() => LocalStore.sfxOn = v),
        ),
        const Divider(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text('如果你正在经历很难熬的时刻', style: sans(16, p.text, weight: FontWeight.w700)),
        ),
        for (final h in lines)
          ListTile(
            leading: Icon(Icons.call_outlined, color: p.text),
            title: Text(h.name, style: sans(16, p.text)),
            subtitle: Text(h.display, style: sans(15, p.textSoft)),
            onTap: () => launchUrl(Uri(scheme: 'tel', path: h.dial)),
          ),
        const Divider(height: 32),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            '你的愿望文字只保存在这台手机上。服务器只知道“有一个愿望”、你选的大类和你所在的城市。'
            '浇水的人不知道你是谁，你也不知道他们是谁。',
            style: sans(14, p.textSoft),
          ),
        ),
        const SizedBox(height: 16),
        ListTile(
          leading: Icon(Icons.delete_outline, color: p.text),
          title: Text('删除我的全部数据', style: sans(16, p.text)),
          onTap: _deleteAll,
        ),
        const SizedBox(height: 24),
        Center(child: Text('版本 ${AppConfig.buildVersion.length > 7 ? AppConfig.buildVersion.substring(0, 7) : AppConfig.buildVersion}', style: sans(12, p.textSoft))),
      ]),
    );
  }
}
