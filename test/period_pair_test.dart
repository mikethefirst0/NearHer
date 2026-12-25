import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/trends.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/diary.dart';

void main() {
  final end = DateTime.utc(2024, 3, 2);
  String key(int n) => iso(end.subtract(Duration(days: n)));
  for (final span in [7, 30, 90]) {
    test('Adjacent windows: $span days, no overlap or future dates', () {
      final j = Journal();
      for (final i in [-1, 0, span - 1, span, 2 * span - 1, 2 * span]) {
        j.record(key(i), {'pain': 4});
      }
      j.record(key(2), {'note': 'test'});
      j.record(key(3), {'mood': 2});
      final p = PeriodPair(j, end, span);
      expect(p.now.days, 4);
      expect(p.now.painRecords, 2);
      expect(p.now.moodRecords, 1);
      expect(p.before.moodRecords, 0);
      expect(p.now.painDays.map(iso), [key(span - 1), key(0)]);
      expect(p.before.painDays.map(iso), [key(2 * span - 1), key(span)]);
      expect(p.comparable(span, span ~/ 2 - 1), false);
      expect(p.comparable(p.minimum, p.minimum), true);
    });
  }
  test('Year boundary', () {
    expect(
      PeriodPair(Journal(), DateTime.utc(2026, 1, 2), 7).range(0),
      '27.12.2025 – 2.01.2026',
    );
  });
  testWidgets('Sparse rows do not show rates, recorded days open diary', (
    tester,
  ) async {
    final j = Journal();
    for (var i = 0; i < 14; i++) {
      j.record(key(i), {'pain': i == 0 ? 5 : 1, if (i == 1) 'mood': 1});
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (_, update) => Trends(j, end, change: update),
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('%'), findsNothing);
    await tester.tap(find.text('7 дней'));
    await tester.pumpAndSettle();
    expect(find.textContaining('14%'), findsOneWidget);
    expect(find.textContaining('Нет отметок'), findsOneWidget);
    await tester.tap(find.textContaining('Дни с такими оценками').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('02.03.2024'));
    await tester.pumpAndSettle();
    expect(tester.widget<EntryPage>(find.byType(EntryPage)).day, end);
    await tester.tap(find.byKey(const ValueKey('pain2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сохранить запись'));
    await tester.pumpAndSettle();
    expect(j.entries[key(0)]!['pain'], 2);
    expect(find.text('02.03.2024'), findsNothing);
    expect(find.textContaining('14%'), findsNothing);
  });
  testWidgets('Narrow screen, large type, motion off', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final j = Journal();
    for (var i = 0; i < 180; i++) {
      j.record(key(i), {'pain': 4, 'mood': 1});
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(
              textScaler: TextScaler.linear(1.6),
              disableAnimations: true,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Trends(j, end),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('90 дней'));
    await tester.pumpAndSettle();
    expect(find.textContaining('100%'), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });
}
