import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/config/env.dart';
import 'package:kalar_guide_new/config/firebase_setup.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Android وەک پێشتر: Firebase لە google-services.json', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(FirebaseSetup.supported, isTrue);
    expect(FirebaseSetup.options, isNull);
  });

  test('iOS بەبێ ڕێکخستن: Firebase و Google ناچالاکن، ئەپەکە هەر کار دەکات', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AppEnv.isFirebaseIosConfigured, isFalse);
    expect(FirebaseSetup.supported, isFalse);
    expect(AppEnv.isGoogleConfigured, isFalse);
  });
}
