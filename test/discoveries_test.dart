import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/discoveries.dart';
import 'package:nearher/handbook.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/main.dart';

void main() {
  final today = civil(DateTime.now());
  // Intervals are listed from newest to oldest; the newest period ends today.
  Journal history(List<int> intervals) {
    final j = Journal()..partner = false;
    var start = today.subtract(const Duration(days: 4));
    for (final gap in [0, ...intervals]) {
      start = start.subtract(Duration(days: gap));
      for (int i = 0; i < 5; i++) {
        j.days.add(iso(start.add(Duration(days: i))));
      }
    }
    return j;
  }

  Map<String, bool> state(Journal j) => {
    for (final d in discoveries(j, j.rhythm(today))) d.name: d.open,
  };

  test('Progress is cumulative and matches what each screen needs', () {
    expect(state(Journal()).values, everyElement(isFalse));
    final one = history([]);
    expect(state(one)['День цикла и фаза'], isTrue);
    expect(state(one)['Прогноз по вашей истории'], isFalse);
    expect(one.rhythm(today).next, isNotNull, reason: 'fallback forecast');

    final two = history([28, 29]);
    expect(state(two)['Насколько меняются даты'], isTrue);
    expect(state(two)['Расчётное фертильное окно'], isTrue);
    expect(state(two)['Оценка ритма'], isFalse);
    expect(two.rhythm(today).typical, isNull);

    final three = history([28, 29, 28]);
    expect(state(three)['Оценка ритма'], isTrue);
    expect(three.rhythm(today).typical, isNotNull);
    expect(state(three)['Сравнение самочувствия'], isFalse);
    for (int i = 0; i < 7; i++) {
      three.record(iso(today.subtract(Duration(days: i * 9))), {'mood': 3});
    }
    // Records far apart count the same: no streak is required.
    expect(state(three).values, everyElement(isTrue));
  });

  test('Wording: Russian plurals, no intimate item under a neutral title', () {
    expect(plural(1, ('цикл', 'цикла', 'циклов')), 'цикл');
    expect(plural(3, ('цикл', 'цикла', 'циклов')), 'цикла');
    expect(plural(11, ('цикл', 'цикла', 'циклов')), 'циклов');
    expect(plural(21, ('цикл', 'цикла', 'циклов')), 'цикл');
    final next = discoveries(
      history([28]),
      history([28]).rhythm(today),
    ).firstWhere((d) => !d.open);
    expect(next.name, 'Насколько меняются даты');
    expect(next.remaining, 'Ещё 1 завершённый цикл');
    final hidden = history([28])..discreet = true;
    expect(state(hidden).keys, isNot(contains('Расчётное фертильное окно')));
    for (final d in discoveries(Journal(), Journal().rhythm(today))) {
      for (final word in ['серия', 'подряд', 'очк', 'потеря', 'штраф']) {
        expect('${d.name} ${d.benefit}'.toLowerCase(), isNot(contains(word)));
      }
    }
  });

  testWidgets('Today hint leads to the card; the card opens its help topic', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final j = history([28]);
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    final hint = find.byKey(const ValueKey('discovery-hint'));
    await t.ensureVisible(hint);
    expect(find.text('Дальше: Насколько меняются даты'), findsOneWidget);
    await t.tap(hint);
    await t.pumpAndSettle();
    expect(find.byType(DiscoveryCard), findsOneWidget);
    expect(find.textContaining('Открыто 2 из 6'), findsOneWidget);
    expect(find.textContaining('сейчас 1 из 2'), findsOneWidget);
    await t.tap(find.text('Все открытия'));
    await t.pumpAndSettle();
    expect(find.text('Оценка ритма'), findsOneWidget);
    await t.ensureVisible(find.byTooltip('Справка: Открытия'));
    await t.tap(find.byTooltip('Справка: Открытия'));
    await t.pumpAndSettle();
    expect(find.byType(Handbook), findsOneWidget);
    expect(find.textContaining('пропуски ничего не отнимают'), findsOneWidget);
  });

  testWidgets('Wide window uses a side rail, narrow keeps the bottom bar', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(900, 600);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final j = history([28, 29, 28]);
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await t.tap(find.text('Анализ'));
    await t.pumpAndSettle();
    expect(
      t.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      2,
    );
    expect(find.byType(DiscoveryCard), findsOneWidget);
    t.view.physicalSize = const Size(360, 780);
    await t.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    expect(
      t.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    // Short landscape: every destination stays reachable by scrolling.
    t.view.physicalSize = const Size(740, 300);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Пара'));
    await t.tap(find.text('Пара'));
    await t.pumpAndSettle();
    expect(
      t.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex,
      3,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('Handbook lists what is new and finds it by search', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(const MaterialApp(home: Handbook(HelpSection.news)));
    expect(find.text('Версия 0.34'), findsOneWidget);
    expect(find.textContaining('Экран восстановления'), findsOneWidget);
    expect(find.text('Версия 0.33'), findsOneWidget);
    expect(find.text('Версия 0.32'), findsOneWidget);
    expect(find.text('Версия 0.31'), findsOneWidget);
    expect(find.text('Версия 0.30'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'открытия');
    await t.pumpAndSettle();
    expect(find.text('Открытия'), findsOneWidget);
  });
}
