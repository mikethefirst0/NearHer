import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/main.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/today.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/planner_ui.dart';
import 'package:nearher/pair.dart';

void main() {
  testWidgets(
    'Elapsed time advances on partner home and tea suggestion is actionable',
    (t) async {
      final now = DateTime.now();
      final j = Journal()
        ..partner = true
        ..received = Snapshot.make(
          Rhythm([], civil(now)),
          null,
          {'careChecklist'},
          now,
          requests: ['warm_tea'],
        );
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      expect(find.textContaining('заварю чай'), findsOneWidget);
      j.received = Snapshot.make(
        Rhythm([], civil(now)),
        null,
        {'careChecklist'},
        now.subtract(const Duration(minutes: 4)),
        requests: ['warm_tea'],
      );
      await t.pump(const Duration(minutes: 1));
      expect(find.textContaining('мин назад'), findsOneWidget);
    },
  );
  final day = civil(DateTime.now());
  Future<void> show(WidgetTester t, Journal j) async {
    await t.pumpWidget(NearHerApp(j, (_) async {}, key: UniqueKey()));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Finder key(String s) => find.byKey(ValueKey(s));
  testWidgets(
    'Owner quick entry opens today without recording and respects discreet mode',
    (t) async {
      final j = Journal()..partner = false;
      await show(t, j);
      expect(find.text('Мой ритм'), findsOneWidget);
      await tap(t, find.byTooltip('Быстрая запись за сегодня'));
      final entry = t.widget<EntryPage>(find.byType(EntryPage));
      expect(entry.day, day);
      expect(entry.quick, isTrue);
      expect(j.entries, isEmpty);
      j.discreet = true;
      await show(t, j);
      expect(find.text('Мой ритм'), findsNothing);
      expect(find.byTooltip('Быстрая запись за сегодня'), findsNothing);
    },
  );
  testWidgets(
    'Hide current tab, preserve dates, and reach connection controls without enabling sharing',
    (t) async {
      final j = Journal()..partner = false;
      j.dates['Встреча'] = iso(day);
      final legacy = j.json()..remove('showPairTab');
      expect(Journal.read(jsonEncode(legacy)).showPairTab, isTrue);
      await show(t, j);
      await tap(t, find.text('Пара'));
      await tap(t, find.byTooltip('Настройки'));
      await tap(t, key('filter-Связь'));
      await tap(t, key('pair-tab-toggle'));
      await tap(t, find.byTooltip('Выйти из настроек'));
      expect(find.text('Пара'), findsNothing);
      expect(find.byType(Today), findsOneWidget);
      expect(Journal.read(jsonEncode(j.json())).showPairTab, isFalse);
      await tap(t, find.byType(StatusPrivacy));
      expect(key('group-Связь'), findsOneWidget);
      expect(key('group-Цикл'), findsNothing);
      await tap(t, find.byTooltip('Выйти из настроек'));
      await tap(t, find.text('Встреча'));
      expect(find.byType(DateBook), findsOneWidget);
      expect(j.received, isNull);
      expect(j.dates['Встреча'], iso(day));
      await tap(t, find.byTooltip('Настройки'));
      await tap(t, key('filter-Связь'));
      await tap(t, key('pair-tab-toggle'));
      await tap(t, find.byTooltip('Выйти из настроек'));
      expect(find.text('Пара'), findsOneWidget);
    },
  );
  testWidgets(
    'Partner does not see personal controls or old requests as current',
    (t) async {
      final j = Journal()
        ..partner = true
        ..showPairTab = false;
      j.received = Snapshot.make(
        Rhythm([], day),
        null,
        {'careChecklist'},
        DateTime.now().subtract(const Duration(days: 2)),
        requests: ['walk'],
      );
      await show(t, j);
      expect(find.text('Поддержка'), findsOneWidget);
      expect(find.byType(PartnerView), findsOneWidget);
      expect(find.text('Пожелания на дату сводки'), findsOneWidget);
      expect(find.text('Что сейчас поможет'), findsNothing);
      expect(find.byTooltip('Быстрая запись за сегодня'), findsNothing);
      j.discreet = true;
      await show(t, j);
      expect(find.text('Поддержка'), findsNothing);
      expect(find.text('Мой день'), findsOneWidget);
    },
  );
  testWidgets('Paused and excluded estimates do not display a countdown', (
    t,
  ) async {
    final j = Journal()
      ..partner = false
      ..days.add(iso(day));
    await show(t, j);
    expect(find.text('Через 28 дней'), findsOneWidget);
    j.paused = true;
    await show(t, j);
    expect(find.text('Прогноз на паузе'), findsOneWidget);
    j.paused = false;
    j.excluded.add(iso(day));
    await show(t, j);
    expect(find.text('Цикл исключён из расчёта'), findsOneWidget);
    expect(find.text('Через 28 дней'), findsNothing);
  });
}
