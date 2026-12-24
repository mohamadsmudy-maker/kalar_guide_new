// lib/main.dart
import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode, kDebugMode;
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    hide ChangeNotifierProvider, Consumer, Provider;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';

// ═══════════════════════════════════════════════════════════
// ✅ Config
// ═══════════════════════════════════════════════════════════
import 'config/app_colors.dart';
import 'config/constants.dart';
import 'config/env.dart';
import 'config/firebase_setup.dart';
import 'config/settings_provider.dart';
import 'config/theme.dart';
import 'config/theme_provider.dart';
import 'config/translations.dart';
import 'l10n/tr.dart';
import 'services/app_control.dart';
import 'services/home_widget_service.dart';
import 'services/store_prompts_service.dart';
import 'widgets/common/wide_screen_frame.dart';
import 'widgets/app_gate.dart';
import 'services/prayer/prayer_scheduler.dart';
import 'services/presence_service.dart';
import 'services/price_types.dart';
import 'services/translation_service.dart';

// ═══════════════════════════════════════════════════════════
// ✅ Screens
// ═══════════════════════════════════════════════════════════
import 'screens/about/about_screen.dart';
import 'screens/admin/admin_dashboard.dart';
import 'screens/admin/admin_news.dart';
import 'screens/admin/admin_videos.dart' show VideoEditorSheet;
import 'services/youtube_service.dart';
import 'services/share_intent_service.dart';
import 'services/deep_link_service.dart';
import 'screens/news/news_details.dart';
import 'screens/stores/store_details_dialog.dart';
import 'services/complaint_queue.dart';
import 'services/network_status.dart';
import 'services/waste_schedule_service.dart';
import 'screens/vendor/vendor_panel_screen.dart';
import 'screens/admin/admin_fuel_stations.dart';
import 'screens/admin/admin_gallery.dart';
import 'screens/auth/auth_screen.dart';
import 'screens/categories/categories_screen.dart';
import 'screens/categories/category_details.dart';
import 'screens/daily/daily_screen.dart';
import 'screens/emergency/emergency_main_screen.dart';
import 'screens/events/events_screen.dart';
import 'screens/favorites/favorites_screen.dart';
import 'screens/fuel/fuel_chart_screen.dart';
import 'screens/gallery/gallery_screen.dart';
import 'screens/home/home_screen.dart';
import 'screens/map_screen.dart';
import 'screens/services/services_screen.dart';
import 'screens/legal/privacy_policy_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/settings/settings_screen.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/stores/stores_screen.dart';
import 'screens/videos/user_videos.dart';

// ═══════════════════════════════════════════════════════════
// ✅ Services & Utils
// ═══════════════════════════════════════════════════════════
import 'services/auth_service.dart';
import 'services/local_favorites.dart';
import 'services/cache_service.dart';
import 'services/notification_service.dart';
import 'utils/app_logger.dart';
import 'utils/error_reporter.dart';
import 'utils/kurdish_localizations.dart';

// ═══════════════════════════════════════════════════════════
// ✅ Widgets
// ═══════════════════════════════════════════════════════════
import 'widgets/pro_bottom_nav.dart';
import 'widgets/offline_banner.dart';
import 'widgets/feedback/app_snack_bar.dart';
import 'widgets/feedback/app_alert_dialog.dart';

// ═══════════════════════════════════════════════════════════
// ⚙️ App config (one place to tweak behaviour)
// ═══════════════════════════════════════════════════════════

// false: کاشەکە دەمێنێتەوە بۆ ئەوەی ئەپەکە بێ ئینتەرنێتیش کار بکات
const bool _kClearCacheOnStartup = false;
const Duration _kInitTimeout = Duration(seconds: 5);
const Duration _kExitConfirmWindow = Duration(seconds: 2);
const double _kMinFontScale = 0.8;
const double _kMaxFontScale = 1.6;

// ═══════════════════════════════════════════════════════════
// 🔑 Global Keys
// ═══════════════════════════════════════════════════════════
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

// ═══════════════════════════════════════════════════════════
// 🔑 Startup state
// ═══════════════════════════════════════════════════════════
String _supabaseUrl = '';
String _supabaseAnonKey = '';
bool _supabaseReady = false;
bool _bootstrapped = false;
bool _starting = false;
String _bootReason = '';

// ═══════════════════════════════════════════════════════════
// 🔔 Background Message Handler
// ═══════════════════════════════════════════════════════════
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await FirebaseSetup.initialize();
    AppLogger.i('📩 FCM Background: ${message.messageId}');
  } catch (e, stack) {
    AppLogger.e('❌ Background handler error', e);
    AppLogger.d('$stack');
  }
}

// ═══════════════════════════════════════════════════════════
// 🚀 main()
// ═══════════════════════════════════════════════════════════
Future<void> main() async {
  await runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      try {
        AppLogger.init();
      } catch (e) {
        debugPrint('Logger init failed: $e');
      }

      _installErrorHandlers();
      _configureSystemUi();
      await NetworkStatus.start(); // 📡 بێ ئینتەرنێت → بێ چاوەڕوانی سێرڤەر

      await _start();
    },
    (error, stack) {
      AppLogger.e('🔥 Uncaught zone error', error);
      AppLogger.d('$stack');
      ErrorReporter.recordError(error, stack, fatal: true);
    },
  );
}

