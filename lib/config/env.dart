// lib/config/env.dart
import 'package:flutter/foundation.dart';

/// 🔐 کلیلەکانی ئەپ — Ultra Pro Max
class AppEnv {
  AppEnv._();

  // ═══════════════════════════════════════════════════════════
  // 🔑 Supabase
  // ═══════════════════════════════════════════════════════════
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  // ═══════════════════════════════════════════════════════════
  // 🔵 Google Sign-In — «Web client ID» (لە Google Cloud / Firebase)
  // نهێنی نییە. ئەگەر بەتاڵ بێت، دوگمەی Google پیشان نادرێت.
  // ═══════════════════════════════════════════════════════════
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  /// 🍎 «iOS client ID» ی Google. iOS بەبێ ئەمە چوونەژوورەوەی Google ی نییە.
  static const String googleIosClientId = String.fromEnvironment(
    'GOOGLE_IOS_CLIENT_ID',
    defaultValue: '',
  );

  static bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// 🌐 وێب: google_sign_in ڕێگەیەکی تری دەوێت (renderButton)، بۆیە لە وێبدا
  /// تەنها چوونەژوورەوە بە مۆبایل و پاسۆرد هەیە
  static bool get isGoogleConfigured =>
      !kIsWeb && googleWebClientId.isNotEmpty && (!_isIos || googleIosClientId.isNotEmpty);

  // ═══════════════════════════════════════════════════════════
  // 🍎 iOS: هەموویان نهێنی نین، بەڵام لە git ـدا نین (Codemagic دەیاننێرێت).
  // بەتاڵ = ئەو بەشە لەسەر iOS ناچالاکە، ئەپەکە هەر کار دەکات.
  // ═══════════════════════════════════════════════════════════

  /// نەخشەی Google لەسەر iOS؛ ئەگەر نا، OpenStreetMap
  static const bool googleMapsIos = bool.fromEnvironment('GOOGLE_MAPS_IOS');

  /// Firebase ی iOS (لە GoogleService-Info.plist)
  static const String firebaseIosApiKey = String.fromEnvironment('FIREBASE_IOS_API_KEY');
  static const String firebaseIosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const String firebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const String firebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String firebaseStorageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

  static bool get isFirebaseIosConfigured =>
      firebaseIosApiKey.isNotEmpty &&
      firebaseIosAppId.isNotEmpty &&
      firebaseSenderId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;

  // ═══════════════════════════════════════════════════════════
  // 🛠️ Debug Flags
  // ═══════════════════════════════════════════════════════════
  static const bool enableLogging = bool.fromEnvironment(
    'ENABLE_LOGGING',
    defaultValue: true,
  );

  static const bool enableDebugBanner = bool.fromEnvironment(
    'ENABLE_DEBUG_BANNER',
    defaultValue: false,
  );

  // ═══════════════════════════════════════════════════════════
  // ✅ پشکنین
  // ═══════════════════════════════════════════════════════════
  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static List<String> get missingVariables {
    final missing = <String>[];
    if (supabaseUrl.isEmpty) missing.add('SUPABASE_URL');
    if (supabaseAnonKey.isEmpty) missing.add('SUPABASE_ANON_KEY');
    return missing;
  }

  static void validateInRelease() {
    final missing = missingVariables;
    if (missing.isEmpty) return;

    final message =
        '❌ Missing required env vars: ${missing.join(', ')}\n'
        'Run with:\n'
        '  flutter build apk \\\n'
        '    --dart-define=SUPABASE_URL=... \\\n'
        '    --dart-define=SUPABASE_ANON_KEY=...';

    if (kReleaseMode) {
      throw StateError(message);
    } else {
      debugPrint('⚠️ WARNING: $message');
      debugPrint('⚠️ App may not function correctly in debug mode.');
    }
  }

  static bool get isReady => isSupabaseConfigured;

  static void printStatus() {
    if (!enableLogging || kReleaseMode) return;
    debugPrint('═══════════════════════════════════════════');
    debugPrint('🔐 AppEnv Status');
    debugPrint('═══════════════════════════════════════════');
    debugPrint('  Supabase URL:      ${supabaseUrl.isEmpty ? "❌ missing" : "✅ set"}');
    debugPrint('  Supabase Key:      ${supabaseAnonKey.isEmpty ? "❌ missing" : "✅ set"}');
    debugPrint('  Logging:           ${enableLogging ? "✅ on" : "❌ off"}');
    debugPrint('  Release mode:      ${kReleaseMode ? "✅ yes" : "❌ no (debug)"}');
    debugPrint('═══════════════════════════════════════════');
  }
}