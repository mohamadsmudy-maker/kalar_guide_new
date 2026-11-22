// test/screens/attendance_dialogs_test.dart
//
// فۆرمی کرێکار و دیالۆگی ئیزافی/لێبڕین بێ هەڵەی ڕووکار دەکرێنەوە.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/screens/attendance/attendance_widgets.dart';
import 'package:kalar_guide_new/services/attendance_service.dart';

const _shifts = [
  AttShift(key: 'morning', name: 'شەفتی بەیانیان', deadline: '05:30'),
  AttShift(key: 'evening', name: 'شەفتی ئێواران'),
];

Future<BuildContext> _host(WidgetTester tester) async {
  late BuildContext ctx;
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
    ctx = c;
    return const SizedBox();
  }))));
  return ctx;
}

void main() {
  testWidgets('admin worker form returns both shifts with salaries', (tester) async {
    final ctx = await _host(tester);
    final result = showWorkerForm(ctx, title: 'کرێکاری نوێ', shifts: _shifts, withSalary: true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField).first, 'ئەحمەد محەمەد');
    await tester.tap(find.text('شەفتی ئێواران'));
    await tester.pumpAndSettle();
    final salaries = find.widgetWithText(TextField, 'مووچەی مانگانەی شەفتی بەیانیان (دینار)');
    await tester.enterText(salaries, '300000');
    await tester.enterText(find.widgetWithText(TextField, 'مووچەی مانگانەی شەفتی ئێواران (دینار)'), '150000');
    await tester.tap(find.text('پاشەکەوت'));
    await tester.pumpAndSettle();

    final f = await result;
    expect(f!.name, 'ئەحمەد محەمەد');
    expect([for (final s in f.shifts) '${s.shift}:${s.salary}'], ['morning:300000', 'evening:150000']);
  });

  testWidgets('supervisor form hides salaries', (tester) async {
    final ctx = await _host(tester);
    showWorkerForm(ctx, title: 'داوای زیادکردنی کرێکار', shifts: _shifts);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('مووچە'), findsNothing);
  });

  testWidgets('overtime / deduction dialog opens', (tester) async {
    final ctx = await _host(tester);
    showAdjustmentDialog(ctx, workerId: 1, workerName: 'کەریم', kind: 'overtime', shifts: _shifts, shift: 'morning');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('کەریم'), findsOneWidget);
    await tester.tap(find.text('لێبڕین'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
