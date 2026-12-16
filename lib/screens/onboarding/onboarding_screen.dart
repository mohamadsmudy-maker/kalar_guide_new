// lib/screens/onboarding/onboarding_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../config/app_colors.dart';
import '../../config/settings_provider.dart';
import '../../l10n/tr.dart';
import 'language_picker_step.dart';

/// 🎉 شاشەی ئۆن بۆردینگ — ULTRA PRO MAX V2
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onComplete;

  const OnboardingScreen({super.key, required this.onComplete});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;
  bool _isCompleting = false;

  /// null = هێشتا نازانین؛ true = یەکەم جارە و زمان هەڵنەبژێردراوە
  bool? _askLanguage;
  String _lang = AppLang.code;

  @override
  void initState() {
    super.initState();
    _checkLanguage();
  }

  Future<void> _checkLanguage() async {
    var ask = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      ask = !prefs.containsKey('language_id');
    } catch (_) {}
    if (mounted) setState(() => _askLanguage = ask);
  }

  void _selectLanguage(String id) {
    setState(() => _lang = id);
    try {
      context.read<SettingsProvider>().setLanguage(id);
    } catch (_) {
      AppLang.setCode(id); // بێ Provider (تاقیکردنەوە)
    }
  }

  Future<void> _confirmLanguage() async {
    HapticFeedback.mediumImpact();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('language_id', _lang);
    } catch (_) {}
    if (mounted) setState(() => _askLanguage = false);
  }

  // getter: هەر جار بە زمانی ئێستا دروست دەبێت
  List<_OnboardingData> get _pages => [
        _OnboardingData(
          icon: Icons.explore_rounded,
          logo: true,
          title: tr('بەخێربێیت بۆ ڕێبەری کەلار'),
          description: tr(
              'هەموو ئەو شتانەی ڕۆژانە پێویستتن لە شاری کەلار، لە یەک ئەپدا.'),
          color: AppColors.primary,
          badges: const [
            Icons.newspaper_rounded,
            Icons.mosque_rounded,
            Icons.currency_exchange_rounded
          ],
          chips: [
            (Icons.newspaper_rounded, tr('هەواڵ')),
            (Icons.place_rounded, tr('شوێن')),
            (Icons.campaign_rounded, tr('سکاڵا')),
          ],
        ),
        _OnboardingData(
          icon: Icons.location_city_rounded,
          title: tr('هەموو گەڕەکەکانی کەلار'),
          description: tr(
              'هەموو گەڕەکان بە ناو و سنوور و زانیاری تەواو. لەسەر نەخشە بیانبینە و بیانناسە.'),
          color: AppColors.green,
          badges: const [
            Icons.map_rounded,
            Icons.notifications_active_rounded,
            Icons.local_shipping_rounded
          ],
          chips: [
            (Icons.map_rounded, tr('نەخشە')),
            (Icons.notifications_active_rounded, tr('ئاگاداریی گەڕەک')),
            (Icons.local_shipping_rounded, tr('کاتی ماشێنی خۆڵ')),
          ],
        ),
        _OnboardingData(
          icon: Icons.storefront_rounded,
          title: tr('زۆرترین شوێن لە شارەکەدا'),
          description: tr(
              'نەخۆشخانە، قوتابخانە، بەنزینخانە، بانک، مۆڵ، و هەموو شوێنەکانی تر بە دووری و شوێن.'),
          color: AppColors.orange,
          badges: const [
            Icons.local_hospital_rounded,
            Icons.local_gas_station_rounded,
            Icons.school_rounded
          ],
          chips: [
            (Icons.near_me_rounded, tr('نزیکترین')),
            (Icons.call_rounded, tr('پەیوەندی')),
            (Icons.schedule_rounded, tr('کاتی کارکردن')),
          ],
        ),
        _OnboardingData(
          icon: Icons.campaign_rounded,
          title: tr('سکاڵا و خزمەتگوزاری'),
          description: tr(
              'سکاڵاکانت بنێرە، نرخی دراو و بەنزین ببینە، کاتەکانی نوێژ و قیبلە بدۆزەرەوە.'),
          color: AppColors.pink,
          badges: const [
            Icons.photo_camera_rounded,
            Icons.local_gas_station_rounded,
            Icons.explore_rounded
          ],
          chips: [
            (Icons.photo_camera_rounded, tr('وێنە و دەنگ')),
            (Icons.price_change_rounded, tr('نرخەکان')),
            (Icons.mosque_rounded, tr('نوێژ')),
          ],
        ),
      ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ═══════════════════════════════════════════════════════════
  // ✅ تەواوکردن
  // ═══════════════════════════════════════════════════════════
  Future<void> _complete() async {
    if (_isCompleting) return;

    setState(() => _isCompleting = true);
    HapticFeedback.mediumImpact();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboarding_completed', true);

      if (!mounted) return;
      widget.onComplete();
    } catch (e) {
      debugPrint('❌ Onboarding complete error: $e');
      if (!mounted) return;

      setState(() => _isCompleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('هەڵە لە پاشەکەوتکردن، تکایە دووبارە هەوڵبدەرەوە'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          backgroundColor: AppColors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  void _next() {
    HapticFeedback.selectionClick();

    if (_currentPage < _pages.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    } else {
      _complete();
    }
  }

  // ═══════════════════════════════════════════════════════════
  // 🏗️ Build
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : AppColors.surface;

    if (_askLanguage != false) {
      return Directionality(
        textDirection: AppLang.direction,
        child: Scaffold(
          backgroundColor: bgColor,
          body: SafeArea(
            child: _askLanguage == null
                ? const SizedBox.shrink()
                : LanguagePickerStep(
                    selected: _lang,
                    onSelect: _selectLanguage,
                    onContinue: _confirmLanguage,
                  ),
          ),
        ),
      );
    }

    final pages = _pages;
    final last = _currentPage == pages.length - 1;
    final accent = pages[_currentPage].color;
    final text = isDark ? Colors.white : AppColors.textPrimary;
    final sub = isDark ? Colors.white70 : AppColors.textSecondary;

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor: bgColor,
        body: Stack(
          children: [
            // 🎨 سەرپەڕەی شینی تاریک (هەمان ڕەنگی ئایکۆن و شاشەی سەرەتا) بە لێواری چەماوە
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: _headerHeight(context),
              child: ClipPath(
                clipper: _CurveClipper(),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [_navyTop, _navyBottom],
                    ),
                  ),
                  child: CustomPaint(painter: _DotsPainter()),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  // ⏭️ پەڕاندن
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                      child: last
                          ? const SizedBox(height: 48)
                          : TextButton(
                              key: const ValueKey('onboarding-skip'),
                              onPressed: _isCompleting ? null : _complete,
                              style: TextButton.styleFrom(
                                  foregroundColor: Colors.white),
                              child: Text(tr('پەڕاندن'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                            ),
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _controller,
                      onPageChanged: (i) {
                        HapticFeedback.selectionClick();
                        setState(() => _currentPage = i);
                      },
                      itemCount: pages.length,
                      itemBuilder: (context, index) =>
                          _buildPage(pages[index], isDark, text, sub),
                    ),
                  ),
                  SmoothPageIndicator(
                    controller: _controller,
                    count: pages.length,
                    textDirection: AppLang.direction,
                    effect: ExpandingDotsEffect(
                      activeDotColor: isDark ? _gold : _navyBottom,
                      dotColor:
                          (isDark ? _gold : _navyBottom).withValues(alpha: 0.2),
                      dotHeight: 8,
                      dotWidth: 8,
                      expansionFactor: 4,
                      spacing: 6,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                    child: Row(
                      children: [
                        AnimatedSize(
                          duration: const Duration(milliseconds: 250),
                          child: _currentPage == 0
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(end: 10),
                                  child: SizedBox(
                                    height: 56,
                                    width: 56,
                                    child: OutlinedButton(
                                      key: const ValueKey('onboarding-back'),
                                      onPressed: () => _controller.previousPage(
                                        duration:
                                            const Duration(milliseconds: 400),
                                        curve: Curves.easeOut,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        side: BorderSide(
                                            color:
                                                (isDark ? _gold : _navyBottom)
                                                    .withValues(alpha: 0.35)),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(16)),
                                      ),
                                      child: Icon(
                                        AppLang.isRtl
                                            ? Icons.arrow_forward_rounded
                                            : Icons.arrow_back_rounded,
                                        color: isDark ? _gold : _navyBottom,
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                        Expanded(
                          child: SizedBox(
                            height: 56,
                            child: FilledButton(
                              key: const ValueKey('onboarding-next'),
                              onPressed: _isCompleting ? null : _next,
                              style: FilledButton.styleFrom(
                                backgroundColor: _navyBottom,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16)),
                              ),
                              child: _isCompleting
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Colors.white),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          tr(last ? 'دەستپێبکە' : 'داهاتوو'),
                                          style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900),
                                        ),
                                        const SizedBox(width: 8),
                                        Icon(
                                          last
                                              ? Icons.check_rounded
                                              : (AppLang.isRtl
                                                  ? Icons.arrow_back_rounded
                                                  : Icons
                                                      .arrow_forward_rounded),
                                          size: 20,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // ڕەنگی پەڕەکە بە هێڵێکی تەنک لە خوارەوە (هەستی جیاوازیی پەڕەکان)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  height: 3,
                  color: accent),
            ),
          ],
        ),
      ),
    );
  }

  /// بەرزیی سەرپەڕە بە پێی وێنەکەی پەڕە (هەمان ژمێرکاریی _buildPage)، تاکو
  /// ناونیشان هەمیشە لە ژێر چەمانەوەکە بێت، لە هەموو قەبارەیەکی شاشەدا.
  double _headerHeight(BuildContext context) {
    final mq = MediaQuery.of(context);
    // پەڕاندن (48) + خاڵەکان (8) + دوگمەکان (96) + سەلامەتی سەرەوە/خوارەوە
    final page =
        mq.size.height - mq.padding.top - mq.padding.bottom - 48 - 8 - 96;
    final art = (page * 0.48).clamp(170.0, 260.0);
    final top = (page * 0.03).clamp(4.0, 24.0);
    final gap = (page * 0.07).clamp(16.0, 48.0);
    // ناوەڕاستی چەمانەوە 24px لە خوار بەرزییەکەوەیە؛ 6px بۆشایی لە سەر ناونیشان
    return mq.padding.top + 48 + top + art + gap - 24 - 6;
  }

  // ═══════════════════════════════════════════════════════════
  // 🎴 Page
  // ═══════════════════════════════════════════════════════════
  Widget _buildPage(_OnboardingData data, bool isDark, Color text, Color sub) {
    final card = isDark ? AppColors.darkSurface : Colors.white;
    return LayoutBuilder(builder: (context, box) {
      final art = (box.maxHeight * 0.48).clamp(170.0, 260.0);
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          children: [
            SizedBox(height: (box.maxHeight * 0.03).clamp(4.0, 24.0)),
            // 🖼️ وێنەی پێکهاتوو: کارتی سەرەکی + نیشانە بچووکەکان
            SizedBox(
              width: art,
              height: art,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: art * 0.92,
                    height: art * 0.92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  Container(
                    width: art * 0.62,
                    height: art * 0.62,
                    decoration: BoxDecoration(
                      color: data.logo ? _navyTop : card,
                      borderRadius: BorderRadius.circular(
                          art * (data.logo ? 0.08 : 0.18)),
                      border: data.logo
                          ? Border.all(
                              color: _gold.withValues(alpha: 0.55), width: 1.5)
                          : null,
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 24,
                            offset: const Offset(0, 12)),
                      ],
                    ),
                    child: data.logo
                        ? ClipRRect(
                            borderRadius:
                                BorderRadius.circular(art * 0.08 - 1.5),
                            child: Image.asset('assets/images/kalar.png',
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Icon(data.icon,
                                    size: art * 0.3, color: data.color)),
                          )
                        : Icon(data.icon, size: art * 0.3, color: data.color),
                  ),
                  for (final (i, b) in data.badges.indexed)
                    Align(
                      alignment: const [
                        Alignment(-0.95, -0.55),
                        Alignment(0.95, -0.2),
                        Alignment(-0.55, 0.95)
                      ][i % 3],
                      child: Container(
                        width: art * 0.22,
                        height: art * 0.22,
                        decoration: BoxDecoration(
                          color: card,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 12,
                                offset: const Offset(0, 6)),
                          ],
                        ),
                        child: Icon(b, size: art * 0.11, color: data.color),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(height: (box.maxHeight * 0.07).clamp(16.0, 48.0)),
            Text(
              data.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: text,
                  height: 1.3),
            ),
            const SizedBox(height: 10),
            Text(
              data.description,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, height: 1.7, color: sub),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (icon, label) in data.chips)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: data.color.withValues(alpha: isDark ? 0.2 : 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(icon, size: 16, color: data.color),
                      const SizedBox(width: 6),
                      Text(label,
                          style: TextStyle(
                              color: data.color,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5)),
                    ]),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      );
    });
  }
}

