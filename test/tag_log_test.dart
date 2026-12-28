import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/diary.dart' show EntryPage, tagChoices;
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/main.dart';
import 'package:nearher/tag_log.dart';
import 'package:nearher/tag_log_ui.dart';

final today = DateTime.utc(2026, 12, 27);

void addPeriod(Journal j, DateTime start, {int days = 5}) {
  for (var i = 0; i < days; i++) {
    j.days.add(iso(start.add(Duration(days: i))));
  }
}

Journal tagJournal() {
  final j = Journal()..partner = false;
  addPeriod(j, DateTime.utc(2026, 11, 2));
  addPeriod(j, DateTime.utc(2026, 11, 30));
  addPeriod(j, DateTime.utc(2026, 12, 21));
  j.entries['2026-12-21'] = {
    'mood': 3,
    'sleepMinutes': 420,
    'tags': ['Alpha', 'Beta'],
  };
  j.entries['2026-12-22'] = {
    'tags': ['alpha'],
  };
  j.entries['2026-12-23'] = {
    'tags': ['beta', 'Gamma'],
  };
  j.entries['2026-12-24'] = {
    'tags': ['ALPHA'],
  };
  j.entries['2026-11-10'] = {
    'tags': ['Alpha'],
  };
  j.entries['2026-08-01'] = {
    'tags': ['Old'],
  };
  return j;
}

Future<void> reveal(
  WidgetTester t,
  Finder finder, {
  double delta = 240,
  int maxScrolls = 60,
}) async {
  await t.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
    maxScrolls: maxScrolls,
  );
  await t.pumpAndSettle();
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
}

Future<void> scrollToTop(WidgetTester t) async {
  final scroll = find.byKey(const ValueKey('tags-scroll'));
  await t.dragUntilVisible(
    find.byKey(const ValueKey('tags-span-all')),
    scroll,
    const Offset(0, 400),
  );
  await t.pumpAndSettle();
}

void expectNoCyrillic(WidgetTester t) {
  final cyrillic = RegExp('[А-Яа-яЁё]');
  for (final w in t.widgetList<RichText>(find.byType(RichText))) {
    final s = w.text.toPlainText();
    expect(cyrillic.hasMatch(s), isFalse, reason: 'Untranslated text: $s');
  }
  for (final w in t.widgetList<Tooltip>(find.byType(Tooltip))) {
    final s = w.message ?? '';
    expect(cyrillic.hasMatch(s), isFalse, reason: 'Untranslated tooltip: $s');
  }
}

Map<String, dynamic>? _pushed;

Future<void> openEntry(
  WidgetTester t,
  Map<String, dynamic> original, {
  List<String> suggestions = const [],
}) async {
  _pushed = null;
  await t.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                _pushed = await Navigator.push<Map<String, dynamic>>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        EntryPage(today, original, suggestions: suggestions),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
  expect(find.byType(EntryPage), findsOneWidget);
}

