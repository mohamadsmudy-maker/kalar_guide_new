import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalar_guide_new/screens/lost_found/lost_found_screen.dart';
import 'package:kalar_guide_new/screens/lost_found/lost_item_editor.dart';
import 'package:kalar_guide_new/services/lost_found_service.dart';

void main() {
  final items = [
    LostItem(id: 1, kind: 'lost', category: 'wallet', title: 'جزدانی ڕەش', createdAt: DateTime(2026, 11, 20)),
    LostItem(id: 2, kind: 'found', category: 'documents', title: 'ناسنامە', createdAt: DateTime(2026, 11, 21)),
  ];

  testWidgets('citizens see items by kind and cannot add', (t) async {
    await t.pumpWidget(MaterialApp(
      home: LostFoundScreen(loader: () async => items, canManage: () async => false),
    ));
    await t.pumpAndSettle();
    expect(find.text('جزدانی ڕەش'), findsOneWidget);
    expect(find.text('ناسنامە'), findsNothing);
    expect(find.byKey(const ValueKey('lost-add')), findsNothing);
    await t.tap(find.text('دۆزراوە').first);
    await t.pumpAndSettle();
    expect(find.text('ناسنامە'), findsOneWidget);
  });

  testWidgets('the section editor gets the add button', (t) async {
    await t.pumpWidget(MaterialApp(
      home: LostFoundScreen(loader: () async => items, canManage: () async => true),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('lost-add')), findsOneWidget);
  });

  testWidgets('editor saves an item with the default phone', (t) async {
    LostItem? saved;
    t.view.physicalSize = const Size(1000, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: LostItemEditor(
        initialKind: 'found',
        defaultPhone: '07501112222',
        saver: (i) async => saved = i,
      ),
    ));
    await t.enterText(find.byKey(const ValueKey('lost-title')), 'کلیلی ئۆتۆمبێل');
    await t.tap(find.byKey(const ValueKey('lost-save')));
    await t.pumpAndSettle();
    expect(saved?.title, 'کلیلی ئۆتۆمبێل');
    expect(saved?.kind, 'found');
    expect(saved?.contactPhone, '07501112222');
    expect(saved?.toRow()['status'], 'open');
  });
}
