import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/config/theme.dart';
import 'package:kalar_guide_new/widgets/feedback/app_alert_dialog.dart';
import 'package:kalar_guide_new/widgets/feedback/app_sheet.dart';
import 'package:kalar_guide_new/widgets/feedback/app_snack_bar.dart';
import 'package:kalar_guide_new/widgets/feedback/widget_text.dart';

void main() {
  Future<BuildContext> host(WidgetTester t, {bool dark = false, double textScale = 1}) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    late BuildContext ctx;
    await t.pumpWidget(MaterialApp(
      theme: dark ? AppTheme.darkTheme() : AppTheme.lightTheme(),
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox.expand();
      })),
    ));
    return ctx;
  }

  group('AppSnackBar', () {
    test('kind comes from the colour, then from the leading emoji', () {
      AppMessageKind k(String s, [Color? c]) => AppSnackBar.inferKind(Text(s), c);
      expect(k('x', const Color(0xFF0C8466)), AppMessageKind.success);
      expect(k('x', const Color(0xFFDC3545)), AppMessageKind.error);
      expect(k('x', const Color(0xFFAD5F1C)), AppMessageKind.warning);
      expect(k('x', const Color(0xFF1976D2)), AppMessageKind.info);
      expect(k('✅ x'), AppMessageKind.success);
      expect(k('❌ x'), AppMessageKind.error);
      expect(k('⚠️ x'), AppMessageKind.warning);
      expect(k('x'), AppMessageKind.info);
    });

    testWidgets('shows the text without its emoji and runs the action once', (t) async {
      final ctx = await host(t);
      var undo = 0;
      ScaffoldMessenger.of(ctx).showSnackBar(AppSnackBar(
        content: const Text('✅ پاشەکەوت کرا'),
        action: SnackBarAction(label: 'گەڕاندنەوە', onPressed: () => undo++),
      ));
      await t.pumpAndSettle();
      expect(find.text('پاشەکەوت کرا'), findsOneWidget);
      await t.tap(find.text('گەڕاندنەوە'));
      await t.pumpAndSettle();
      expect(undo, 1);
      expect(find.text('پاشەکەوت کرا'), findsNothing);
    });
  });

  test('stripEdgeEmoji keeps letters, digits and inner emoji', () {
    expect(stripEdgeEmoji('سڕینەوەی شوێن 🗑'), 'سڕینەوەی شوێن');
    expect(stripEdgeEmoji('⚠️ ٣ وێنە'), '٣ وێنە');
    expect(stripEdgeEmoji('ا ✅ ب'), 'ا ✅ ب');
    expect(stripEdgeEmoji('✅'), '✅');
  });

  group('AppAlertDialog', () {
    testWidgets('returns the tapped choice', (t) async {
      final ctx = await host(t);
      final result = showDialog<bool>(
        context: ctx,
        builder: (c) => AppAlertDialog(
          tone: DialogTone.danger,
          title: const Row(children: [Icon(Icons.logout_rounded), Text('چوونەدەرەوە')]),
          content: const Text('دڵنیایت؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('نەخێر')),
            ElevatedButton(onPressed: () => Navigator.pop(c, true), child: const Text('بەڵێ')),
          ],
        ),
      );
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);
      expect(t.getSize(find.widgetWithText(FilledButton, 'بەڵێ')),
          t.getSize(find.widgetWithText(FilledButton, 'نەخێر')));
      await t.tap(find.text('بەڵێ'));
      await t.pumpAndSettle();
      expect(await result, isTrue);
    });

    testWidgets('long text, three actions and large font do not overflow', (t) async {
      final ctx = await host(t, dark: true, textScale: 1.6);
      showDialog<void>(
        context: ctx,
        builder: (c) => AppAlertDialog(
          title: const Text('دەتەوێت بڕۆیت؟'),
          content: Text('زانیارییەکانت پاشەکەوت دەکرێن. ' * 20),
          actions: [
            for (final s in ['مانەوە', 'سڕینەوە', 'پاشەکەوت'])
              TextButton(onPressed: () {}, child: Text(s)),
          ],
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('پاشەکەوت').hitTestable(), findsOneWidget);
    });
  });

  testWidgets('SheetHeader close button dismisses the sheet', (t) async {
    final ctx = await host(t);
    showModalBottomSheet<void>(
      context: ctx,
      builder: (_) => const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetHeader(title: 'گۆڕینی جۆر', icon: Icons.category_rounded),
          SheetTile(title: 'سروشت', icon: Icons.park_rounded, selected: true),
        ],
      ),
    );
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(IconButton)), const Size(48, 48));
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(find.text('گۆڕینی جۆر'), findsNothing);
  });
}
