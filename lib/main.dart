import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/home.dart';
import 'screens/onboarding.dart';
import 'services/api.dart';
import 'services/local_store.dart';
import 'services/place.dart';
import 'services/sound.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await LocalStore.init();
  if (AppConfig.isConfigured) {
    await Supabase.initialize(url: AppConfig.supabaseUrl, anonKey: AppConfig.supabaseAnonKey);
  }
  runApp(const WishgardenApp());
}

class WishgardenApp extends StatefulWidget {
  const WishgardenApp({super.key});
  @override
  State<WishgardenApp> createState() => _WishgardenAppState();
}

class _WishgardenAppState extends State<WishgardenApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      Sound.pauseAll();
    } else if (state == AppLifecycleState.resumed) {
      Sound.resume(night: isNightNow());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '愿园',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // 网页版：浏览器要求用户先点一下页面才允许出声，所以第一次触摸时再开始放音乐。
      // 在电脑浏览器里打开时，把界面限制在手机宽度并居中。
      builder: (context, child) => Listener(
        onPointerDown: (_) => Sound.userGesture(night: isNightNow()),
        child: ColoredBox(
          color: const Color(0xFF14192A),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: child,
            ),
          ),
        ),
      ),
      home: const Boot(),
    );
  }
}

/// 启动：匿名登录 → 建档 → 决定进入“我的愿望”还是“先为别人浇水”
class Boot extends StatefulWidget {
  const Boot({super.key});
  @override
  State<Boot> createState() => _BootState();
}

class _BootState extends State<Boot> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _error = null);
    if (!AppConfig.isConfigured) {
      setState(() => _error = '还没有配置服务器地址。\n运行时请加上 --dart-define=SUPABASE_URL=… 和 SUPABASE_ANON_KEY=…');
      return;
    }
    try {
      await Api.signInIfNeeded();
      final place = await Place.detect();
      await Api.ensureProfile(place.city, place.country);
      Api.logOpen(); // 不必等待
      final summary = await Api.myWishSummary();
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => summary.hasWish ? const HomeScreen() : const OnboardingScreen(),
      ));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette(isNightNow());
    return Scaffold(
      backgroundColor: p.bg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: _error == null
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('愿园', style: serif(36, p.text).copyWith(letterSpacing: 6)),
                  const SizedBox(height: 24),
                  SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: p.textSoft)),
                ])
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center, style: sans(16, p.text)),
                  const SizedBox(height: 20),
                  if (AppConfig.isConfigured) TextButton(onPressed: _start, child: const Text('再试一次')),
                ]),
        ),
      ),
    );
  }
}
