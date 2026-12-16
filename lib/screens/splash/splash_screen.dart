import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

import '../../services/auth_service.dart';
import '../../utils/app_logger.dart';
import '../../l10n/tr.dart';
import '../../services/app_control.dart';

/// 🌊 شاشەی دەستپێک — ULTRA PRO MAX V2
///
/// Navigation now waits for BOTH:
///   • a minimum display time (so the logo is never a flash), and
///   • the session init (so Main never opens before the user is known).
/// The session init has its own timeout, so a bad network can never trap
/// the user on this screen.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// ژێرنووسی شاشەی سەرەتا: «ئەپی فەرمیی …» تەنها کاتێک ئەپەکە فەرمییە
  static String subtitleFor(AppControlState s) =>
      s.official && s.officialOrg.trim().isNotEmpty
          ? trf('ئەپی فەرمیی {0}', [tr(s.officialOrg)])
          : tr('ڕێبەری شاری کەلار');

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const Duration _minShow = Duration(milliseconds: 2500);
  static const Duration _sessionTimeout = Duration(seconds: 3);
  static const String _logoAsset = 'assets/images/kalar.png';

  /// ⚠️ هەمان قەبارەی لۆگۆی سپلاشی ئەندرۆید (tool/make_native_splash.py):
  /// یەکەم وێنەی Flutter ڕێک لە شوێنی ئەوە دەکەوێت، بۆیە هیچ «باز»ێک نابینرێت.
  static const double logoSize = 132;
  static const double _grow = 1.27; // ← 132 بۆ ~168
  static const double _lift = 56; // لۆگۆ بەرز دەبێتەوە تا جێی ناونیشان بێتەوە

  static const Color navy = Color(0xFF0E1946);
  static const Color navyDeep = Color(0xFF0A0F30);
  static const Color gold = Color(0xFFF2C48C);

  late final AnimationController _controller;
  late final AnimationController _pulse;
  late final Animation<double> _move;
  late final Animation<double> _titleIn;
  late final Animation<double> _subtitleIn;
  late final Animation<double> _barIn;

  bool _navigated = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    // لۆگۆ لە شوێنی سپلاشی ئەندرۆیدەوە بە نەرمی گەورە دەبێت و بەرز دەبێتەوە
    _move = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
    );
    _titleIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 0.75, curve: Curves.easeOutCubic),
    );
    _subtitleIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.5, 0.9, curve: Curves.easeOutCubic),
    );
    _barIn = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.85, 1.0, curve: Curves.easeIn),
    );

    // تەنها کاتێک یەکەم وێنە کێشرا دەست پێدەکات (نەک لە کاتی بارکردن)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.forward().whenComplete(() {
        if (mounted && !MediaQuery.disableAnimationsOf(context)) {
          _pulse.repeat(reverse: true);
        }
      });
    });
    _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // ♿ Respect the system "reduce motion" setting
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    }

    // 🖼 Load the logo before first paint of the image → no pop-in
    if (!_precached) {
      _precached = true;
      precacheImage(const AssetImage(_logoAsset), context).catchError((_) {});
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _pulse.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // 🚀 Startup flow
  // ═══════════════════════════════════════════════════════════
  Future<void> _start() async {
    final minDelay = Future<void>.delayed(_minShow);
    final session = _initSession();

    await Future.wait<void>([minDelay, session]);
    await _navigate();
  }

  Future<void> _initSession() async {
    try {
      AppLogger.i('🔐 Splash: دەستپێکردنی initSession');
      await AuthSessionManager.initSession().timeout(_sessionTimeout);
      AppLogger.i('✅ Splash: initSession تەواو بوو');
    } on TimeoutException {
      AppLogger.w('⚠️ Splash: initSession timeout — بەردەوام دەبین');
    } catch (e) {
      AppLogger.w('⚠️ Splash: initSession هەڵە — $e');
    }
  }

  Future<void> _navigate() async {
    if (!mounted || _navigated) return;
    _navigated = true;

    var seenOnboarding = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      seenOnboarding = prefs.getBool('onboarding_completed') ?? false;
    } catch (e) {
      // If prefs fail, take the user into the app rather than trapping them.
      AppLogger.w('⚠️ Splash: prefs هەڵە — $e');
      seenOnboarding = true;
    }

    if (!mounted) return;

    final route = seenOnboarding ? '/main' : '/onboarding';
    AppLogger.i('🚀 Splash → $route');
    Navigator.of(context).pushReplacementNamed(route);
  }

  // ═══════════════════════════════════════════════════════════
  // 🎨 UI
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return PopScope(
      // The splash must not be dismissible with the back button
      canPop: false,
      child: Scaffold(
        backgroundColor: navy, // هەمان ڕەنگی سپلاشی ئەندرۆید
        body: Semantics(
          label: tr('ڕێبەری کەلار، ئەپ بار دەکرێت'),
          child: AnimatedBuilder(
            animation: Listenable.merge([_controller, _pulse]),
            builder: (context, _) => LayoutBuilder(
              builder: (context, box) => _scene(box.biggest),
            ),
          ),
        ),
      ),
    );
  }

  Widget _scene(Size size) {
    final t = _move.value;
    final scale = 1 + (_grow - 1) * t;
    final cy = size.height / 2 - _lift * t; // ناوەڕاستی لۆگۆ
    final logoBottom = size.height / 2 - _lift + logoSize * _grow / 2;
    final glow = 0.10 + 0.14 * _pulse.value;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Stack(
      children: [
        // 🌌 قووڵایی: خوارەوە کەمێک تۆختر، بە نەرمی دێتە ناو (یەکەم وێنە = ڕەنگی تەخت)
        Positioned.fill(
          child: Opacity(
            opacity: t,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [navy, navyDeep],
                  begin: Alignment(0, -0.2),
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ),
        // ✨ ڕووناکی زێڕینی سووک لە پشت لۆگۆ
        Positioned(
          left: 0,
          right: 0,
          top: cy - 170,
          height: 340,
          child: Opacity(
            opacity: t,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [gold.withValues(alpha: glow * 0.55), gold.withValues(alpha: 0)],
                  radius: 0.5,
                ),
              ),
            ),
          ),
        ),
        // 🏰 لۆگۆ
        Positioned(
          left: 0,
          right: 0,
          top: cy - logoSize / 2,
          height: logoSize,
          child: Center(
            child: Transform.scale(
              scale: scale,
              child: _logo(glow * t),
            ),
          ),
        ),
        // ناونیشان + ژێرنووس
        Positioned(
          left: 24,
          right: 24,
          top: logoBottom + 26,
          child: Column(
            children: [
              _rise(
                _titleIn.value,
                Text(
                  tr('ڕێبەری کەلار'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1,
                    fontFamily: 'Rabar',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              _rise(
                _subtitleIn.value,
                // ⚖️ «ئەپی فەرمیی …» تەنها کاتێک ئەدمین لە ناوەندی کۆنترۆڵ
                //    «ئەپی فەرمییە» چالاک بکات (دوای نووسراوی فەرمی)
                ValueListenableBuilder<AppControlState>(
                  valueListenable: AppControl.state,
                  builder: (_, s, __) => Text(
                    SplashScreen.subtitleFor(s),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: gold,
                      letterSpacing: 0.5,
                      fontFamily: 'Rabar',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        // ⏳ هێڵی بارکردن
        Positioned(
          left: 0,
          right: 0,
          bottom: bottomPad + 44,
          child: Center(
            child: Opacity(
              opacity: _barIn.value,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 120,
                  height: 3,
                  child: LinearProgressIndicator(
                    backgroundColor: Colors.white.withValues(alpha: 0.12),
                    valueColor: const AlwaysStoppedAnimation<Color>(gold),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// دەق بە نەرمی دەردەکەوێت و ١٤px بەرز دەبێتەوە
  Widget _rise(double v, Widget child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: child),
      );

  /// 🖼️ لۆگۆ + چوارچێوەی زێڕینی باریک — هەمان شێوەی وێنەی سپلاشی ئەندرۆید
  Widget _logo(double glow) {
    const frame = 1.5;
    const radius = logoSize * 0.08;
    return Container(
      width: logoSize,
      height: logoSize,
      padding: const EdgeInsets.all(frame),
      decoration: BoxDecoration(
        color: gold,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          if (glow > 0)
            BoxShadow(color: gold.withValues(alpha: glow), blurRadius: 22, spreadRadius: 1),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius - frame),
        child: Image.asset(
          _logoAsset,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) => const ColoredBox(
            color: navy,
            child: Icon(Icons.explore_rounded, size: 64, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
