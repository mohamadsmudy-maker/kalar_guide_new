import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/screens/profile/change_password_sheet.dart';
import 'package:kalar_guide_new/utils/db_errors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late List<(String, String)> calls;
  var answer = 'ok';

  Future<void> open(WidgetTester t) async {
    calls = [];
    await t.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: ChangePasswordSheet(sender: (o, n) async {
            calls.add((o, n));
            return answer;
          }),
        ),
      ),
    ));
  }

  Future<void> fill(WidgetTester t, String old, String next, String again) async {
    final f = find.byType(TextFormField);
    await t.enterText(f.at(0), old);
    await t.enterText(f.at(1), next);
    await t.enterText(f.at(2), again);
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
  }

  testWidgets('پاسۆردی کورت یان جیاواز نانێردرێت', (t) async {
    await open(t);
    await fill(t, 'oldpass1', 'short', 'short');
    expect(find.text('پاسۆردی نوێ دەبێت لانیکەم ٨ پیت بێت'), findsOneWidget);
    await fill(t, 'oldpass1', 'newpass123', 'newpass124');
    expect(find.text('پاسۆردەکان وەک یەک نین ⚠'), findsOneWidget);
    await fill(t, 'oldpass1', 'oldpass1', 'oldpass1');
    expect(find.text('پاسۆردی نوێ وەک کۆنەکەیە'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('پاسۆردی کۆنی هەڵە: پەیامی ڕوون و دەتوانرێت دووبارە هەوڵ بدرێت', (t) async {
    answer = 'wrong_password';
    await open(t);
    await fill(t, 'bad', 'newpass123', 'newpass123');
    expect(calls, [('bad', 'newpass123')]);
    expect(find.text('پاسۆردی ئێستا هەڵەیە'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNotNull);
  });

  testWidgets('سەرکەوتوو: پەنجەرەکە دادەخرێت و true دەگەڕێنێتەوە', (t) async {
    answer = 'ok';
    bool? result;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showDialog<bool>(
            context: context,
            builder: (_) => Scaffold(body: ChangePasswordSheet(sender: (o, n) async => answer)),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await fill(t, 'oldpass1', 'newpass123', 'newpass123');
    expect(result, isTrue);
    expect(find.byType(ChangePasswordSheet), findsNothing);
  });

  test('هەوڵی زۆر جیا دەکرێتەوە لە هەڵەکانی تر', () {
    expect(isTooManyAttempts(const PostgrestException(message: 'too_many_attempts', code: 'P0001')), isTrue);
    expect(isTooManyAttempts(const PostgrestException(message: 'x')), isFalse);
    expect(isTooManyAttempts(Exception('too_many_attempts')), isFalse);
  });
}
