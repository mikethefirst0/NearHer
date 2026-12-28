import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/habits.dart';
import 'package:nearher/handbook.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/lang.dart' as lang show Text;
import 'package:nearher/main.dart';
import 'package:nearher/style.dart';

Set<String> leftovers(WidgetTester t) => {
  for (final w in t.widgetList<RichText>(find.byType(RichText)))
    if (untranslated(w.text.toPlainText())) w.text.toPlainText(),
  for (final w in t.widgetList<Tooltip>(find.byType(Tooltip)))
    if (untranslated(w.message ?? '')) w.message!,
}..remove('Русский');

void main() {
  final today = civil(DateTime.now());
  tearDown(() {
    systemLanguage = () => 'ru';
    english = false;
  });

  test('Language follows the system unless chosen explicitly', () {
    systemLanguage = () => 'ru';
    expect(resolveEnglish('system'), isFalse);
    expect(resolveEnglish('en'), isTrue);
    systemLanguage = () => 'de';
    expect(resolveEnglish('system'), isTrue);
    expect(resolveEnglish('ru'), isFalse);
    final j = Journal()..language = 'en';
    expect(Journal.read(jsonEncode(j.json())).language, 'en');
    expect(Journal.read(jsonEncode(Journal().json())).language, 'system');
  });

  test('Composite texts, dates and plurals read naturally in English', () {
    english = true;
    expect(tr('Сегодня'), 'Today');
    expect(tr('Прогноз месячных · 10 января'), 'Period forecast · 10 January');
    expect(tr('1 января 2027 · Через 7 дней'), '1 January 2027 · In 7 days');
    expect(tr('Боль 1/5   ·   Настроение 4/5'), 'Pain 1/5   ·   Mood 4/5');
    expect(tr('«Можно тебя обнять?»'), '“May I hug you?”');
    expect(tr('28 дек–3 янв 2027'), '28 Dec–3 Jan 2027');
    expect(displayDay('2026-03-02'), '2 Mar 2026');
    expect(pretty(DateTime.utc(2026, 3, 2)), '2 March');
    // Personal text that is not in the dictionary is never touched.
    expect(tr('Заметка: мама приедет'), 'Заметка: мама приедет');
    english = false;
    expect(tr('Сегодня'), 'Сегодня');
    expect(displayDay('2026-03-02'), '02.03.2026');
  });

  test('Every handbook topic and section has an English version', () {
    english = true;
    final missing = <String>[
      for (final e in instructions.entries) ...[
        if (untranslated(tr(e.key.label))) e.key.label,
        for (final tip in e.value) ...[
          if (untranslated(tr(tip.$1))) tip.$1,
          if (untranslated(tr(tip.$2).replaceAll('Русский', ''))) tip.$2,
        ],
      ],
    ];
    expect(missing, isEmpty);
    expect(searchTips(null, 'reminder'), isNotEmpty);
    expect(searchTips(null, 'quick settings tile'), isNotEmpty);
  });

  testWidgets('English system language shows the main screens in English', (
    t,
  ) async {
    systemLanguage = () => 'en';
    final j = Journal()
      ..example(today)
      ..partner = false;
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    expect(find.text('Today'), findsWidgets);
    final left = <String>{...leftovers(t)};
    for (final tab in ['Calendar', 'Analysis', 'Pair']) {
      await t.tap(find.text(tab).last);
      await t.pumpAndSettle();
      left.addAll(leftovers(t));
    }
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    left.addAll(leftovers(t));
    expect(left, isEmpty);
  });

  testWidgets('Language switches in settings without leaving the screen', (
    t,
  ) async {
    final j = Journal()
      ..example(today)
      ..partner = false;
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Настройки'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Вид'));
    await t.pumpAndSettle();
    await t.tap(find.text('Вид'));
    await t.pumpAndSettle();
    final en = find.byKey(const ValueKey('language-en'));
    await t.ensureVisible(en);
    await t.pumpAndSettle();
    await t.tap(en);
    await t.pumpAndSettle();
    expect(j.language, 'en');
    expect(english, isTrue);
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('Appearance'), findsWidgets);
    expect(find.text('Язык'), findsNothing);
    expect(leftovers(t), isEmpty);
    await t.tap(find.byKey(const ValueKey('language-ru')));
    await t.pumpAndSettle();
    expect(j.language, 'ru');
    expect(find.text('Язык'), findsOneWidget);
    expect(find.text('Language'), findsNothing);
    await t.tap(find.byKey(const ValueKey('language-system')));
    await t.pumpAndSettle();
    expect(english, isFalse);
  });
  testWidgets('First launch, partner role and the handbook are in English', (
    t,
  ) async {
    systemLanguage = () => 'en';
    await t.pumpWidget(NearHerApp(Journal(), (_) async {}));
    await t.pumpAndSettle();
    expect(find.text('How would you like to start?'), findsOneWidget);
    expect(leftovers(t), isEmpty);

    final partner = Journal()
      ..example(today)
      ..partner = true;
    await t.pumpWidget(
      NearHerApp(partner, (_) async {}, key: const ValueKey('partner')),
    );
    await t.pumpAndSettle();
    final left = <String>{...leftovers(t)};
    await t.tap(find.text('Care').last);
    await t.pumpAndSettle();
    left.addAll(leftovers(t));
    expect(left, isEmpty);

    for (final section in HelpSection.values) {
      await t.pumpWidget(
        MaterialApp(home: Handbook(section, key: ValueKey(section))),
      );
      await t.pumpAndSettle();
      expect(leftovers(t), isEmpty, reason: section.name);
    }
  });
  testWidgets('What the user typed is never translated', (t) async {
    english = true;
    expect(own('Выпить воды', Journal.defaultRoutines), 'Drink some water');
    expect(own('Сон', Journal.defaultRoutines), 'Сон');
    final j = Journal()..partner = false;
    expect(j.saveRoutine('Сон'), isTrue);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              const lang.Text('Сон'),
              const Plain('Стресс'),
              Habits(j, today, (edit) => edit()),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Сон'), findsOneWidget);
    expect(find.text('Стресс'), findsOneWidget);
    expect(find.text('Drink some water'), findsOneWidget);
    expect(find.text('Выпить воды'), findsNothing);
  });
}