// 🎨 هەمان ڕەنگەکانی ئایکۆن و شاشەی سەرەتا
const _navyTop = Color(0xFF0E1B45);
const _navyBottom = Color(0xFF1B2D6B);
const _gold = Color(0xFFF2C48C);

/// لێواری چەماوەی خوارەوەی سەرپەڕە
class _CurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => Path()
    ..lineTo(0, size.height - 48)
    ..quadraticBezierTo(
        size.width / 2, size.height + 24, size.width, size.height - 48)
    ..lineTo(size.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// خاڵی کاڵ لە پاشبنەمای سەرپەڕە
class _DotsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withValues(alpha: 0.07);
    for (double y = 18; y < size.height; y += 28) {
      for (double x = 18; x < size.width; x += 28) {
        canvas.drawCircle(Offset(x, y), 1.6, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ═══════════════════════════════════════════════════════════
// 🧱 Data Model
// ═══════════════════════════════════════════════════════════
class _OnboardingData {
  final IconData icon;
  final String title;
  final String description;
  final Color color;

  /// لۆگۆی ئەپ لە جیاتی ئایکۆن (پەڕەی یەکەم)
  final bool logo;

  /// سێ نیشانەی بچووک لە دەوری وێنەکە
  final List<IconData> badges;

  /// تایبەتمەندییە سەرەکییەکان لە ژێر دەقەکە
  final List<(IconData, String)> chips;

  const _OnboardingData({
    required this.icon,
    required this.title,
    required this.description,
    required this.color,
    this.logo = false,
    this.badges = const [],
    this.chips = const [],
  });
}