void _installErrorHandlers() {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.e(
      '🔥 FlutterError: ${details.exceptionAsString()}',
      details.exception,
    );
    ErrorReporter.recordFlutterError(details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.e('🔥 Platform error', error);
    AppLogger.d('$stack');
    ErrorReporter.recordError(error, stack, fatal: true);
    return true;
  };

  ErrorWidget.builder = (details) {
    if (!kReleaseMode) return ErrorWidget(details.exception);
    return const Material(
      color: Colors.transparent,
      child: Center(
        child: Icon(Icons.error_outline_rounded, color: Colors.grey, size: 32),
      ),
    );
  };
}

void _configureSystemUi() {
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
}

Future<void> _start() async {
  if (_starting) return;
  _starting = true;
  try {
    _bootReason = '';
    if (!_bootstrapped) {
      await _bootstrap();
      _bootstrapped = true;
    } else {
      await _loadEnv();
      await _initSupabase();
      await _initSession();
    }
  } catch (e, stack) {
    AppLogger.e('🔥 Startup failed', e);
    AppLogger.d('$stack');
    _bootReason = '$e';
  } finally {
    _starting = false;
  }

  if (!_supabaseReady) {
    runApp(_BootErrorApp(onRetry: _start, reason: _bootReason));
    return;
  }

  // ✅ ئاگادارکردنەوە و تۆکنی push دوای دەرکەوتنی ئەپ — نەک پێشی
  // (پێشتر تا ١٠ چرکە زیاتر شاشەی سپلاش دەمایەوە لە ئینتەرنێتی خراپدا)
  unawaited(_initPushLate());
  if (!kIsWeb) {
    // تەنها مۆبایل: فایلی ناوخۆیی و ئاگادارکردنەوەی خۆجێیی
    ComplaintQueue.start(); // 📮 سکاڵا هەڵگیراوەکانی بێ ئینتەرنێت
    unawaited(WasteScheduleService.resync()); // 🗑️ ئاگادارکردنەوەی ئۆتۆمبێلی خۆڵ
    unawaited(StorePromptsService.run(scaffoldMessengerKey)); // 🏪 نوێکردنەوە و هەڵسەنگاندن
  }
  _trackCrashContext();
  unawaited(LocalFavorites.ensureLoaded());
  unawaited(PresenceService.start()); // بەکارهێنەرانی چالاک
  if (!kIsWeb) PrayerScheduler.instance.start(); // بانگەکانی ٧ ڕۆژی داهاتوو ڕێک دەخاتەوە

  runApp(
    ProviderScope(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ],
        child: const KalarGuideApp(),
      ),
    ),
  );
}

/// 🖥️ لە شاشەی پان پەڕەکان لە ناوەڕاست دادەنرێن (شێوازی ماڵپەڕ)
ThemeData _withWidePages(ThemeData t) => t.copyWith(
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: WidePageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: WidePageTransitionsBuilder(),
        TargetPlatform.macOS: WidePageTransitionsBuilder(),
        TargetPlatform.linux: WidePageTransitionsBuilder(),
        TargetPlatform.fuchsia: WidePageTransitionsBuilder(),
      }),
    );

Future<void> _bootstrap() async {
  if (_kClearCacheOnStartup) {
    try {
      await CacheService.clear();
      AppLogger.i('🗑️ Cache cleared on startup');
    } catch (e) {
      AppLogger.w('⚠️ Cache clear failed: $e');
    }
  }

  await _loadEnv();

  await Future.wait<void>([
    _initDateFormatting(),
    _initConstants(),
    _initSupabase(),
    _initFirebase(),
  ]);

  await _initSession();
}

/// ناسنامەی بەکارهێنەر و زمان بۆ ڕاپۆرتەکانی Crashlytics (بێ ناو و ژمارە)
void _trackCrashContext() {
  if (!ErrorReporter.enabled) return;
  try {
    final auth = Supabase.instance.client.auth;
    unawaited(ErrorReporter.setUserId(auth.currentUser?.id));
    auth.onAuthStateChange
        .listen((s) => ErrorReporter.setUserId(s.session?.user.id));
    unawaited(ErrorReporter.setKey('lang', AppLang.code));
  } catch (_) {}
}

bool _pushInitDone = false;

Future<void> _initPushLate() async {
  if (_pushInitDone || kIsWeb) return;
  _pushInitDone = true;
  await _initNotifications();
  await _refreshPushToken();
}

Future<void> _loadEnv() async {
  try {
    _supabaseUrl = AppEnv.supabaseUrl;
    _supabaseAnonKey = AppEnv.supabaseAnonKey;

    if (kDebugMode) {
      debugPrint('🔑 URL: ${_supabaseUrl.isEmpty ? "❌ EMPTY" : "✅ OK"}');
      debugPrint('🔑 KEY: ${_supabaseAnonKey.isEmpty ? "❌ EMPTY" : "✅ OK"}');
    }

    if (_supabaseUrl.isEmpty || _supabaseAnonKey.isEmpty) {
      _bootReason = 'Supabase keys are empty — build with --dart-define';
      AppLogger.e('❌ $_bootReason');
    }
  } catch (e) {
    _bootReason = 'Config load failed: $e';
    debugPrint('❌ $_bootReason');
  }
}

