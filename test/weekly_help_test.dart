import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/calendar.dart';
import 'package:nearher/day_signals.dart';
import 'package:nearher/handbook.dart';
import 'package:nearher/journal.dart';

void main() {
  test('Help covers each category and search spans controls', () {
    expect(instructions.keys, containsAll(HelpSection.values));
    for (final key in HelpSection.values) {
      expect(searchTips(key, '').length, greaterThanOrEqualTo(3));
    }
    expect(searchTips(HelpSection.home, 'КОД восстановления'), isNotEmpty);
    expect(searchTips(null, 'увидит партнер'), isNotEmpty);
  });
  testWidgets(
    'Handbook opens current topic; filter across sections and clear',
    (t) async {
      await t.pumpWidget(const MaterialApp(home: Handbook(HelpSection.home)));
      await t.pumpAndSettle();
      expect(find.text('Как листать неделю'), findsOneWidget);
      await t.tap(find.text('Шифрование'));
      await t.pumpAndSettle();
      expect(find.textContaining('изначально без шифрования'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'набор полей');
      await t.pumpAndSettle();
      expect(find.text('Связать телефоны'), findsOneWidget);
      await t.tap(find.byTooltip('Очистить запрос'));
      await t.pumpAndSettle();
      expect(find.text('Что зашифровано'), findsOneWidget);
    },
  );
  for (final night in [false, true]) {
    testWidgets(
      'Week swipe through New Year, monthly palette and plan, dark=$night',
      (t) async {
        final now = DateTime.utc(2026, 12, 25);
        final j = Journal()
          ..autoLengths = false
          ..fallback = 28
          ..reduceMotion = night;
        j.days.add('2026-12-04');
        DateTime? plan;
        Widget calendar(bool month) => MaterialApp(
          theme: night ? ThemeData.dark() : ThemeData.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Calendar(
                now,
                j,
                (_) => fail('Swipe wrote a date'),
                key: ValueKey(month),
                month: month,
                focus: month ? DateTime.utc(2027, 1) : null,
                onPlan: (d) => plan = d,
              ),
            ),
          ),
        );
        final target = find.byKey(const ValueKey('date-2027-01-01'));
        Color? color() => t
            .widgetList<Container>(
              find.descendant(of: target, matching: find.byType(Container)),
            )
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .first
            .color;
        await t.pumpWidget(calendar(false));
        await t.timedDrag(
          find.text('Эта неделя'),
          const Offset(105, 0),
          const Duration(milliseconds: 750),
        );
        await t.pumpAndSettle();
        expect(target, findsOneWidget);
        expect(color(), DayShade.forecast.fill(night));
        await t.tap(target);
        expect(plan, DateTime.utc(2027));
        await t.drag(target, const Offset(-105, 0));
        await t.pumpAndSettle();
        expect(find.text('Эта неделя'), findsOneWidget);
        await t.tap(find.byTooltip('Вперёд'));
        await t.pumpAndSettle();
        final weekColor = color();
        await t.tap(find.text('К сегодняшней дате'));
        await t.pumpAndSettle();
        expect(find.text('Эта неделя'), findsOneWidget);
        await t.pumpWidget(calendar(true));
        await t.pumpAndSettle();
        expect(color(), weekColor);
        expect(j.days, {'2026-12-04'});
      },
    );
  }
}