void main() {
  tearDown(() => english = false);

  group('TagInsights', () {
    test('groups spellings without case and sorts by frequency', () {
      final insights = TagInsights(tagJournal(), today);
      expect(insights.today, today);
      expect(insights.span, isNull);
      expect(insights.empty, isFalse);
      expect(insights.tags.map((tag) => tag.label).toList(), [
        'Alpha',
        'beta',
        'Gamma',
        'Old',
      ]);
      final alpha = insights.tags.first;
      expect(alpha.count, 4);
      expect(alpha.first, DateTime.utc(2026, 11, 10));
      expect(alpha.last, DateTime.utc(2026, 12, 24));
      expect(alpha.days, [
        DateTime.utc(2026, 11, 10),
        DateTime.utc(2026, 12, 21),
        DateTime.utc(2026, 12, 22),
        DateTime.utc(2026, 12, 24),
      ]);
      expect(insights.tags[1].label, 'beta');
      expect(insights.tags[1].last, DateTime.utc(2026, 12, 23));
      expect(insights.daysWithTags, 6);
      expect(insights.markedTotal, 8);
    });

    test('picks the most frequent spelling and breaks ties calmly', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-20'] = {
        'tags': ['Walk'],
      };
      j.entries['2026-12-21'] = {
        'tags': ['walk'],
      };
      j.entries['2026-12-22'] = {
        'tags': ['WALK'],
      };
      j.entries['2026-12-23'] = {
        'tags': ['Tea'],
      };
      j.entries['2026-12-24'] = {
        'tags': ['tea'],
      };
      j.entries['2026-12-25'] = {
        'tags': ['Cat', 'CAT'],
      };
      final insights = TagInsights(j, today);
      expect(insights.tags.map((tag) => tag.label).toList(), [
        'WALK',
        'tea',
        'CAT',
      ]);
      expect(insights.tags[0].count, 3);
      expect(insights.tags[0].days, [
        DateTime.utc(2026, 12, 20),
        DateTime.utc(2026, 12, 21),
        DateTime.utc(2026, 12, 22),
      ]);
      expect(insights.tags[1].count, 2);
      expect(insights.tags[2].count, 1);
    });

    test('windows count civil days back from today', () {
      final j = Journal()..partner = false;
      j.entries['2026-11-27'] = {
        'tags': ['Out'],
      };
      j.entries['2026-11-28'] = {
        'tags': ['In'],
      };
      j.entries['2026-12-27'] = {
        'tags': ['In', 'Today'],
      };
      final month = TagInsights(j, today, span: 30);
      expect(month.tags.map((tag) => tag.label).toSet(), {'In', 'Today'});
      expect(month.tags.firstWhere((tag) => tag.label == 'In').count, 2);
      expect(month.daysWithTags, 2);
      expect(month.markedTotal, 3);
      final all = TagInsights(j, today);
      expect(all.tags.map((tag) => tag.label).toSet(), {'In', 'Today', 'Out'});
      expect(
        () => TagInsights(j, today, span: 0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => TagInsights(j, today, span: -7),
        throwsA(isA<ArgumentError>()),
      );
      final late = TagInsights(j, DateTime(2026, 12, 27, 23, 59));
      expect(late.today, today);
      expect(late.markedTotal, 4);
    });

    test('30 and 90 day windows follow the fixture diary', () {
      final j = tagJournal();
      final month = TagInsights(j, today, span: 30);
      expect(month.tags.map((tag) => tag.label).toList(), [
        'ALPHA',
        'beta',
        'Gamma',
      ]);
      expect(month.tags.first.count, 3);
      expect(month.daysWithTags, 4);
      expect(month.markedTotal, 6);
      final quarter = TagInsights(j, today, span: 90);
      expect(quarter.tags.map((tag) => tag.label).toList(), [
        'Alpha',
        'beta',
        'Gamma',
      ]);
      expect(quarter.tags.first.count, 4);
      expect(quarter.daysWithTags, 5);
      expect(quarter.markedTotal, 7);
      final all = TagInsights(j, today);
      expect(all.tags.length, 4);
      expect(all.daysWithTags, 6);
      expect(all.markedTotal, 8);
    });

    test('TagStat sorts days, drops repeats and stays read-only', () {
      final stat = TagStat('Walk', [
        DateTime.utc(2026, 12, 24),
        DateTime.utc(2026, 12, 20),
        DateTime.utc(2026, 12, 24),
        DateTime.utc(2026, 12, 21),
      ]);
      expect(stat.count, 3);
      expect(stat.first, DateTime.utc(2026, 12, 20));
      expect(stat.last, DateTime.utc(2026, 12, 24));
      expect(stat.days, [
        DateTime.utc(2026, 12, 20),
        DateTime.utc(2026, 12, 21),
        DateTime.utc(2026, 12, 24),
      ]);
      expect(() => stat.days.add(today), throwsUnsupportedError);
    });

    test('ties between tags prefer the latest day and then the alphabet', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-20'] = {
        'tags': ['Zebra', 'apple'],
      };
      j.entries['2026-12-21'] = {
        'tags': ['Mango'],
      };
      j.entries['2026-12-22'] = {
        'tags': ['Kiwi'],
      };
      final insights = TagInsights(j, today);
      expect(insights.tags.map((tag) => tag.label).toList(), [
        'Kiwi',
        'Mango',
        'apple',
        'Zebra',
      ]);
      expect(insights.markedTotal, 4);
      expect(insights.daysWithTags, 3);
    });

    test('spellings tied on the same day pick the alphabetically first', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-25'] = {
        'tags': ['Beta', 'beta'],
      };
      final insights = TagInsights(j, today);
      expect(insights.tags.single.label, 'Beta');
      expect(insights.tags.single.days, [DateTime.utc(2026, 12, 25)]);
      expect(insights.tags.single.count, 1);
      expect(insights.daysWithTags, 1);
      expect(insights.markedTotal, 1);
    });

    test('a one-day window counts only today', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-27'] = {
        'tags': ['Today'],
      };
      j.entries['2026-12-26'] = {
        'tags': ['Yesterday'],
      };
      final one = TagInsights(j, today, span: 1);
      expect(one.span, 1);
      expect(one.tags.map((tag) => tag.label).toList(), ['Today']);
      expect(one.daysWithTags, 1);
      expect(one.markedTotal, 1);
      final two = TagInsights(j, today, span: 2);
      expect(two.tags.map((tag) => tag.label).toList(), ['Today', 'Yesterday']);
      expect(two.daysWithTags, 2);
      expect(two.markedTotal, 2);
    });

    test('ignores future days, broken dates and malformed tags', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-28'] = {
        'tags': ['Future'],
      };
      j.entries['not-a-date'] = {
        'tags': ['Broken'],
      };
      j.entries['2026-02-30'] = {
        'tags': ['Broken'],
      };
      j.entries['2026-12-20'] = {'tags': 'Alpha'};
      j.entries['2026-12-19'] = {'mood': 4};
      j.entries['2026-12-18'] = {
        'tags': ['  ', 5, null, '  Spaced  ', 'TAG'],
      };
      final insights = TagInsights(j, today);
      expect(insights.tags.map((tag) => tag.label).toList(), ['Spaced', 'TAG']);
      expect(insights.daysWithTags, 1);
      expect(insights.markedTotal, 2);
      final empty = TagInsights(Journal()..partner = false, today);
      expect(empty.empty, isTrue);
      expect(empty.daysWithTags, 0);
      expect(empty.markedTotal, 0);
    });
  });

  group('entryWithoutTag and tagChoices', () {
    test('removes one tag without case and keeps other fields', () {
      final source = <String, dynamic>{
        'mood': 3,
        'sleepMinutes': 420,
        'tags': ['Alpha', 'beta', 'Gamma'],
      };
      final next = entryWithoutTag(source, ' BETA ');
      expect(next['tags'], ['Alpha', 'Gamma']);
      expect(next['mood'], 3);
      expect(next['sleepMinutes'], 420);
      expect(source['tags'], ['Alpha', 'beta', 'Gamma']);
      final missing = entryWithoutTag(source, 'Delta');
      expect(missing['tags'], ['Alpha', 'beta', 'Gamma']);
      expect(missing, isNot(same(source)));
      final weird = <String, dynamic>{'tags': 'Alpha', 'mood': 2};
      expect(entryWithoutTag(weird, 'Alpha'), weird);
      final bare = <String, dynamic>{
        'tags': ['One'],
      };
      final gone = entryWithoutTag(bare, 'one');
      expect(gone.containsKey('tags'), isFalse);
      expect(gone, isEmpty);
    });

    test('round-trips through Journal.record and restores snapshots', () {
      final j = Journal()..partner = false;
      j.record('2026-12-21', {
        'mood': 3,
        'tags': ['Alpha', 'Beta'],
      });
      final before = Map<String, dynamic>.from(j.entries['2026-12-21']!);
      j.record('2026-12-21', entryWithoutTag(before, 'alpha'));
      expect(j.entries['2026-12-21'], {
        'mood': 3,
        'tags': ['Beta'],
      });
      j.record('2026-12-21', before);
      expect(j.entries['2026-12-21']!['tags'], ['Alpha', 'Beta']);
      j.record('2026-12-22', {
        'tags': ['Only'],
      });
      j.record('2026-12-22', entryWithoutTag(j.entries['2026-12-22']!, 'ONLY'));
      expect(j.entries.containsKey('2026-12-22'), isFalse);
      j.record('2026-12-22', {
        'tags': ['Only'],
      });
      expect(j.entries['2026-12-22']!['tags'], ['Only']);
      expect(
        () => j.record('2026-12-23', {
          'tags': ['Alpha', 'alpha'],
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('entryWithoutTag leaves blanks, non-strings and other tags alone', () {
      final source = <String, dynamic>{
        'mood': 2,
        'tags': [' Alpha ', 7, null, 'alpha'],
      };
      final blank = entryWithoutTag(source, '   ');
      expect(blank, source);
      expect(blank, isNot(same(source)));
      expect(entryWithoutTag(source, ''), source);
      final cleaned = entryWithoutTag(source, 'ALPHA');
      expect(cleaned['tags'], [7, null]);
      expect(cleaned['mood'], 2);
      expect(source['tags'], [' Alpha ', 7, null, 'alpha']);
      final noTags = <String, dynamic>{'mood': 3};
      expect(entryWithoutTag(noTags, 'Alpha'), {'mood': 3});
      final emptyList = <String, dynamic>{'tags': <dynamic>[]};
      expect(entryWithoutTag(emptyList, 'Alpha'), {'tags': <dynamic>[]});
    });

    test('merges chip spellings that differ only by case', () {
      expect(tagChoices(['Alpha'], ['alpha', 'Beta', 'BETA', ' ']), [
        'Alpha',
        'Beta',
      ]);
      expect(tagChoices([], const []), isEmpty);
      expect(tagChoices(['alpha'], ['Alpha']), ['alpha']);
    });
  });

  group('TagsPage', () {
    testWidgets('empty page invites logging today and opens the diary', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.text('Мои метки'), findsOneWidget);
      expect(find.text('Пока нет меток'), findsOneWidget);
      expect(find.byKey(const ValueKey('tags-fill')), findsOneWidget);
      expect(find.text('Заполнить сегодняшний день'), findsOneWidget);
      expect(find.byKey(const ValueKey('tags-summary')), findsNothing);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const ValueKey('tags-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'saving a custom tag today leaves the empty state and confirms',
      (t) async {
        final j = Journal()..partner = false;
        await t.pumpWidget(
          MaterialApp(home: TagsPage(j, today, (action) => action())),
        );
        await t.pumpAndSettle();
        await t.tap(find.byKey(const ValueKey('tags-fill')));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsOneWidget);
        await reveal(t, find.text('Своя метка'));
        await t.tap(find.text('Своя метка'));
        await t.pumpAndSettle();
        await t.enterText(
          find.byKey(const ValueKey('privateValue')),
          'Прогулка',
        );
        await t.pumpAndSettle();
        await t.tap(find.text('Готово'));
        await t.pumpAndSettle();
        await t.tap(find.text('Сохранить запись'));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsNothing);
        expect(j.entries['2026-12-27']?['tags'], ['Прогулка']);
        expect(find.byKey(const ValueKey('tags-saved')), findsOneWidget);
        expect(find.text('Запись сохранена'), findsOneWidget);
        expect(find.text('Пока нет меток'), findsNothing);
        expect(find.text('Частота меток'), findsOneWidget);
        expect(find.text('1 метка · 1 день'), findsOneWidget);
        expect(find.byKey(const ValueKey('tag-прогулка')), findsOneWidget);
        expect(find.text('Прогулка'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('period filter narrows tags and offers all time when empty', (
      t,
    ) async {
      final j = tagJournal();
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.text('4 метки · 6 дней'), findsOneWidget);
      ChoiceChip chip(String key) =>
          t.widget<ChoiceChip>(find.byKey(ValueKey(key)));
      expect(chip('tags-span-all').selected, isTrue);
      expect(chip('tags-span-last30').selected, isFalse);
      expect(chip('tags-span-last90').selected, isFalse);
      await reveal(t, find.byKey(const ValueKey('tag-old')));
      expect(find.byKey(const ValueKey('tag-old')), findsOneWidget);
      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('tags-span-last30')));
      await t.pumpAndSettle();
      expect(chip('tags-span-all').selected, isFalse);
      expect(chip('tags-span-last30').selected, isTrue);
      expect(find.text('3 метки · 4 дня'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('tags-span-last90')));
      await t.pumpAndSettle();
      expect(find.text('3 метки · 5 дней'), findsOneWidget);
      final scroll = find.byKey(const ValueKey('tags-scroll'));
      for (var i = 0; i < 6; i++) {
        await t.drag(scroll, const Offset(0, -400));
        await t.pumpAndSettle();
      }
      expect(find.byKey(const ValueKey('tag-old')), findsNothing);
      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('tags-span-last30')));
      await t.pumpAndSettle();
      expect(find.text('3 метки · 4 дня'), findsOneWidget);
      expect(find.byKey(const ValueKey('tag-old')), findsNothing);
      expect(find.byKey(const ValueKey('tag-alpha')), findsOneWidget);
      expect(t.takeException(), isNull);

      final old = Journal()..partner = false;
      old.entries['2026-08-01'] = {
        'tags': ['Old'],
      };
      await t.pumpWidget(
        MaterialApp(
          home: TagsPage(
            old,
            today,
            (action) => action(),
            key: const ValueKey('old'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Old'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('tags-span-last30')));
      await t.pumpAndSettle();
      expect(find.text('За этот период меток нет'), findsOneWidget);
      expect(find.byKey(const ValueKey('tags-show-all')), findsOneWidget);
      expect(find.text('Показать всё время'), findsOneWidget);
      expect(find.byKey(const ValueKey('tags-summary')), findsNothing);
      await t.tap(find.byKey(const ValueKey('tags-show-all')));
      await t.pumpAndSettle();
      expect(find.text('Old'), findsOneWidget);
      expect(find.text('1 метка · 1 день'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('expanding a tag lists dates newest first with cycle context', (
      t,
    ) async {
      t.view.physicalSize = const Size(800, 4000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final j = tagJournal();
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.text('4 метки · последний раз 24.12.2026'), findsOneWidget);
      expect(find.text('2 метки · последний раз 23.12.2026'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('tag-day-alpha-2026-12-24')),
        findsNothing,
      );
      await t.tap(find.byKey(const ValueKey('tag-alpha')));
      await t.pumpAndSettle();
      final days = ['2026-12-24', '2026-12-22', '2026-12-21', '2026-11-10'];
      var previous = double.negativeInfinity;
      for (final d in days) {
        final finder = find.byKey(ValueKey('tag-day-alpha-$d'));
        expect(finder, findsOneWidget);
        final y = t.getTopLeft(finder).dy;
        expect(y, greaterThan(previous));
        previous = y;
      }
      expect(find.text('24.12.2026'), findsOneWidget);
      expect(find.text('День цикла 1 · Менструация'), findsOneWidget);
      expect(find.text('День цикла 4 · Менструация'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('tag-remove-alpha-2026-12-21')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('a date row without cycle context keeps a 48dp tap target', (
      t,
    ) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-20'] = {
        'tags': ['Walk'],
      };
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('tag-walk')));
      await t.pumpAndSettle();
      expect(find.textContaining('День цикла'), findsNothing);
      final day = t.getSize(
        find.byKey(const ValueKey('tag-day-walk-2026-12-20')),
      );
      expect(day.height, greaterThanOrEqualTo(48));
      expect(day.width, greaterThanOrEqualTo(48));
      final remove = t.getSize(
        find.byKey(const ValueKey('tag-remove-walk-2026-12-20')),
      );
      expect(remove.height, greaterThanOrEqualTo(48));
      expect(remove.width, greaterThanOrEqualTo(48));
      expect(t.takeException(), isNull);
    });

    testWidgets('tapping a date opens that day in the diary', (t) async {
      final j = tagJournal();
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('tag-alpha')));
      await t.tap(find.byKey(const ValueKey('tag-alpha')));
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('tag-day-alpha-2026-12-22')));
      await t.tap(find.byKey(const ValueKey('tag-day-alpha-2026-12-22')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      expect(find.text('22 декабря'), findsOneWidget);
      await t.tap(find.text('Сохранить запись'));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsNothing);
      expect(find.byKey(const ValueKey('tag-alpha')), findsOneWidget);
      expect(find.byKey(const ValueKey('tags-saved')), findsNothing);
      expect(j.entries['2026-12-22']?['tags'], ['alpha']);
      expect(t.takeException(), isNull);
    });

    testWidgets('removing a tag touches only that day and can be undone', (
      t,
    ) async {
      final j = tagJournal();
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('tag-alpha')));
      await t.tap(find.byKey(const ValueKey('tag-alpha')));
      await t.pumpAndSettle();
      await reveal(
        t,
        find.byKey(const ValueKey('tag-remove-alpha-2026-12-21')),
      );
      await t.tap(find.byKey(const ValueKey('tag-remove-alpha-2026-12-21')));
      await t.pumpAndSettle();
      expect(j.entries['2026-12-21'], {
        'mood': 3,
        'sleepMinutes': 420,
        'tags': ['Beta'],
      });
      expect(j.entries['2026-12-22']?['tags'], ['alpha']);
      expect(j.entries['2026-12-24']?['tags'], ['ALPHA']);
      expect(j.entries['2026-11-10']?['tags'], ['Alpha']);
      expect(j.entries['2026-12-23']?['tags'], ['beta', 'Gamma']);
      expect(find.text('Метка снята только с этого дня'), findsOneWidget);
      await reveal(t, find.text('Вернуть'));
      await t.tap(find.text('Вернуть'));
      await t.pumpAndSettle();
      expect(j.entries['2026-12-21'], {
        'mood': 3,
        'sleepMinutes': 420,
        'tags': ['Alpha', 'Beta'],
      });

      await reveal(
        t,
        find.byKey(const ValueKey('tag-remove-alpha-2026-12-22')),
      );
      await t.tap(find.byKey(const ValueKey('tag-remove-alpha-2026-12-22')));
      await t.pumpAndSettle();
      expect(j.entries.containsKey('2026-12-22'), isFalse);
      expect(j.entries['2026-12-21']?['tags'], ['Alpha', 'Beta']);
      expect(find.text('Метка снята только с этого дня'), findsOneWidget);
      await t.tap(find.text('Вернуть'));
      await t.pumpAndSettle();
      expect(j.entries['2026-12-22'], {
        'tags': ['alpha'],
      });
      expect(t.takeException(), isNull);
    });

    testWidgets('filling today from the list confirms only real changes', (
      t,
    ) async {
      final j = tagJournal();
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('tags-fill')), findsOneWidget);
      expect(find.text('Записать сегодняшний день'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('tags-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      await reveal(t, find.text('Своя метка'));
      await t.tap(find.text('Сохранить запись'));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsNothing);
      expect(j.entries.containsKey('2026-12-27'), isFalse);
      expect(find.byKey(const ValueKey('tags-saved')), findsNothing);
      expect(find.text('4 метки · 6 дней'), findsOneWidget);

      await t.tap(find.byKey(const ValueKey('tags-fill')));
      await t.pumpAndSettle();
      await reveal(t, find.text('Своя метка'));
      await t.tap(find.text('Своя метка'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('privateValue')), 'Прогулка');
      await t.pumpAndSettle();
      await t.tap(find.text('Готово'));
      await t.pumpAndSettle();
      await t.tap(find.text('Сохранить запись'));
      await t.pumpAndSettle();
      expect(j.entries['2026-12-27']?['tags'], ['Прогулка']);
      expect(find.byKey(const ValueKey('tags-saved')), findsOneWidget);
      expect(find.text('5 меток · 7 дней'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('tag-прогулка')));
      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('tags-span-last30')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('tags-saved')), findsNothing);
      expect(find.text('4 метки · 5 дней'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('removing the last occurrence returns to the empty state', (
      t,
    ) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-20'] = {
        'tags': ['Walk'],
      };
      j.entries['2026-12-25'] = {
        'tags': ['Walk'],
      };
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.text('1 метка · 2 дня'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('tag-walk')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('tag-remove-walk-2026-12-25')));
      await t.pumpAndSettle();
      expect(j.entries.containsKey('2026-12-25'), isFalse);
      expect(j.entries['2026-12-20']?['tags'], ['Walk']);
      expect(find.text('1 метка · 1 день'), findsOneWidget);
      expect(find.text('1 метка · последний раз 20.12.2026'), findsOneWidget);
      expect(find.text('Метка снята только с этого дня'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('tag-remove-walk-2026-12-20')));
      await t.pumpAndSettle();
      expect(j.entries.containsKey('2026-12-20'), isFalse);
      expect(find.text('Пока нет меток'), findsOneWidget);
      expect(find.byKey(const ValueKey('tags-summary')), findsNothing);
      await t.tap(find.text('Вернуть'));
      await t.pumpAndSettle();
      expect(j.entries['2026-12-20'], {
        'tags': ['Walk'],
      });
      expect(find.text('Пока нет меток'), findsNothing);
      expect(find.text('1 метка · 1 день'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('diary tag chips merge case variants and toggle the tag', (
      t,
    ) async {
      await openEntry(
        t,
        const {
          'mood': 3,
          'tags': ['Alpha'],
        },
        suggestions: const ['alpha', 'Beta'],
      );
      await reveal(t, find.text('Своя метка'));
      expect(find.byType(FilterChip), findsNWidgets(2));
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('alpha'), findsNothing);
      expect(find.text('Beta'), findsOneWidget);
      final selectedChip = find.widgetWithText(FilterChip, 'Alpha');
      expect(t.widget<FilterChip>(selectedChip).selected, isTrue);
      await t.tap(selectedChip);
      await t.pumpAndSettle();
      // Once removed, the chip takes the spelling of the recent suggestion,
      // still as a single chip and without a case duplicate.
      expect(find.byType(FilterChip), findsNWidgets(2));
      expect(find.text('Alpha'), findsNothing);
      expect(find.text('alpha'), findsOneWidget);
      final suggestion = find.widgetWithText(FilterChip, 'alpha');
      expect(t.widget<FilterChip>(suggestion).selected, isFalse);
      await t.tap(suggestion);
      await t.pumpAndSettle();
      expect(t.widget<FilterChip>(suggestion).selected, isTrue);
      expect(find.byType(FilterChip), findsNWidgets(2));
      await t.tap(find.text('Сохранить запись'));
      await t.pumpAndSettle();
      expect(_pushed, {
        'mood': 3,
        'tags': ['alpha'],
      });
      expect(t.takeException(), isNull);
    });

    testWidgets('English mode covers the page without translating user tags', (
      t,
    ) async {
      english = true;
      final empty = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: TagsPage(empty, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.text('My tags'), findsOneWidget);
      expect(find.text('No tags yet'), findsOneWidget);
      expect(find.text('Log today'), findsOneWidget);
      expectNoCyrillic(t);

      final old = Journal()..partner = false;
      old.entries['2026-08-01'] = {
        'tags': ['Old'],
      };
      await t.pumpWidget(
        MaterialApp(
          home: TagsPage(
            old,
            today,
            (action) => action(),
            key: const ValueKey('english-old'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Tag frequency'), findsOneWidget);
      expect(find.text('1 tag · 1 day'), findsOneWidget);
      expect(find.text('1 tag · last seen 1 Aug 2026'), findsOneWidget);
      expectNoCyrillic(t);
      await t.tap(find.byKey(const ValueKey('tags-span-last30')));
      await t.pumpAndSettle();
      expect(find.text('No tags in this period'), findsOneWidget);
      expect(find.text('Show all time'), findsOneWidget);
      expectNoCyrillic(t);
      await t.tap(find.byKey(const ValueKey('tags-show-all')));
      await t.pumpAndSettle();
      expectNoCyrillic(t);

      final j = tagJournal();
      await t.pumpWidget(
        MaterialApp(
          home: TagsPage(
            j,
            today,
            (action) => action(),
            key: const ValueKey('english-full'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('4 tags · 6 days'), findsOneWidget);
      expect(find.text('Log today'), findsOneWidget);
      expectNoCyrillic(t);
      await reveal(t, find.byKey(const ValueKey('tag-alpha')));
      await t.tap(find.byKey(const ValueKey('tag-alpha')));
      await t.pumpAndSettle();
      expect(find.text('4 tags · last seen 24 Dec 2026'), findsOneWidget);
      expect(find.text('Cycle day 1 · Period'), findsOneWidget);
      expectNoCyrillic(t);
      await reveal(
        t,
        find.byKey(const ValueKey('tag-remove-alpha-2026-12-21')),
      );
      await t.tap(find.byKey(const ValueKey('tag-remove-alpha-2026-12-21')));
      await t.pumpAndSettle();
      expect(find.text('Tag removed from this day only'), findsOneWidget);
      expect(find.text('Restore'), findsOneWidget);
      expectNoCyrillic(t);

      final own = Journal()..partner = false;
      own.entries['2026-12-25'] = {
        'tags': ['Прогулка'],
      };
      await t.pumpWidget(
        MaterialApp(
          home: TagsPage(
            own,
            today,
            (action) => action(),
            key: const ValueKey('english-own'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('1 tag · 1 day'), findsOneWidget);
      expect(find.text('Прогулка'), findsOneWidget);
      expect(find.text('1 tag · last seen 25 Dec 2026'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('English mode translates the saved notice', (t) async {
      english = true;
      final j = Journal()..partner = false;
      j.entries['2026-12-24'] = {
        'tags': ['Walk'],
      };
      await t.pumpWidget(
        MaterialApp(home: TagsPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.text('1 tag · 1 day'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('tags-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      await reveal(t, find.text('Walk'));
      await t.tap(find.text('Walk'));
      await t.pumpAndSettle();
      await t.tap(find.text('Save entry'));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsNothing);
      expect(j.entries['2026-12-27']?['tags'], ['Walk']);
      expect(find.byKey(const ValueKey('tags-saved')), findsOneWidget);
      expect(find.text('Entry saved'), findsOneWidget);
      expect(find.text('1 tag · 2 days'), findsOneWidget);
      expectNoCyrillic(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('compact screen with 200% text has no layout exceptions', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final empty = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: TagsPage(empty, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final scroll = find.byKey(const ValueKey('tags-scroll'));
      for (var i = 0; i < 6; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'empty drag $i');
      }

      final j = tagJournal();
      await t.pumpWidget(
        MaterialApp(
          home: TagsPage(
            j,
            today,
            (action) => action(),
            key: const ValueKey('compact-full'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await reveal(t, find.byKey(const ValueKey('tag-alpha')));
      await t.tap(find.byKey(const ValueKey('tag-alpha')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (var i = 0; i < 26; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'full drag $i');
      }
    });

    testWidgets('analysis tab opens the tags tile', (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      await t.tap(find.text('Анализ').last);
      await t.pumpAndSettle();
      final list = find.byKey(const ValueKey((false, 2)));
      expect(list, findsOneWidget);
      final tile = find.byKey(const ValueKey('open-tags'));
      await t.dragUntilVisible(tile, list, const Offset(0, -260));
      await t.pumpAndSettle();
      expect(find.text('Частота и даты ваших отметок'), findsOneWidget);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('tags-scroll')), findsOneWidget);
      expect(find.text('Мои метки'), findsOneWidget);
      expect(find.text('Пока нет меток'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