Future<void> _initDateFormatting() async {
  try {
    await Future.wait([
      initializeDateFormatting('ku', null),
      initializeDateFormatting('ar', null),
      initializeDateFormatting('en', null),
      initializeDateFormatting('fa', null),
    ]);
    AppLogger.i('✅ DateFormatting initialized');
  } catch (e) {
    AppLogger.w('⚠️ DateFormatting init failed: $e');
  }
}

Future<void> _initConstants() async {
  try {
    await AppConstants.init();
  } catch (e) {
    AppLogger.w('⚠️ AppConstants failed: $e');
  }
}

Future<void> _initSupabase() async {
  if (_supabaseReady) return;

  if (_supabaseUrl.isEmpty || _supabaseAnonKey.isEmpty) {
    AppLogger.e('❌ Supabase keys empty — cannot start');
    return;
  }

  try {
    // ✅ چارەسەرکرا: anonKey گۆڕدرا بۆ publishableKey (بۆ وەشانی نوێی Supabase)
    await Supabase.initialize(
      url: _supabaseUrl,
      publishableKey: _supabaseAnonKey,
    );
    _supabaseReady = true;
    // کاشی ناوخۆیی، پاشان وەرگێڕانە هاوبەشە نوێکان (Supabase: text_translations)
    unawaited(PriceTypes.ensureLoaded());
    if (!kIsWeb) HomeWidgetService.instance.start();
    AppControl.instance.start(); // حالەتی چاککردن، ڕاگەیاندن، نوێکردنەوە، بەشەکان
    unawaited(TranslationService.loadDiskCache()
        .then((_) => TranslationService.syncShared(AppLang.code)));
    AppLogger.i('✅ Supabase initialized');
  } catch (e) {
    _bootReason = 'Supabase init failed: $e';
    AppLogger.e('❌ $_bootReason', e);
  }
}

Future<void> _initFirebase() async {
  // 🌐 وێب: Firebase (push/Crashlytics) تەنها بۆ مۆبایلە؛ iOS تەنها ئەگەر ڕێکخرابێت
  if (!FirebaseSetup.supported) return;
  try {
    await FirebaseSetup.initialize().timeout(_kInitTimeout);
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    await ErrorReporter.initialize();
    AppLogger.i('✅ Firebase initialized');
  } catch (e) {
    AppLogger.w('⚠️ Firebase init failed: $e');
  }
}

Future<void> _initNotifications() async {
  try {
    if (Firebase.apps.isEmpty) return;
    await NotificationService.initialize().timeout(_kInitTimeout);
    AppLogger.i('✅ Notification Service ready');
  } catch (e) {
    AppLogger.e('❌ Notification init failed', e);
  }
}

Future<void> _refreshPushToken() async {
  try {
    if (Firebase.apps.isEmpty || !AuthSessionManager.isLoggedIn) return;
    await NotificationService.refreshToken().timeout(_kInitTimeout);
  } catch (e) {
    AppLogger.w('⚠️ Push token refresh failed: $e');
  }
}

Future<void> _initSession() async {
  if (!_supabaseReady) return;
  try {
    if (Supabase.instance.client.auth.currentUser == null && !NetworkStatus.offline) {
      try {
        await Supabase.instance.client.auth
            .signInAnonymously()
            .timeout(_kInitTimeout);
        AppLogger.i('✅ Supabase Anonymous Auth initialized');
      } catch (e) {
        AppLogger.w('⚠️ Anonymous Auth failed: $e');
      }
    }

    await AuthSessionManager.initSession().timeout(_kInitTimeout);
    AppLogger.i('✅ initSession تەواو');
  } catch (e) {
    AppLogger.w('⚠️ initSession error: $e');
  }
}

// ═══════════════════════════════════════════════════════════
// 🧯 Boot error screen
// ═══════════════════════════════════════════════════════════
class _BootErrorApp extends StatefulWidget {
  final Future<void> Function() onRetry;
  final String reason;

  const _BootErrorApp({required this.onRetry, this.reason = ''});

  @override
  State<_BootErrorApp> createState() => _BootErrorAppState();
}

class _BootErrorAppState extends State<_BootErrorApp> {
  bool _retrying = false;

