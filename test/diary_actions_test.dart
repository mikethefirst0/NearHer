import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/journal.dart';

void main() {
  final day = DateTime.utc(2026, 12, 25);
  const key = '2026-12-25';
  Future<void> open(WidgetTester t, Journal j) async {
    t.view.physicalSize = const Size(390, 1150);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => editDay(ctx, j, day, (f) => f()),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Finder k(String id) => find.byKey(ValueKey(id));
  testWidgets(
    'Quick entry respects enabled fields, retains other values and counts zero sleep',
    (t) async {
      final j = Journal()
        ..disabledFields.add('pain')
        ..record(key, {'pain': 2, 'sleepMinutes': 0, 'note': 'sample'});
      await t.pumpWidget(
        MaterialApp(home: Scaffold(body: DiaryLink(j, day, (f) => f()))),
      );
      expect(find.textContaining('Боль 2'), findsNothing);
      await tap(t, find.byTooltip('Быстрый ввод'));
      expect(find.text('Заполнено: 2 из 11'), findsOneWidget);
      expect(find.text('В полной форме также заполнено: 2'), findsOneWidget);
      expect(k('pain1'), findsNothing);
      expect(k('temperature'), findsOneWidget);
      expect(find.text('ПМС'), findsNothing);
      await tap(t, k('mood4'));
      await t.enterText(k('temperature'), '41');
      await t.pumpAndSettle();
      expect(find.text('Заполнено: 3 из 11'), findsOneWidget);
      await t.enterText(k('temperature'), '36,5');
      await t.pumpAndSettle();
      await tap(t, k('diary-mode'));
      expect(find.text('Заполнено: 4 из 11'), findsOneWidget);
      await tap(t, k('diary-mode'));
      await tap(t, find.text('Сохранить запись'));
      expect(j.entries[key], {
        'pain': 2,
        'sleepMinutes': 0,
        'note': 'sample',
        'mood': 4,
        'temperature': 36.5,
      });
    },
  );
  testWidgets('Preset changes count without losing hidden values', (t) async {
    final j = Journal()..record(key, {'temperature': 36.4, 'pain': 1});
    await open(t, j);
    await tap(t, find.byTooltip('Поля дневника'));
    await tap(t, find.text('Основное'));
    await tap(t, find.text('Применить'));
    expect(find.text('Заполнено: 1 из 3'), findsOneWidget);
    expect(k('diary-mode'), findsNothing);
    await tap(t, k('pain1'));
    expect(find.text('Заполнено: 0 из 3'), findsOneWidget);
    await tap(t, find.text('Сохранить запись'));
    expect(j.entries[key], {'temperature': 36.4});
    expect(j.disabledFields.length, 9);
  });
  testWidgets('Temperature steps use centesimal units and respect bounds', (
    t,
  ) async {
    final j = Journal();
    await open(t, j);
    expect(k('temp1'), findsNothing);
    await t.enterText(k('temperature'), '36,70');
    await t.pumpAndSettle();
    await tap(t, k('temp1'));
    await tap(t, k('temp-10'));
    expect(t.widget<TextField>(k('temperature')).controller!.text, '36,61');
    for (final s in ['35,02', '39,99']) {
      await t.enterText(k('temperature'), s);
      await t.pumpAndSettle();
      final step = s == '35,02' ? -10 : 10;
      await tap(t, k('temp$step'));
      expect(t.widget<OutlinedButton>(k('temp$step')).onPressed, isNull);
    }
    await tap(t, find.text('Сохранить запись'));
    expect(j.entries[key]!['temperature'], 40);
  });
  for (final save in [true, false]) {
    testWidgets('Hidden data remains intact, save=$save', (t) async {
      final j = Journal()..record(key, {'note': 'sample', 'pain': 2});
      await open(t, j);
      await tap(t, k('pain2'));
      await tap(t, find.byTooltip('Поля дневника'));
      await tap(t, k('field-note'));
      await tap(t, find.text('Применить'));
      expect(j.disabledFields, isEmpty);
      if (save) {
        await tap(t, find.text('Сохранить запись'));
      } else {
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        await tap(t, find.text('Выйти'));
      }
      expect(j.entries[key]!['note'], 'sample');
      expect(j.disabledFields.contains('note'), save);
      expect(j.entries[key]!['pain'], save ? null : 2);
    });
  }
  testWidgets('At least one field remains available', (t) async {
    final j = Journal()
      ..disabledFields.addAll(labels.keys.where((e) => e != 'pain'));
    await open(t, j);
    await tap(t, find.byTooltip('Поля дневника'));
    expect(t.widget<FilterChip>(k('field-pain')).onSelected, isNull);
  });
  testWidgets('Clear does not fabricate a measurement', (t) async {
    final j = Journal()..record(key, {'temperature': 36.7, 'mood': 4});
    await open(t, j);
    await tap(t, find.byTooltip('Очистить температуру'));
    expect(k('temp1'), findsNothing);
    await tap(t, find.text('Сохранить запись'));
    expect(j.entries[key], {'mood': 4});
  });
}
