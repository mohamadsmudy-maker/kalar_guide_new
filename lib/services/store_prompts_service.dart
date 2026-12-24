// lib/services/store_prompts_service.dart
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/tr.dart';
import '../widgets/feedback/app_snack_bar.dart';

/// 🏪 دوو پەیوەندی لەگەڵ Play Store — تەنها ئەندرۆید:
///  ① نوێکردنەوە لە ناو ئەپ: ئەگەر وەشانی نوێ هەبێت لە پشتەوە دادەبەزێت و
///     کە ئامادە بوو داوای دەستپێکردنەوە دەکات.
///  ② داوای هەڵسەنگاندن: تەنها جارێک، دوای ئەوەی بەکارهێنەر ئەپەکەی چەند جار
///     کردەوە و چەند ڕۆژ بەکاری هێنا (Google خۆی دیاری دەکات پەنجەرەکە دەردەکەوێت یان نا).
class StorePromptsService {
  StorePromptsService._();

  static const _kLaunches = 'store_launches';
  static const _kFirstSeen = 'store_first_seen_ms';
  static const _kAsked = 'store_review_asked';

  /// چەند جار کردنەوە و چەند ڕۆژ پێش داوای هەڵسەنگاندن
  static const minLaunches = 8;
  static const minDays = 4;

  static bool get _supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// لە دوای دەرکەوتنی شاشەی سەرەکی بانگ دەکرێت.
  static Future<void> run(GlobalKey<ScaffoldMessengerState> messenger) async {
    if (!_supported) return;
    await Future<void>.delayed(const Duration(seconds: 4)); // با سەرەتای ئەپ ئارام بێت
    final updating = await _checkUpdate(messenger);
    if (!updating) await _maybeAskReview(DateTime.now());
  }

  static Future<bool> _checkUpdate(GlobalKey<ScaffoldMessengerState> messenger) async {
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) return false;
      if (info.immediateUpdateAllowed && (info.updatePriority >= 4)) {
        // نوێکردنەوەی گرنگ (ئەولەویەتی ٤-٥ لە Play Console): پەڕەی تەواو
        await InAppUpdate.performImmediateUpdate();
        return true;
      }
      if (!info.flexibleUpdateAllowed) return false;
      final r = await InAppUpdate.startFlexibleUpdate();
      if (r != AppUpdateResult.success) return false;
      messenger.currentState?.showSnackBar(AppSnackBar(
        duration: const Duration(days: 1),
        content: Text(tr('وەشانی نوێی ئەپەکە ئامادەیە')),
        action: SnackBarAction(label: tr('دەستپێکردنەوە'), onPressed: InAppUpdate.completeFlexibleUpdate),
      ));
      return true;
    } catch (e) {
      // لە دەرەوەی Play Store (APKی ڕاستەوخۆ) هەڵە دەدات — ئاساییە
      debugPrint('ℹ️ in-app update: $e');
      return false;
    }
  }

  /// بڕیاری داوای هەڵسەنگاندن — جیاکراوەتەوە بۆ تاقیکردنەوە.
  @visibleForTesting
  static bool shouldAsk({required int launches, required DateTime firstSeen, required DateTime now, required bool asked}) =>
      !asked && launches >= minLaunches && now.difference(firstSeen).inDays >= minDays;

  static Future<void> _maybeAskReview(DateTime now) async {
    try {
      final p = await SharedPreferences.getInstance();
      final launches = (p.getInt(_kLaunches) ?? 0) + 1;
      await p.setInt(_kLaunches, launches);
      final firstMs = p.getInt(_kFirstSeen);
      if (firstMs == null) await p.setInt(_kFirstSeen, now.millisecondsSinceEpoch);
      final first = firstMs == null ? now : DateTime.fromMillisecondsSinceEpoch(firstMs);
      if (!shouldAsk(launches: launches, firstSeen: first, now: now, asked: p.getBool(_kAsked) ?? false)) return;
      final review = InAppReview.instance;
      if (!await review.isAvailable()) return;
      await p.setBool(_kAsked, true);
      await review.requestReview();
    } catch (e) {
      debugPrint('ℹ️ in-app review: $e');
    }
  }
}
