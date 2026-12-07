import 'package:flutter/material.dart';

import '../config.dart';
import '../services/api.dart';
import '../services/crisis.dart';
import '../services/local_store.dart';
import '../services/place.dart';
import '../services/sound.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'home.dart';

class PlantScreen extends StatefulWidget {
  const PlantScreen({super.key});
  @override
  State<PlantScreen> createState() => _PlantScreenState();
}

class _PlantScreenState extends State<PlantScreen> {
  final _text = TextEditingController();
  String? _category; // null = 不说
  String _city = '';
  bool _busy = false;
  final bool _night = isNightNow();

  @override
  void initState() {
    super.initState();
    Place.detect().then((pl) {
      if (mounted) setState(() => _city = pl.city);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _plant() async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      showMessage(context, '写下来吧，只写一个字也可以。');
      return;
    }
    final p = Palette(_night);
    if (Crisis.detect(text)) {
      final goOn = await showCrisisSupport(context, p);
      if (!goOn || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final id = await Api.plantWish(_category);
      await LocalStore.saveWishText(id, text); // 只存本机
      Sound.sfx('water_self');
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomeScreen(justPlanted: true)),
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(_night);
    final chips = <MapEntry<String?, String>>[
      ...categoryLabels.entries.map((e) => MapEntry<String?, String>(e.key, e.value)),
      const MapEntry<String?, String>(null, '不说'),
    ];
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        title: Text('种下一个愿望', style: serif(20, p.text)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.card,
                border: Border.all(color: p.cardBorder, width: 1.5),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lock_outline, size: 20, color: p.text),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('只有你看得见，我们也看不到。愿望只保存在你的手机上。',
                      style: sans(15, p.text)),
                ),
              ]),
            ),
            const SizedBox(height: 20),
            Text('你的愿望', style: sans(16, p.text, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: _text,
              maxLines: 4,
              minLines: 3,
              maxLength: 200,
              style: sans(17, Palette.ink),
              decoration: InputDecoration(
                hintText: '写下来。只写一个字也可以。',
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.all(16),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
              ),
            ),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '它和什么有关？', style: sans(16, p.text, weight: FontWeight.w700)),
                TextSpan(text: '（可以不选）', style: sans(16, p.textSoft)),
              ]),
            ),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in chips)
                ChoiceChip(
                  label: Text(c.value),
                  selected: _category == c.key,
                  onSelected: (_) => setState(() => _category = c.key),
                  labelStyle: sans(15, _category == c.key ? Colors.white : Palette.ink, weight: FontWeight.w500),
                  selectedColor: Palette.navy,
                  backgroundColor: Colors.white,
                  showCheckmark: false,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: const StadiumBorder(),
                ),
            ]),
            const SizedBox(height: 10),
            Text(
              '陌生人只会看到你选的这一项，和你所在的城市${_city.isEmpty ? '' : '（${cityLabel(_city)}）'}。',
              style: sans(14, p.textSoft),
            ),
            const SizedBox(height: 28),
            PrimaryButton('种下', onPressed: _plant, p: p, busy: _busy),
          ],
        ),
      ),
    );
  }
}
