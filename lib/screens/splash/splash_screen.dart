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
    with SingleTickerProviderStateMixin {
  static const Duration _minShow = Duration(milliseconds: 2500);
  static const Duration _sessionTimeout = Duration(seconds: 3);
  static const String _logoAsset = 'assets/images/kalar.png';
  static const double _logoSize = 200;

  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _textFade;

  bool _navigated = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.7, curve: Curves.easeIn),
    );

    // Texts fade in slightly after the logo
    _textFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.4, 1.0, curve: Curves.easeIn),
    );

    _controller.forward();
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
    // 🎨 شینی تاریکی ئایکۆنەکە: ئایکۆن و شاشەی سەرەتا یەک دەبن
    const top = Color(0xFF0E1946);
    const bottom = Color(0xFF0A0F30);
    const gold = Color(0xFFF2C48C);

    return PopScope(
      // The splash must not be dismissible with the back button
      canPop: false,
      child: Scaffold(
        backgroundColor: top,
        body: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [top, bottom],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Semantics(
              label: tr('ڕێبەری کەلار، ئەپ بار دەکرێت'),
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      // 🖼️ چوارچێوەی زێڕینی باریک (هەمان ڕەنگی ژێرنووس و هێڵی پینەکە)
                      child: Container(
                        width: _logoSize,
                        height: _logoSize,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: gold,
                          borderRadius:
                              BorderRadius.circular(_logoSize * 0.06 + 2),
                          boxShadow: [
                            BoxShadow(
                              color: gold.withValues(alpha: 0.18),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(_logoSize * 0.06),
                          child: Image.asset(
                            _logoAsset,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return const Icon(
                                Icons.explore_rounded,
                                size: 80,
                                color: Colors.white,
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  FadeTransition(
                    opacity: _textFade,
                    child: Text(
                      tr('ڕێبەری کەلار'),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 1,
                        fontFamily: 'Rabar',
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FadeTransition(
                    opacity: _textFade,
                    // ⚖️ «ئەپی فەرمیی …» تەنها کاتێک ئەدمین لە ناوەندی کۆنترۆڵ
                    //    «ئەپی فەرمییە» چالاک بکات (دوای نووسراوی فەرمی)
                    child: ValueListenableBuilder<AppControlState>(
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
                  const Spacer(flex: 3),
                  FadeTransition(
                    opacity: _textFade,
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
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
