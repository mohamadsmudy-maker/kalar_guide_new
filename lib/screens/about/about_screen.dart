import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_colors.dart';
import '../../config/app_links.dart';
import '../../l10n/tr.dart';
import '../../widgets/official_status_note.dart';
import '../../widgets/feedback/app_snack_bar.dart';

/// 👨‍💻 دەربارە — دروستکەری ئەپ، پەیوەندی، هاوبەشکردن
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  static const String _developerName = 'محمد احمد محمد';
  static const String _photo = 'assets/images/developer.jpg';
  static const String _phone = '07701574997';
  static const String _whatsapp = '9647701574997';

  int? _neighborhoods;
  int? _places;
  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadVersion();
    _loadStats();
  }

  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = 'v${info.version} (${info.buildNumber})');
    } catch (_) {}
  }

  Future<int?> _count(String table) async {
    try {
      return (await Supabase.instance.client.from(table).select('id').count()).count;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadStats() async {
    final r = await Future.wait([_count('neighborhoods'), _count('dukan')]);
    if (!mounted) return;
    setState(() {
      _neighborhoods = r[0];
      _places = r[1];
    });
  }

  /// ژمارەی ڕاستەقینە؛ گەورەکان بە «+» (٢٩٠+)
  String _statText(int? n) {
    if (n == null || n <= 0) return '—';
    final v = n >= 100 ? (n ~/ 10) * 10 : n;
    return trf(n >= 100 ? '{0}+' : '{0}', [v]);
  }

  // ═══════════════════════════════════════════════════════════
  // 🛠️ Actions
  // ═══════════════════════════════════════════════════════════
  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(AppSnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: error ? AppColors.red : AppColors.green,
        duration: const Duration(seconds: 1),
      ));
  }

  Future<void> _call() async {
    HapticFeedback.lightImpact();
    final ok = await launchUrl(Uri(scheme: 'tel', path: _phone)).catchError((_) => false);
    if (!ok) _snack(tr('⚠️ نەتوانرا پەیوەندی بکرێت'), error: true);
  }

  Future<void> _openWhatsApp({String? text}) async {
    HapticFeedback.lightImpact();
    final msg = Uri.encodeComponent(text ?? tr('سڵاو! دەربارەی ئەپی ڕێبەری کەلار قسەم پێوە بکە'));
    final uri = Uri.parse('https://wa.me/$_whatsapp?text=$msg');
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalNonBrowserApplication);
    } catch (_) {}
    if (!ok) ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok) _snack(tr('⚠️ واتسئاپ دەستنەکەوێت'), error: true);
  }

  Future<void> _share() async {
    HapticFeedback.lightImpact();
    try {
      await Share.share(
        trf('🏙️ ئەپی ڕێبەری کەلار — هەموو شتێکی شاری کەلار لە یەک ئەپدا\n\nداگرتن: {0}', [AppLinks.downloadUrl]),
        subject: tr('ڕێبەری کەلار — ئەپی شاری کەلار'),
      );
    } catch (_) {
      _snack(tr('⚠️ نەتوانرا هاوبەش بکرێت'), error: true);
    }
  }

  void _copyLink() {
    Clipboard.setData(ClipboardData(text: AppLinks.downloadUrl));
    HapticFeedback.selectionClick();
    _snack(tr('کۆپی کرا'));
  }

  Future<void> _rate() async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse('market://details?id=com.muhammad.kalar.kalar_guide'),
          mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) {
      ok = await launchUrl(Uri.parse(AppLinks.playStoreUrl), mode: LaunchMode.externalApplication)
          .catchError((_) => false);
    }
    if (!ok) _snack(tr('⚠️ نەتوانرا Play Store بکرێتەوە'), error: true);
  }

  // ═══════════════════════════════════════════════════════════
  // 🎨 Build
  // ═══════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : const Color(0xFFF4F6FA);
    final card = isDark ? AppColors.darkSurface : Colors.white;
    final text = isDark ? Colors.white : AppColors.textPrimary;
    final sub = isDark ? Colors.white70 : AppColors.textSecondary;

    return Directionality(
      textDirection: AppLang.direction,
      child: Scaffold(
        backgroundColor: bg,
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            _header(),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
              sliver: SliverList.list(children: [
                _storyCard(card, text, sub, isDark),
                const SizedBox(height: 14),
                _contactCard(card, text, sub),
                const SizedBox(height: 14),
                _shareCard(card, text, sub, isDark),
                const SizedBox(height: 14),
                _linksCard(card, text, sub),
                const SizedBox(height: 18),
                const OfficialStatusNote(),
                const SizedBox(height: 14),
                Text(
                  tr('هەندێک داتای شوێنەکان: © OpenStreetMap contributors'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: sub.withValues(alpha: 0.8)),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  // 🎨 سەرپەڕە: وێنەی دروستکەر + ناو + پیشە
  Widget _header() {
    return SliverAppBar(
      pinned: true,
      expandedHeight: 330,
      backgroundColor: AppColors.heroDark,
      foregroundColor: Colors.white,
      elevation: 0,
      title: Text(tr('دەربارە'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      centerTitle: true,
      flexibleSpace: FlexibleSpaceBar(
        collapseMode: CollapseMode.parallax,
        background: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.heroGradient),
          child: Stack(children: [
            Positioned(
              top: -70,
              left: -50,
              child: _blob(220, 0.07),
            ),
            Positioned(
              bottom: -50,
              right: -40,
              child: _blob(170, 0.06),
            ),
            Positioned.fill(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 24, offset: const Offset(0, 10)),
                          ],
                        ),
                        child: const CircleAvatar(
                          radius: 62,
                          backgroundColor: Color(0xFFE2E8F0),
                          backgroundImage: AssetImage(_photo),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        _developerName,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                        ),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.engineering_rounded, color: Colors.white, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            tr('ئەندازیاری شارستانی'),
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800),
                          ),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _blob(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
      );

  BoxDecoration _box(Color card) => BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 16, offset: const Offset(0, 6))],
      );

  Widget _label(String t, Color sub) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 4, bottom: 10),
        child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: sub)),
      );

  // 💬 چیرۆکی ئەپ
  Widget _storyCard(Color card, Color text, Color sub, bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
      decoration: _box(card),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.format_quote_rounded, color: AppColors.primary, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(tr('ڕێبەری کەلار'),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: text)),
          ),
        ]),
        const SizedBox(height: 14),
        Text(
          tr('ئەم ئەپە لە لایەن ئەندازیاری شارستانی (محمد احمد محمد) دروستکراوە بۆ خزمەتکردنی دانیشتوانی شاری کەلار.'),
          style: TextStyle(fontSize: 15, height: 1.8, color: text, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Text(
          tr('ئامانجی ئەوەیە هەموو زانیاری و خزمەتگوزارییەکانی شار — هەواڵ، شوێن، نرخ، کاتی نوێژ و سکاڵا — لە یەک شوێندا، بە خۆڕایی و بە ئاسانی، بەردەستی هەمووان بێت.'),
          style: TextStyle(fontSize: 14, height: 1.8, color: sub),
        ),
        const SizedBox(height: 16),
        Row(children: [
          _stat(Icons.location_city_rounded, _statText(_neighborhoods), tr('گەڕەک'), AppColors.green, isDark),
          const SizedBox(width: 10),
          _stat(Icons.storefront_rounded, _statText(_places), tr('شوێن'), AppColors.orange, isDark),
        ]),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.favorite_rounded, color: Color(0xFF16A34A), size: 16),
          const SizedBox(width: 6),
          Text(tr('بە خۆشەویستی دروستکراوە بۆ خەڵکی کەلار'),
              style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w800, fontSize: 13)),
        ]),
      ]),
    );
  }

  Widget _stat(IconData icon, String value, String label, Color color, bool isDark) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.18 : 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(value, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w900)),
                Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
          ]),
        ),
      );

  // 📞 پەیوەندی
  Widget _contactCard(Color card, Color text, Color sub) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _label(tr('پەیوەندی'), sub),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _box(card),
        child: Column(children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('ژمارەی مۆبایل'), style: TextStyle(fontSize: 12, color: sub)),
                const SizedBox(height: 2),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(_phone,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: text, letterSpacing: 0.5)),
                ),
              ]),
            ),
            IconButton.filledTonal(
              tooltip: tr('کۆپی'),
              onPressed: () {
                Clipboard.setData(const ClipboardData(text: _phone));
                _snack(tr('کۆپی کرا'));
              },
              icon: const Icon(Icons.copy_rounded, size: 20),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: _action(Icons.call_rounded, tr('پەیوەندی'), AppColors.primary, _call),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _action(Icons.chat_rounded, tr('واتسئاپ'), const Color(0xFF1FAF55), () => _openWhatsApp()),
            ),
          ]),
        ]),
      ),
    ]);
  }

  Widget _action(IconData icon, String label, Color color, VoidCallback onTap) => SizedBox(
        height: 48,
        child: FilledButton.icon(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: Icon(icon, size: 20),
          label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      );

  // 🔗 هاوبەشکردن
  Widget _shareCard(Color card, Color text, Color sub, bool isDark) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _label(tr('هاوبەشکردن'), sub),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: _box(card),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: QrImageView(
              data: AppLinks.downloadUrl,
              size: 104,
              padding: EdgeInsets.zero,
              backgroundColor: Colors.white,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(tr('سکان بکە بۆ داگرتنی ئەپ'),
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: text)),
              const SizedBox(height: 10),
              SizedBox(
                height: 42,
                child: FilledButton.icon(
                  onPressed: _share,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: Text(tr('هاوبەشکردن'), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 42,
                child: OutlinedButton.icon(
                  onPressed: _copyLink,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark ? Colors.white : AppColors.primary,
                    side: BorderSide(color: AppColors.primary.withValues(alpha: 0.35)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.link_rounded, size: 18),
                  label: Text(tr('کۆپیکردنی لینک'), style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    ]);
  }

  // ⭐ هەڵسەنگاندن، ڕاپۆرتی کێشە، وەشان
  Widget _linksCard(Color card, Color text, Color sub) {
    Widget tile(IconData icon, Color color, String title, String subtitle, VoidCallback? onTap, {Widget? trailing}) =>
        ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 20),
          ),
          title: Text(title, style: TextStyle(fontWeight: FontWeight.w800, color: text, fontSize: 14.5)),
          subtitle: Text(subtitle, style: TextStyle(color: sub, fontSize: 12.5)),
          trailing: trailing ??
              (onTap == null ? null : Icon(Icons.chevron_left_rounded, color: sub, textDirection: AppLang.direction)),
        );

    return Container(
      decoration: _box(card),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(children: [
          tile(Icons.star_rounded, const Color(0xFFE0A100), tr('ئەپەکە بەدڵتە؟'), tr('تکایە ٥ ئەستێرەمان پێبدە ⭐'), _rate),
          const Divider(height: 1, indent: 16, endIndent: 16),
          tile(
            Icons.bug_report_rounded,
            AppColors.red,
            tr('ناردنی ڕاپۆرتی کێشە'),
            tr('ڕاستەوخۆ لە واتسئاپ، وەشانی ئەپەکەش دەنێردرێت'),
            () => _openWhatsApp(
              text: trf('سڵاو، کێشەیەکم هەیە لە ئەپی ڕێبەری کەلار:\n\n...\n\n— وەشان: {0}', [_version]),
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          tile(Icons.info_rounded, AppColors.purple, tr('وەشانی ئەپ'), _version.isEmpty ? '—' : _version, null),
        ]),
      ),
    );
  }
}
