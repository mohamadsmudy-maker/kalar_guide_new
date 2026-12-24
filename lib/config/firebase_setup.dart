// lib/config/firebase_setup.dart
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'env.dart';

/// 🔥 Firebase بۆ هەموو پلاتفۆرمەکان.
///
/// Android ڕێکخستنەکەی لە google-services.json دەخوێنێتەوە (وەک پێشتر).
/// iOS لە --dart-define ـەکان، بۆ ئەوەی GoogleService-Info.plist پێویست نەبێت
/// بخرێتە ناو پرۆژەی Xcode. ئەگەر iOS ڕێکنەخرابێت، Firebase نادەستپێدەکرێت
/// (ئاگادارکردنەوە و Crashlytics نابن) بەڵام ئەپەکە کار دەکات.
class FirebaseSetup {
  FirebaseSetup._();

  static bool get _isIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// `false` ئەگەر لەم پلاتفۆرمە Firebase نییە
  static bool get supported => !kIsWeb && (!_isIos || AppEnv.isFirebaseIosConfigured);

  static FirebaseOptions? get options => _isIos
      ? const FirebaseOptions(
          apiKey: AppEnv.firebaseIosApiKey,
          appId: AppEnv.firebaseIosAppId,
          messagingSenderId: AppEnv.firebaseSenderId,
          projectId: AppEnv.firebaseProjectId,
          storageBucket: AppEnv.firebaseStorageBucket == '' ? null : AppEnv.firebaseStorageBucket,
          iosBundleId: 'com.muhammad.kalar.kalarGuide',
        )
      : null;

  static Future<FirebaseApp> initialize() => Firebase.initializeApp(options: options);
}
