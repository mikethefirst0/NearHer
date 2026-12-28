import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/calendar.dart';
import 'package:nearher/care.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/main.dart';

void main() {
  testWidgets('Small screen, enlarged type, swipe through New Year', (t) async {
    t.view.physicalSize = const Size(320, 680);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final jan = DateTime.utc(2026, 1, 5);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: const MediaQueryData(
            textScaler: TextScaler.linear(1.6),
            disableAnimations: true,
          ),
          child: PeriodEditor(Journal(), jan, jan),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Диапазон'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('date-2026-01-03')));
    await t.pumpAndSettle();
    await t.fling(find.text('Январь 2026'), const Offset(180, 0), 800);
    await t.pumpAndSettle();
    expect(find.text('Декабрь 2025'), findsOneWidget);
    final target = find.byKey(const ValueKey('date-2025-12-30'));
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
    expect(find.textContaining('Добавится: 5'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  final day = DateTime.utc(2024, 3, 4);
  test('Reverse range crosses month and leap day without mutating history', () {
    final source = {'2024-02-29', '2023-11-01'};
    final d = PeriodDraft(source, day)
      ..mode(true)
      ..tap(day)
      ..tap(DateTime.utc(2024, 2, 28));
    expect(d.added.length, 5);
    expect(d.days, contains('2024-03-01'));
    expect(d.removed, isEmpty);
    expect(source.length, 2);
    d.mode(false);
    d.tap(DateTime.utc(2024, 2, 29));
    expect(d.removed, {'2024-02-29'});
  });
  test('Long ranges clip at 14; preset stops at today; future ignored', () {
    final d = PeriodDraft({}, day)
      ..mode(true)
      ..tap(DateTime.utc(2024, 2, 1))
      ..tap(day);
    expect(d.added.length, 14);
    expect(d.capped, true);
    d.fill(DateTime.utc(2024, 3, 3), 5);
    expect(d.added.length, 16);
    d.tap(DateTime.utc(2024, 3, 5));
    expect(d.start, isNull);
    expect(d.days, isNot(contains('2024-03-05')));
  });
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('Batch cancel, one save, one undo', (t) async {
    final j = Journal()..partner = false;
    int writes = 0;
    await t.pumpWidget(
      NearHerApp(j, (_) async {
        writes++;
      }),
    );
    await t.pumpAndSettle();
    final today = iso(DateTime.now());
    for (final save in [false, true]) {
      await tap(t, find.byTooltip('Выбрать несколько дат'));
      await tap(t, find.byKey(ValueKey('date-$today')));
      expect(j.days, isEmpty);
      await tap(
        t,
        save ? find.text('Сохранить даты') : find.byTooltip('Отмена'),
      );
      expect(writes, save ? 1 : 0);
    }
    expect(j.days, {today});
    await tap(t, find.text('Отменить'));
    expect(j.days, isEmpty);
    expect(writes, 2);
  });
  testWidgets('Calendar shortcut, diary long press does not toggle a mark', (
    t,
  ) async {
    final j = Journal()..partner = false;
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Открыть полный календарь'));
    final cell = find.byKey(ValueKey('date-${iso(DateTime.now())}'));
    await t.ensureVisible(cell);
    await t.longPress(cell);
    await t.pumpAndSettle();
    expect(find.byType(EntryPage), findsOneWidget);
    expect(j.days, isEmpty);
  });
  testWidgets('Range anchor and quick duration respect configured length', (
    t,
  ) async {
    final j = Journal()..periodHint = 3;
    await t.pumpWidget(MaterialApp(home: PeriodEditor(j, day, day)));
    await tap(t, find.text('Диапазон'));
    await tap(t, find.byKey(const ValueKey('date-2024-03-01')));
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tap(t, find.textContaining('Отметить 3 дн.'));
    expect(find.textContaining('Добавится: 3'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Сбросить изменения'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, find.text('Сбросить изменения'));
    expect(find.textContaining('Добавится: 0'), findsOneWidget);
    expect(j.days, isEmpty);
  });
  testWidgets('Phase guide is browsable when paused and discreet', (t) async {
    final j = Journal()
      ..partner = false
      ..paused = true
      ..discreet = true;
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await tap(t, find.byKey(const ValueKey('phase-guide')));
    await tap(t, find.text('Возможная овуляция'));
    expect(find.textContaining('расчётное окно'), findsOneWidget);
    expect(find.text('Близость и комфорт'), findsNothing);
    expect(j.paused, true);
  });
  testWidgets('Partner can undo, resume, cancel reset and reset only care', (
    t,
  ) async {
    final j = Journal()
      ..partner = true
      ..chapters.add('0')
      ..days.add('2024-02-02');
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await tap(t, find.text('Забота'));
    expect(find.text(quiz[1].$1), findsOneWidget);
    await tap(t, find.text(practices.first));
    expect(j.practice.length, 1);
    await tap(t, find.text(practices.first));
    expect(j.practice, isEmpty);
    await t.scrollUntilVisible(
      find.text('Начать путь заново'),
      210,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, find.text('Начать путь заново'));
    await tap(t, find.text('Оставить как есть'));
    expect(j.chapters, {'0'});
    await tap(t, find.text('Начать путь заново'));
    await tap(t, find.text('Сбросить путь'));
    expect(j.chapters, isEmpty);
    expect(j.days, {'2024-02-02'});
  });
}