  Future<void> _retry() async {
    HapticFeedback.mediumImpact();
    setState(() => _retrying = true);
    await widget.onRetry();
    if (mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Directionality(
        textDirection: AppLang.direction,
        child: Scaffold(
          backgroundColor: AppColors.darkBackground,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: AppColors.redSoft,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.cloud_off_rounded,
                      color: Color(0xFFDC3545),
                      size: 52,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    tr('ئەپەکە نەتوانرا دەستپێبکات'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    tr('ڕێکخستنی پەیوەندی بە سێرڤەرەوە نەدۆزرایەوە. تکایە ئینتەرنێتەکەت بپشکنە و دووبارە هەوڵبدەرەوە.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                  if (!kReleaseMode && widget.reason.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        tr(widget.reason),
                        textAlign: TextAlign.center,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFAD5F1C),
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _retrying ? null : _retry,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _retrying
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(
                      tr('دووبارە هەوڵبدەرەوە'),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// 🎨 App Widget
// ═══════════════════════════════════════════════════════════
class KalarGuideApp extends StatelessWidget {
  const KalarGuideApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeMode =
        context.select<ThemeProvider, ThemeMode>((p) => p.themeMode);
    final settingsProvider = context.watch<SettingsProvider>();

    // ✅ چارەسەرکرا: بانگکردنی فەنکشنەکانی theme بە دروستی
    final lightTextTheme = settingsProvider.getLightTextTheme(
      AppTheme.baseTextTheme(),
    );
    final darkTextTheme = settingsProvider.getDarkTextTheme(
      AppTheme.baseTextTheme(),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppConstants.appName,
      navigatorKey: navigatorKey,
      scaffoldMessengerKey: scaffoldMessengerKey,
      locale: settingsProvider.locale,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        KurdishMaterialLocalizationsDelegate(),
        KurdishCupertinoLocalizationsDelegate(),
        KurdishWidgetsLocalizationsDelegate(),
      ],
      supportedLocales: const [
        Locale('ku', 'IQ'),
        Locale('ar', 'AE'),
        Locale('en', 'US'),
        Locale('fa', 'IR'),
      ],
      theme: _withWidePages(AppTheme.lightTheme(textTheme: lightTextTheme)),
      darkTheme: _withWidePages(AppTheme.darkTheme(textTheme: darkTextTheme)),
      themeMode: themeMode,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlay =
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark;

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            systemNavigationBarContrastEnforced: false,
          ),
          child: MediaQuery(
            // ✅ قەبارەی فۆنتی سیستەم (accessibility) × ڕێکخستنی ناو ئەپ
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(
                (MediaQuery.textScalerOf(context).scale(1) *
                        settingsProvider.fontScale)
                    .clamp(_kMinFontScale, _kMaxFontScale)
                    .toDouble(),
              ),
            ),
            // ✅ ئاراستە بەپێی زمان: کوردی/عەرەبی ڕاست-بۆ-چەپ، ئینگلیزی چەپ-بۆ-ڕاست
            child: Directionality(
              textDirection: AppLang.direction,
              child: OfflineBanner(child: AppGate(child: _KeyboardDismisser(child: child ?? const SizedBox.shrink()))),
            ),
          ),
        );
      },
      onGenerateRoute: _onGenerateRoute,
      home: const SplashScreen(),
    );
  }

  static MaterialPageRoute<T> _page<T>(
    RouteSettings settings,
    WidgetBuilder builder,
  ) {
    return MaterialPageRoute<T>(settings: settings, builder: builder);
  }

  /// گواستنەوەی نەرم (fade) — لە شاشەی سەرەتاوە بۆ ناو ئەپ، بێ ڕاکێشانی لاتەنیشت
  static PageRouteBuilder<T> _fade<T>(RouteSettings settings, WidgetBuilder builder) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 450),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (context, _, __) => builder(context),
      transitionsBuilder: (_, animation, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
    );
  }

  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/main':
        return _fade(settings, (_) => const MainContainerScreen());
      case '/auth':
        return _page(settings, (_) => const AuthScreen());
      case '/settings':
        return _page(settings, (_) => const SettingsScreen());
      case '/about':
        return _page(settings, (_) => const AboutScreen());
      case '/emergency':
        return _page(settings, (_) => const EmergencyScreen());
      case '/events':
        return _page(settings, (_) => const EventsScreen());
      case '/map':
        return _page(settings, (_) => const MapScreen());
      case '/category':
        final catName = settings.arguments as String? ?? '';
        if (catName.isEmpty) {
          return _page(settings, (_) => const CategoriesScreen());
        }
        return _page(
          settings,
          (_) => CategoryDetailsScreen(categoryName: catName),
        );
      case '/fuel':
        if (!AuthSessionManager.isAdmin) return _unauthorizedRoute();
        return _page(settings, (_) => const AdminFuelStationsScreen());
      case '/admin':
        if (!AuthSessionManager.isAdmin) return _unauthorizedRoute();
        return _page(settings, (_) => const AdminDashboardScreen());
      case '/fuel-chart':
        final args = settings.arguments;
        if (args is! Map<String, dynamic>) {
          return _errorRoute('Arguments نەدۆزرایەوە');
        }
        final history = args['history'];
        final fuelType = args['fuelType'];
        if (history is! List || fuelType is! String) {
          return _errorRoute('Arguments ی نادروست');
        }
        return _page(
          settings,
          (_) => FuelChartScreen(
            history: history.cast<Map<String, dynamic>>(),
            fuelType: fuelType,
          ),
        );
      case '/profile':
        return _page(settings, (_) => const ProfileScreen());
      case '/favorites':
        return _page(settings, (_) => const FavoritesScreen());
      case '/videos':
        return _page(settings, (_) => const UserVideosScreen());
      case '/gallery':
        return _page(settings, (_) => const GalleryScreen());
      case '/admin-gallery':
        if (!AuthSessionManager.isAdmin) return _unauthorizedRoute();
        return _page(settings, (_) => const AdminGallery());
      case '/onboarding':
        return _fade(
          settings,
          (context) => OnboardingScreen(
            onComplete: () {
              Navigator.pushReplacementNamed(context, '/main');
            },
          ),
        );
      default:
        return _errorRoute('Route not found: ${settings.name}');
    }
  }

  Route<dynamic> _errorRoute(String message) {
    return MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: Text(tr('هەڵە')),
          backgroundColor: AppColors.red,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(tr(message), textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }

  Route<dynamic> _unauthorizedRoute() {
    return MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: Text(tr('⛔ دەستڕاگەیشتن ڕەتکرایەوە')),
          backgroundColor: AppColors.red,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Text(tr('تەنها ئەدمین دەتوانێت ئەم شاشەیە ببینێت')),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// 🏠 Main Container
// ═══════════════════════════════════════════════════════════
class MainContainerScreen extends StatefulWidget {
  final int initialIndex;

  const MainContainerScreen({super.key, this.initialIndex = 0});

  @override
  State<MainContainerScreen> createState() => _MainContainerScreenState();
}

class _MainContainerScreenState extends State<MainContainerScreen> {
  static const int _tabCount = 5;

  late int _currentIndex;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastBackPress;
  StreamSubscription<SharedNewsDraft>? _shareSub;

  late final List<Widget Function()> _builders;
  final List<Widget?> _cache = List<Widget?>.filled(_tabCount, null);

  void _openDrawer() => _scaffoldKey.currentState?.openDrawer();

  void _goTo(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, _tabCount - 1);

    _builders = [
      () => HomeScreen(onMenuTap: _openDrawer),
      () => StoresScreen(onMenuTap: _openDrawer),
      () => ServicesScreen(onMenuTap: _openDrawer),
      () => DailyScreen(onMenuTap: _openDrawer),
      () => const ProfileScreen(),
    ];

    // 🌐 وێب: شێر و لینکی ناو ئەپ (platform channel) نییە
    if (kIsWeb) return;

    // 📤 شێر لە Facebook و ئەپەکانی تر → فۆرمی هەواڵی پڕکراو (تەنها ئەدمین)
    _shareSub = ShareIntentService.stream.listen(_openSharedNews);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final d = await ShareIntentService.initial();
      if (d != null) _openSharedNews(d);
    });

    // 🔗 شوێن/هەواڵی شێرکراو → ڕاستەوخۆ لە ئەپدا
    _linkSub = DeepLinkService.stream.listen(_openLink);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final l = await DeepLinkService.initial();
      if (l != null) _openLink(l);
    });
  }

  StreamSubscription<(String, String)>? _linkSub;

  Future<void> _openLink((String, String) link) async {
    final (type, id) = link;
    try {
      final db = Supabase.instance.client;
      final table = type == 'place' ? 'dukan' : 'news';
      final row = await db.from(table).select().eq('id', id).maybeSingle();
      if (!mounted) return;
      if (row == null) {
        ScaffoldMessenger.of(context).showSnackBar(AppSnackBar(kind: AppMessageKind.warning, content: Text(tr('ئەم بابەتە نەدۆزرایەوە'))));
        return;
      }
      if (type == 'place') {
        _goTo(1);
        StoreDetailsDialog.show(context, row);
      } else {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => NewsDetailsScreen(newsItem: row)));
      }
    } catch (e) {
      debugPrint('⚠️ open link $link: $e');
    }
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    _linkSub?.cancel();
    super.dispose();
  }

  void _openSharedNews(SharedNewsDraft draft) {
    if (!mounted) return;
    if (!AuthSessionManager.isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(AppSnackBar(
        kind: AppMessageKind.warning,
        content: Text(tr('تەنها ئەدمین دەتوانێت هەواڵ لە ڕێگەی شێرەوە بڵاو بکاتەوە')),
      ));
      return;
    }
    // 🎬 لینکی یوتیووب → فۆرمی ڤیدیۆ (ناونیشان و وێنە خۆکار دێن)
    final url = draft.sourceUrl;
    if (YoutubeService.isVideoUrl(url)) {
      _openSharedVideo(url!, draft.title);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AddNewsScreen(draft: draft),
    ));
  }

  Future<void> _openSharedVideo(String url, String title) async {
    // ناونیشانی شێر هەندێک جار تەنها لینکەکە یان «Watch on YouTube»ـە؛ oEmbed باشترە
    final clean = title.contains('http') || title.toLowerCase().contains('youtube') ? null : title;
    final saved = await VideoEditorSheet.show(context, initialUrl: url, initialTitle: clean);
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(AppSnackBar(
        content: Text(tr('✅ ڤیدیۆکە بڵاوکرایەوە')),
        backgroundColor: const Color(0xFF0C8466),
      ));
    }
  }

  Widget _pageAt(int i) {
    final visited = _cache[i] != null || i == _currentIndex;
    if (!visited) return const SizedBox.shrink();
    return _cache[i] ??= _builders[i]();
  }

  void _handleBack() {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold != null && scaffold.isDrawerOpen) {
      scaffold.closeDrawer();
      return;
    }

    if (_currentIndex != 0) {
      setState(() => _currentIndex = 0);
      return;
    }

    final now = DateTime.now();
    final last = _lastBackPress;
    if (last != null && now.difference(last) < _kExitConfirmWindow) {
      SystemNavigator.pop();
      return;
    }

    _lastBackPress = now;
    HapticFeedback.selectionClick();
    final lang = context.read<SettingsProvider>().languageId;
    final msg = switch (lang) {
      'en' => 'Press back again to exit',
      'ar' => 'اضغط رجوع مرة أخرى للخروج',
      'fa' => 'برای خروج دوباره دکمهٔ بازگشت را بزنید',
      _ => 'بۆ دەرچوون دووبارە دوگمەی گەڕانەوە دابگرە',
    };
    scaffoldMessengerKey.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        AppSnackBar(
          content: Text(tr(msg)),
          duration: _kExitConfirmWindow,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lang = context.select<SettingsProvider, String>((s) => s.languageId);

    String t(String key, String fallback) {
      final translated = AppTranslations.t(key, lang);
      return translated == key ? fallback : translated;
    }

    final navItems = [
      ProNavItem(
        label: t('nav_home', 'سەرەکی'),
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
      ),
      ProNavItem(
        label: t('nav_places', 'شوێنەکان'),
        icon: Icons.location_on_outlined,
        activeIcon: Icons.location_on_rounded,
      ),
      // 🧰 خزمەتگوزارییەکان — نەخشە، گەلەری، ڤیدیۆ، فریاکەوتن...
      ProNavItem(
        label: tr('خزمەتگوزاری'),
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
      ),
      ProNavItem(
        label: t('nav_daily', 'ڕۆژانە'),
        icon: Icons.calendar_today_outlined,
        activeIcon: Icons.calendar_today_rounded,
      ),
      // 👤 پرۆفایل (دڵخوازەکان لە ناویدان) — کۆتا دوگمە
      ProNavItem(
        label: tr('پرۆفایل'),
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
      ),
    ];

    // 🖥️ شاشەی پان: مێنیوی تەنیشت لە جیاتی شریتی خوارەوە
    final wide = WideLayout.isWide(context);
    final tabs = IndexedStack(
      index: _currentIndex,
      children: [for (var i = 0; i < _tabCount; i++) _pageAt(i)],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        key: _scaffoldKey,
        // ناوەڕۆک لە سەرووی شریتەکەوە کۆتایی دێت، بۆیە بازنەکە دوایین کارت دانابۆشێت
        extendBody: false,
        drawer: _AppDrawer(lang: lang, isDark: isDark),
        body: wide
            ? Row(children: [
                _WideSideNav(
                  items: navItems,
                  currentIndex: _currentIndex,
                  onTap: _goTo,
                  onMenu: _openDrawer,
                  isDark: isDark,
                ),
                Expanded(
                  child: CenteredPane(
                    width: WideLayout.contentWidth,
                    shadow: false,
                    child: tabs,
                  ),
                ),
              ])
            : tabs,
        bottomNavigationBar: wide ? null : ProBottomNav(
          currentIndex: _currentIndex,
          onTap: _goTo,
          items: navItems,
          enableHaptics: true,
          activeColor: isDark ? AppColors.primaryOnDark : AppColors.primary,
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// ⌨️ داخستنی کیبۆرد: کرتەکردن لە دەرەوەی خانە، یان ڕاکێشانی لیست
//    (iPhone دوگمەی گەڕانەوەی نییە بۆ داخستنی کیبۆرد)
// ═══════════════════════════════════════════════════════════
class _KeyboardDismisser extends StatelessWidget {
  const _KeyboardDismisser({required this.child});

  final Widget child;

  static void _hide() {
    final f = FocusManager.instance.primaryFocus;
    if (f != null && f.hasPrimaryFocus) f.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _hide,
      child: NotificationListener<ScrollStartNotification>(
        // تەنها کاتێک بەکارهێنەر بە پەنجە لیستەکە ڕادەکێشێت
        onNotification: (n) {
          if (n.dragDetails != null) _hide();
          return false;
        },
        child: child,
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// 🖥️ مێنیوی تەنیشت (شێوازی ماڵپەڕ)
// ═══════════════════════════════════════════════════════════
class _WideSideNav extends StatelessWidget {
  const _WideSideNav({
    required this.items,
    required this.currentIndex,
    required this.onTap,
    required this.onMenu,
    required this.isDark,
  });

  final List<ProNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final VoidCallback onMenu;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    // 🎨 شینی تۆخی ئەپ (هەمان ڕەنگی سەرپەڕەکان)
    const fg = Colors.white;
    const sub = Colors.white70;
    const active = Colors.white;
    return Container(
      width: 256,
      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: Image.asset('assets/images/kalar.png', width: 42, height: 42, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const Icon(Icons.explore_rounded, color: active, size: 36)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(tr('ڕێبەری کەلار'),
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: fg)),
                    Text(tr('ڕێبەری شاری کەلار'), style: const TextStyle(fontSize: 12, color: sub)),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: 6),
            for (final (i, item) in items.indexed)
              _tile(
                icon: i == currentIndex ? item.activeIcon : item.icon,
                label: item.label,
                selected: i == currentIndex,
                active: active,
                fg: fg,
                onTap: () => onTap(i),
              ),
            // 🛠️ ئەدمین: ڕاستەوخۆ بۆ پانێڵی بەڕێوەبردن
            ValueListenableBuilder<Map<String, dynamic>?>(
              valueListenable: AuthSessionManager.userNotifier,
              builder: (context, user, _) => user?['role'] == 'admin'
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _tile(
                        icon: Icons.admin_panel_settings_rounded,
                        label: tr('پانێڵی بەڕێوەبردن'),
                        selected: false,
                        active: active,
                        fg: fg,
                        onTap: () => Navigator.of(context).pushNamed('/admin'),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const Spacer(),
            // 👤 بەکارهێنەر
            ValueListenableBuilder<Map<String, dynamic>?>(
              valueListenable: AuthSessionManager.userNotifier,
              builder: (context, user, _) {
                final name = (user?['name'] ?? '').toString().trim();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onTap(items.length - 1),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: Colors.white,
                          child: name.isEmpty
                              ? const Icon(Icons.person_rounded, color: AppColors.primary, size: 20)
                              : Text(name.characters.first,
                                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(name.isEmpty ? tr('میوان') : name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: fg, fontWeight: FontWeight.w800, fontSize: 13.5)),
                            if (user?['role'] == 'admin')
                              Text(tr('ئەدمین'), style: const TextStyle(color: sub, fontSize: 11.5)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                );
              },
            ),
            const Divider(height: 1, color: Colors.white24),
            _tile(
              icon: Icons.menu_rounded,
              label: tr('مێنیو'),
              selected: false,
              active: active,
              fg: fg,
              onTap: onMenu,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  Widget _tile({
    required IconData icon,
    required String label,
    required bool selected,
    required Color active,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? active.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(icon, color: selected ? active : fg.withValues(alpha: 0.75), size: 22),
              const SizedBox(width: 14),
              Expanded(
                child: Text(label,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                      color: selected ? active : fg,
                    )),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════
// 📂 Drawer
// ═══════════════════════════════════════════════════════════
class _AppDrawer extends StatelessWidget {
  final String lang;
  final bool isDark;

  const _AppDrawer({required this.lang, required this.isDark});

  Color get _bg => isDark ? AppColors.darkSurface : const Color(0xFFFCFAFC);

  String _t(String key, String fallback) {
    final translated = AppTranslations.t(key, lang);
    return translated == key ? fallback : translated;
  }

  void _go(BuildContext context, {Widget? screen, String? route}) {
    final nav = Navigator.of(context);
    nav.pop();
    if (screen != null) {
      nav.push(MaterialPageRoute(builder: (_) => screen));
    } else if (route != null) {
      nav.pushNamed(route);
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    Navigator.of(context).pop(); // close drawer
    final ctx = navigatorKey.currentContext;
    if (ctx == null) return;

    final ok = await showDialog<bool>(
      context: ctx,
      builder: (dCtx) => Directionality(
        textDirection: AppLang.direction,
        child: AppAlertDialog(
          tone: DialogTone.danger,
          title: Row(
            children: [
              const Icon(Icons.logout_rounded, color: Color(0xFFDC3545)),
              const SizedBox(width: 8),
              Text(
                _t('logout', 'چوونەدەرەوە'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Text(
            _t('logout_confirm', 'دڵنیایت دەتەوێت لە هەژمارەکەت بچیتە دەرەوە؟'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx, false),
              child: Text(
                _t('no', 'نەخێر'),
                style: const TextStyle(color: Color(0xFF757575)),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC3545),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(dCtx, true),
              child: Text(_t('yes_logout', 'بەڵێ، دەرچوون')),
            ),
          ],
        ),
      ),
    );

    if (ok == true) await AuthSessionManager.clearSession();
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.84,
      // ✅ لای ناوەوەی دراوەر خڕ دەبێت (لە RTL و LTR هەردووکیان)
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(
          end: Radius.circular(30),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        child: Container(
          color: _bg,
          child: Consumer<ThemeProvider>(
            builder: (context, themeProvider, _) {
              return ValueListenableBuilder<Map<String, dynamic>?>(
                valueListenable: AuthSessionManager.userNotifier,
                builder: (context, userProfile, _) {
                  final isLogged = userProfile != null;
                  final displayName = isLogged
                      ? (userProfile['name']?.toString() ??
                          _t('user', 'بەکارهێنەر'))
                      : _t('welcome_guest', 'میوانی خۆشەویست');
                  final displayPhone = isLogged
                      ? (userProfile['phone']?.toString() ?? '')
                      : _t('app_name', 'ڕێبەری کەلار');

                  final role = userProfile?['role']?.toString().toLowerCase() ??
                      'customer';
                  final isAdmin = role == 'admin';
                  final isVendor =
                      role == 'vendor' || role == 'department' || isAdmin;

                  return Material(
                    color: _bg,
                    child: ListView(
                      padding: EdgeInsets.zero,
                      children: [
                        _header(
                          displayName,
                          displayPhone,
                          role,
                          isLogged,
                          onTap: isLogged
                              ? () =>
                                  _go(context, screen: const ProfileScreen())
                              : null,
                        ),
                        // هەموو بەشە گشتییەکان لە ناڤیگەیشن و تابی
                        // «خزمەتگوزاری»دان — لێرە تەنها بەڕێوەبردن و ڕێکخستن
                        if (isVendor) ...[
                          const SizedBox(height: 8),
                          _section(_t('drawer_sec_manage', 'بەڕێوەبردن')),
                          // ڤێندەری شوێن ڕاستەوخۆ دەچێتە «پانێڵەکەم»
                          if (role == 'vendor')
                            _item(
                              context,
                              icon: Icons.storefront_rounded,
                              color: AppColors.toneTeal,
                              title: tr('پانێڵەکەم 🏪'),
                              onTap: () => _go(context,
                                  screen: const VendorPanelScreen()),
                            )
                          else
                            _item(
                              context,
                              icon: Icons.admin_panel_settings_rounded,
                              color: Colors.blueGrey,
                              title: isAdmin
                                  ? _t('drawer_admin', 'پانێڵی ئەدمین 👑')
                                  : _t('drawer_vendor', 'پانێڵی بەڕێوەبردن 🏪'),
                              onTap: () => _go(
                                context,
                                screen: const AdminDashboardScreen(),
                              ),
                            ),
                          if (isAdmin)
                            _item(
                              context,
                              icon: Icons.photo_library_rounded,
                              color: AppColors.orange,
                              title: _t('drawer_admin_gallery',
                                  'بەڕێوەبردنی گەلەری 📸'),
                              onTap: () =>
                                  _go(context, route: '/admin-gallery'),
                            ),
                        ],
                        const Divider(height: 20),
                        _section(_t('drawer_sec_settings', 'ڕێکخستن')),
                        _item(
                          context,
                          icon: Icons.settings_rounded,
                          color: Colors.blueGrey,
                          title: _t('drawer_settings', 'ڕێکخستنەکان ⚙️'),
                          onTap: () => _go(context, route: '/settings'),
                        ),
                        _themeSwitch(context, themeProvider),
                        _item(
                          context,
                          icon: Icons.person_pin_rounded,
                          color: AppColors.secondary,
                          title: _t('drawer_about', 'دەربارەی من 👨‍💻'),
                          onTap: () =>
                              _go(context, screen: const AboutScreen()),
                        ),
                        _item(
                          context,
                          icon: Icons.privacy_tip_rounded,
                          color: const Color(0xFF5B6B82),
                          title: tr('سیاسەتی تایبەتمەندی'),
                          onTap: () =>
                              _go(context, screen: const PrivacyPolicyScreen()),
                        ),
                        const Divider(height: 20),
                        if (!isLogged)
                          _item(
                            context,
                            icon: Icons.login_rounded,
                            color: AppColors.green,
                            title: _t('drawer_login',
                                'چوونەژوورەوە / دروستکردنی ئەکاونت'),
                            onTap: () async {
                              final nav = Navigator.of(context);
                              nav.pop();
                              await nav.push(
                                MaterialPageRoute(
                                  builder: (_) => const AuthScreen(),
                                ),
                              );
                              try {
                                await NotificationService.refreshToken();
                              } catch (e) {
                                AppLogger.w('⚠️ refreshToken: $e');
                              }
                            },
                          )
                        else
                          _item(
                            context,
                            icon: Icons.logout_rounded,
                            color: const Color(0xFFDC3545),
                            textColor: const Color(0xFFDC3545),
                            title: _t('drawer_logout', 'چوونەدەرەوە لە هەژمار'),
                            onTap: () => _confirmLogout(context),
                          ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _header(
    String name,
    String phone,
    String role,
    bool isLogged, {
    VoidCallback? onTap,
  }) {
    String? roleLabel;
    switch (role) {
      case 'admin':
        roleLabel = _t('role_admin', 'ئەدمین 👑');
        break;
      case 'vendor':
        roleLabel = _t('role_vendor', 'فرۆشیار 🏪');
        break;
      case 'department':
        roleLabel = _t('role_department', 'فەرمانگە 🏛️');
        break;
    }

    final initial = (isLogged && name.trim().isNotEmpty)
        ? name.trim().characters.first.toUpperCase()
        : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap();
              },
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          decoration: const BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(30),
              bottomRight: Radius.circular(30),
            ),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: Colors.white,
                child: initial != null
                    ? Text(
                        tr(initial),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      )
                    : const Icon(
                        Icons.person,
                        size: 34,
                        color: AppColors.primary,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      tr(name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        tr(phone),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                        ),
                      ),
                    ],
                    if (roleLabel != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          tr(roleLabel),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Text(
        tr(title),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w900,
          color: isDark ? Colors.white54 : Colors.grey[600],
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required VoidCallback onTap,
    Color? textColor,
  }) {
    return Material(
      color: _bg,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: color.withValues(alpha: isDark ? 0.20 : 0.10),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(
          tr(title),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: textColor ?? (isDark ? Colors.white : Colors.black87),
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: isDark ? Colors.white54 : Colors.grey[500],
        ),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
      ),
    );
  }

  Widget _themeSwitch(BuildContext context, ThemeProvider themeProvider) {
    final effectiveIsDark = themeProvider.isDark(context);

    return Material(
      color: _bg,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: (effectiveIsDark ? AppColors.orange : AppColors.purple)
                .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(
            effectiveIsDark
                ? Icons.dark_mode_rounded
                : Icons.light_mode_rounded,
            color: effectiveIsDark ? AppColors.orange : AppColors.purple,
            size: 20,
          ),
        ),
        // ناونیشان جێگیرە («دۆخی تاریک») و سویچەکە دەڵێت کراوەیە یان نا —
        // پێشتر ناوەکە لەگەڵ دۆخەکە دەگۆڕا و ڕوون نەبوو سویچ چی دەکات.
        title: Text(
          tr('دۆخی تاریک'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        trailing: Switch(
          value: effectiveIsDark,
          onChanged: (value) {
            HapticFeedback.selectionClick();
            themeProvider.toggleTheme(value);
          },
          activeThumbColor: Colors.white,
          activeTrackColor: AppColors.primary,
        ),
      ),
    );
  }
}
