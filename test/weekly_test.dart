import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/diary.dart' show EntryPage;
import 'package:nearher/ferritin.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/main.dart';
import 'package:nearher/weekly.dart';
import 'package:nearher/weekly_ui.dart';

final today = DateTime.utc(2026, 12, 27);

void addPeriod(Journal j, DateTime start, {int days = 5}) {
  for (var i = 0; i < days; i++) {
    j.days.add(iso(start.add(Duration(days: i))));
  }
}

Journal cycleJournal() {
  final j = Journal()..partner = false;
  addPeriod(j, DateTime.utc(2026, 11, 2));
  addPeriod(j, DateTime.utc(2026, 11, 30));
  addPeriod(j, DateTime.utc(2026, 12, 21));
  return j;
}

FerritinSupplement ironSupplement() => const FerritinSupplement(
  id: 's1',
  drug: 'Iron 50',
  doseMg: 50,
  schedule: 'daily',
  time: '08:00',
  reminder: true,
  startedOn: '2026-11-01',
);

Journal fullJournal() {
  final j = cycleJournal();
  j.entries['2026-12-21'] = {
    'pain': 5,
    'mood': 1,
    'sleepMinutes': 420,
    'pms': ['cramps', 'fatigue', 'headache'],
    'tags': ['Alpha', 'Beta'],
  };
  j.entries['2026-12-22'] = {
    'pain': 4,
    'mood': 2,
    'sleepMinutes': 420,
    'pms': ['cramps', 'fatigue'],
    'tags': ['alpha'],
  };
  j.entries['2026-12-23'] = {
    'pain': 2,
    'mood': 3,
    'sleepMinutes': 420,
    'pms': ['headache', 'bloating'],
    'tags': ['beta', 'Gamma', 'Delta'],
  };
  j.entries['2026-12-24'] = {
    'mood': 4,
    'sleepMinutes': 480,
    'tags': ['ALPHA'],
  };
  j.feelings.addAll({
    '2026-12-21': 'low_energy',
    '2026-12-22': 'low_energy',
    '2026-12-23': 'low_energy',
    '2026-12-24': 'normal_day',
    '2026-12-25': 'normal_day',
    '2026-12-26': 'want_silence',
  });
  j.habits.addAll({
    '2026-12-21:water',
    '2026-12-22:water',
    '2026-12-23:stretch',
    '2026-12-14:water',
  });
  for (final d in ['2026-12-14', '2026-12-15', '2026-12-16']) {
    j.entries[d] = {'sleepMinutes': 360};
  }
  j.ferritin.followUpWeeks = 8;
  j.ferritin.addSupplement(ironSupplement());
  return j;
}

Journal sleepJournal(int current, int previous) {
  final j = Journal()..partner = false;
  for (final d in ['2026-12-21', '2026-12-22', '2026-12-23']) {
    j.entries[d] = {'sleepMinutes': current};
  }
  for (final d in ['2026-12-14', '2026-12-15', '2026-12-16']) {
    j.entries[d] = {'sleepMinutes': previous};
  }
  return j;
}

Future<void> reveal(
  WidgetTester t,
  Finder finder, {
  double delta = 240,
  int maxScrolls = 40,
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
  final scroll = find.byKey(const ValueKey('weekly-scroll'));
  await t.dragUntilVisible(
    find.byKey(const ValueKey('weekly-offset-1')),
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

void main() {
  tearDown(() => english = false);

  group('WeeklySummary', () {
    test('week boundaries are Monday to Sunday and follow the civil day', () {
      expect(weekStart(DateTime.utc(2026, 12, 21)), DateTime.utc(2026, 12, 21));
      expect(weekStart(DateTime.utc(2026, 12, 23)), DateTime.utc(2026, 12, 21));
      expect(weekStart(DateTime.utc(2026, 12, 27)), DateTime.utc(2026, 12, 21));
      expect(
        weekStart(DateTime(2026, 12, 31, 23, 59)),
        DateTime.utc(2026, 12, 28),
      );
      expect(weekStart(DateTime.utc(2027, 1, 1)), DateTime.utc(2026, 12, 28));

      final j = Journal()..partner = false;
      final r = j.rhythm(today);
      final s = WeeklySummary(j, r, today);
      expect(s.start, DateTime.utc(2026, 12, 21));
      expect(s.end, DateTime.utc(2026, 12, 27));
      expect(s.today, DateTime.utc(2026, 12, 27));
      expect(s.focus, DateTime.utc(2026, 12, 27));
      expect(s.offset, 0);
      expect(s.elapsed, 7);
      expect(s.empty, isTrue);
      expect(s.nextPeriod, isNull);
      expect(s.ferritinControl, isNull);
      expect(weeklySuggestions(s), isEmpty);
    });

    test('mid-week elapsed days stop at today and ignore future entries', () {
      final wed = DateTime.utc(2026, 12, 23);
      final j = Journal()..partner = false;
      j.entries['2026-12-23'] = {'pain': 2};
      j.entries['2026-12-24'] = {'pain': 5};
      j.entries['2026-12-20'] = {'pain': 5};
      final s = WeeklySummary(j, j.rhythm(wed), wed);
      expect(s.start, DateTime.utc(2026, 12, 21));
      expect(s.end, DateTime.utc(2026, 12, 27));
      expect(s.focus, DateTime.utc(2026, 12, 23));
      expect(s.elapsed, 3);
      expect(s.records, 1);
      expect(s.painMarked, 1);
      expect(s.strongPainDays, 0);
    });

    test('negative offset is clamped and older weeks stay empty', () {
      final j = fullJournal();
      final r = j.rhythm(today);
      final clamped = WeeklySummary(j, r, today, offset: -3);
      expect(clamped.offset, 0);
      expect(clamped.start, DateTime.utc(2026, 12, 21));
      final older = WeeklySummary(j, r, today, offset: 2);
      expect(older.start, DateTime.utc(2026, 12, 7));
      expect(older.end, DateTime.utc(2026, 12, 13));
      expect(older.elapsed, 7);
      expect(older.empty, isTrue);
    });

    test('aggregates pain, mood, sleep, habits and marks of the week', () {
      final j = fullJournal();
      final r = j.rhythm(today);
      final s = WeeklySummary(j, r, today);
      expect(s.elapsed, 7);
      expect(s.records, 4);
      expect(s.periodDays, 5);
      expect(s.habitsDone, 3);
      expect(s.sleep, [420, 420, 420, 480]);
      expect(s.sleepMean, 435);
      expect(s.sleepDelta, 75);
      expect(s.painMarked, 3);
      expect(s.strongPainDays, 2);
      expect(s.painMean, closeTo(11 / 3, 1e-9));
      expect(s.moodMarked, 4);
      expect(s.lowMoodDays, 2);
      expect(s.moodMean, 2.5);
      expect(s.empty, isFalse);
      expect(s.ferritinControl, DateTime.utc(2026, 12, 27));
    });

    test('pain 3 and mood 3 are not counted as strong or low', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {'pain': 3, 'mood': 3};
      j.entries['2026-12-22'] = {'pain': 4, 'mood': 2};
      final s = WeeklySummary(j, j.rhythm(today), today);
      expect(s.painMarked, 2);
      expect(s.strongPainDays, 1);
      expect(s.moodMarked, 2);
      expect(s.lowMoodDays, 1);
      expect(s.painMean, closeTo(3.5, 1e-9));
      expect(s.moodMean, closeTo(2.5, 1e-9));
      expect(s.sleepMean, isNull);
      expect(s.sleepDelta, isNull);
    });

    test('sleep delta needs at least three nights in both weeks', () {
      final both = sleepJournal(420, 360);
      final s = WeeklySummary(both, both.rhythm(today), today);
      expect(s.sleepMean, 420);
      expect(s.sleepDelta, 60);

      final fewerNow = sleepJournal(420, 360)..entries.remove('2026-12-23');
      final sNow = WeeklySummary(fewerNow, fewerNow.rhythm(today), today);
      expect(sNow.sleepMean, 420);
      expect(sNow.sleepDelta, isNull);

      final fewerBefore = sleepJournal(420, 360)..entries.remove('2026-12-16');
      final sBefore = WeeklySummary(
        fewerBefore,
        fewerBefore.rhythm(today),
        today,
      );
      expect(sBefore.sleepDelta, isNull);

      final equal = sleepJournal(360, 360);
      expect(WeeklySummary(equal, equal.rhythm(today), today).sleepDelta, 0);
      final lower = sleepJournal(300, 420);
      expect(WeeklySummary(lower, lower.rhythm(today), today).sleepDelta, -120);
    });

    test('symptoms, feelings and tags keep top three with stable ties', () {
      final j = fullJournal();
      final s = WeeklySummary(j, j.rhythm(today), today);
      expect(s.symptoms, [
        ('Усталость', 2),
        ('Головная боль', 2),
        ('Спазмы', 2),
      ]);
      expect(s.feelings, [
        ('Мало сил', 3),
        ('Обычный день', 2),
        ('Хочу тишины', 1),
      ]);
      expect(s.tags, [('Alpha', 3), ('Beta', 2), ('Delta', 1)]);
    });

    test('user tags are trimmed and matched regardless of case', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {
        'tags': ['  Walk  ', 'tea', ''],
      };
      j.entries['2026-12-22'] = {
        'tags': ['walk', 42],
      };
      final s = WeeklySummary(j, j.rhythm(today), today);
      expect(s.tags, [('Walk', 2), ('tea', 1)]);
    });

    test(
      'cycle days, phase and forecast for the current and previous week',
      () {
        final j = fullJournal();
        final r = j.rhythm(today);
        final current = WeeklySummary(j, r, today);
        expect(current.firstCycleDay, 1);
        expect(current.lastCycleDay, 7);
        expect(current.cycleRanges, [(1, 7)]);
        expect(current.focusCycleDay, 7);
        expect(current.focusPhase, 'follicular');
        expect(current.nextPeriod, DateTime.utc(2027, 1, 15));
        expect(current.daysToNext, 19);

        final previous = WeeklySummary(j, r, today, offset: 1);
        expect(previous.start, DateTime.utc(2026, 12, 14));
        expect(previous.end, DateTime.utc(2026, 12, 20));
        expect(previous.focus, DateTime.utc(2026, 12, 20));
        expect(previous.elapsed, 7);
        expect(previous.records, 3);
        expect(previous.periodDays, 0);
        expect(previous.habitsDone, 1);
        expect(previous.sleepMean, 360);
        expect(previous.sleepDelta, isNull);
        expect(previous.firstCycleDay, 15);
        expect(previous.lastCycleDay, 21);
        expect(previous.cycleRanges, [(15, 21)]);
        expect(previous.focusCycleDay, 21);
        expect(previous.focusPhase, 'luteal');
        expect(previous.empty, isFalse);
      },
    );

    test('cycle day ranges split when a new cycle starts midweek', () {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 11, 30), days: 5);
      addPeriod(j, DateTime.utc(2026, 12, 24), days: 4);
      j.entries['2026-12-21'] = {'mood': 3};
      final s = WeeklySummary(j, j.rhythm(today), today);
      expect(s.cycleRanges, [(22, 24), (1, 4)]);
      expect(s.firstCycleDay, 22);
      expect(s.lastCycleDay, 4);
      expect(s.focusCycleDay, 4);
    });

    test('cycle phases follow the current average and each older cycle', () {
      final r = fullJournal().rhythm(today);
      expect(cycleDayOn(DateTime.utc(2026, 12, 21), r), 1);
      expect(phaseOn(DateTime.utc(2026, 12, 21), r), 'menstrual');
      expect(phaseOn(DateTime.utc(2026, 12, 25), r), 'menstrual');
      expect(phaseOn(DateTime.utc(2026, 12, 26), r), 'follicular');
      expect(phaseOn(DateTime.utc(2026, 12, 30), r), 'ovulation');
      expect(phaseOn(DateTime.utc(2027, 1, 3), r), 'luteal');
      // Older cycles use their own interval: 11-02..06 has 28 days.
      expect(phaseOn(DateTime.utc(2026, 11, 14), r), 'ovulation');
      expect(phaseOn(DateTime.utc(2026, 11, 18), r), 'luteal');
      // 11-30..12-04 has 21 days, so 12-14 is already late.
      expect(phaseOn(DateTime.utc(2026, 12, 14), r), 'luteal');
      expect(phaseOn(DateTime.utc(2026, 10, 1), r), 'unknown');
      expect(cycleDayOn(DateTime.utc(2026, 10, 1), r), isNull);
    });

    test(
      'missing marks and paused cycles give unknown phase and no forecast',
      () {
        final empty = Rhythm({}, today);
        expect(phaseOn(today, empty), 'unknown');
        expect(cycleDayOn(today, empty), isNull);

        final j = fullJournal();
        final paused = Rhythm(j.days, today, paused: true);
        expect(phaseOn(DateTime.utc(2026, 12, 26), paused), 'unknown');
        final s = WeeklySummary(j, paused, today);
        expect(s.nextPeriod, isNull);
        expect(s.daysToNext, isNull);
      },
    );

    test('forecast countdown reaches today and goes negative once passed', () {
      final j = cycleJournal()..entries['2027-01-12'] = {'mood': 4};
      final due = DateTime.utc(2027, 1, 15);
      final onTime = WeeklySummary(j, j.rhythm(due), due);
      expect(onTime.nextPeriod, due);
      expect(onTime.daysToNext, 0);
      final late = DateTime.utc(2027, 1, 17);
      final passed = WeeklySummary(j, j.rhythm(late), late);
      expect(passed.nextPeriod, due);
      expect(passed.daysToNext, -2);
    });

    test('a week is not empty when only feelings, marks or habits exist', () {
      final feelings = Journal()..partner = false;
      feelings.feelings['2026-12-22'] = 'normal_day';
      expect(
        WeeklySummary(feelings, feelings.rhythm(today), today).empty,
        isFalse,
      );

      final marks = Journal()..partner = false;
      addPeriod(marks, DateTime.utc(2026, 12, 22), days: 2);
      final m = WeeklySummary(marks, marks.rhythm(today), today);
      expect(m.empty, isFalse);
      expect(m.periodDays, 2);

      final habits = Journal()..partner = false;
      habits.habits.add('2026-12-24:water');
      final h = WeeklySummary(habits, habits.rhythm(today), today);
      expect(h.empty, isFalse);
      expect(h.habitsDone, 1);
    });

    test('phase falls back safely when averages are missing or short', () {
      final marks = {
        for (var i = 0; i < 5; i++)
          iso(DateTime.utc(2026, 12, 21).add(Duration(days: i))),
      };
      final excluded = Rhythm(marks, today, excluded: {'2026-12-21'});
      expect(excluded.average, isNull);
      expect(phaseOn(DateTime.utc(2026, 12, 26), excluded), 'unknown');
      expect(cycleDayOn(DateTime.utc(2026, 12, 26), excluded), 6);

      final short = Rhythm(marks, today, automatic: false, fallback: 14);
      expect(short.average, 14);
      expect(phaseOn(DateTime.utc(2026, 12, 26), short), 'unknown');
      expect(cycleDayOn(DateTime.utc(2026, 12, 26), short), 6);

      final odd = Rhythm({
        '2026-01-01',
        '2026-01-02',
        '2026-01-03',
        '2026-01-04',
        '2026-01-05',
        '2026-01-12',
        '2026-02-10',
      }, DateTime.utc(2026, 3, 1));
      expect(odd.average, 20);
      expect(phaseOn(DateTime.utc(2026, 1, 3), odd), 'menstrual');
      expect(phaseOn(DateTime.utc(2026, 1, 8), odd), 'ovulation');
    });

    test('malformed diary fields are ignored without failing the week', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {
        'sleepMinutes': '420',
        'pain': '5',
        'mood': 4.0,
        'pms': 'cramps',
        'tags': 'Alpha',
      };
      j.entries['2026-12-22'] = {
        'sleepMinutes': 420,
        'pms': ['cramps', 'nonsense', 7],
        'tags': ['ok', null],
      };
      j.feelings['2026-12-23'] = 'custom_mood';
      final s = WeeklySummary(j, j.rhythm(today), today);
      expect(s.records, 2);
      expect(s.sleep, [420]);
      expect(s.sleepMean, 420);
      expect(s.sleepDelta, isNull);
      expect(s.painMarked, 0);
      expect(s.painMean, isNull);
      expect(s.moodMarked, 0);
      expect(s.moodMean, isNull);
      expect(s.symptoms, [('Спазмы', 1)]);
      expect(s.tags, [('ok', 1)]);
      expect(s.feelings, [('custom_mood', 1)]);
      expect(s.empty, isFalse);
    });

    test('habits skip malformed marks and ties sort predictably', () {
      final j = Journal()..partner = false;
      j.habits.addAll({
        '2026-12-21:water',
        '2026-12-21:tea',
        '2026-12-21-water',
        '2026-12-2:walk',
        'short',
        '2026-12-21:',
        '2026-12-14:water',
      });
      j.feelings.addAll({
        '2026-12-21': 'want_silence',
        '2026-12-22': 'need_hugs',
      });
      j.entries['2026-12-21'] = {
        'tags': ['b'],
      };
      j.entries['2026-12-22'] = {
        'tags': ['A'],
      };
      final s = WeeklySummary(j, j.rhythm(today), today);
      expect(s.habitsDone, 2);
      expect(s.feelings, [('Хочу объятий', 1), ('Хочу тишины', 1)]);
      expect(s.tags, [('A', 1), ('b', 1)]);
    });

    test('sleep mean and delta round to the nearest minute', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {'sleepMinutes': 400};
      j.entries['2026-12-22'] = {'sleepMinutes': 401};
      j.entries['2026-12-23'] = {'sleepMinutes': 401};
      j.entries['2026-12-14'] = {'sleepMinutes': 389};
      j.entries['2026-12-15'] = {'sleepMinutes': 390};
      j.entries['2026-12-16'] = {'sleepMinutes': 389};
      final s = WeeklySummary(j, j.rhythm(today), today);
      expect(s.sleepMean, 401);
      expect(s.sleepDelta, 11);
    });
  });

  group('weeklySuggestions', () {
    test('returns up to three gentle tips and never grades the user', () {
      final j = fullJournal();
      final tips = weeklySuggestions(WeeklySummary(j, j.rhythm(today), today));
      expect(tips, hasLength(3));
      expect(tips[0], contains('сильной болью'));
      expect(tips[1], contains('низким настроением'));
      expect(tips[2], contains('менструации'));
    });

    test('caps at three tips and keeps the priority order', () {
      final j = sleepJournal(300, 360);
      j.days.add('2026-12-21');
      j.entries['2026-12-21'] = {'pain': 5, 'mood': 1, 'sleepMinutes': 300};
      final tips = weeklySuggestions(WeeklySummary(j, j.rhythm(today), today));
      expect(tips, hasLength(weeklySuggestionsCap));
      expect(tips[0], contains('сильной болью'));
      expect(tips[1], contains('низким настроением'));
      expect(tips[2], contains('6,5 часов'));
    });

    test('mentions short sleep and the luteal phase on its own', () {
      final short = sleepJournal(300, 360);
      final tips = weeklySuggestions(
        WeeklySummary(short, short.rhythm(today), today),
      );
      expect(tips, hasLength(1));
      expect(tips.single, contains('6,5 часов'));

      final lutealDay = DateTime.utc(2027, 1, 5);
      final j = cycleJournal()..entries['2027-01-04'] = {'mood': 4};
      final s = WeeklySummary(j, j.rhythm(lutealDay), lutealDay);
      expect(s.focusPhase, 'luteal');
      expect(s.periodDays, 0);
      final luteal = weeklySuggestions(s);
      expect(luteal, hasLength(1));
      expect(luteal.single, contains('лютеиновая'));
    });

    test('falls back to a neutral note and has English translations', () {
      final calm = Journal()..partner = false;
      calm.entries['2026-12-26'] = {'pain': 1, 'mood': 5, 'sleepMinutes': 480};
      final s = WeeklySummary(calm, calm.rhythm(today), today);
      final tips = weeklySuggestions(s);
      expect(tips, hasLength(1));
      expect(tips.single, contains('заметки'));

      english = true;
      final cyrillic = RegExp('[А-Яа-яЁё]');
      final full = fullJournal();
      for (final tip in weeklySuggestions(
        WeeklySummary(full, full.rhythm(today), today),
      )) {
        expect(cyrillic.hasMatch(tr(tip)), isFalse, reason: tr(tip));
      }
      expect(cyrillic.hasMatch(tr(tips.single)), isFalse);

      final short = sleepJournal(300, 360);
      final shortTips = weeklySuggestions(
        WeeklySummary(short, short.rhythm(today), today),
      );
      expect(cyrillic.hasMatch(tr(shortTips.single)), isFalse);

      final lutealDay = DateTime.utc(2027, 1, 5);
      final lutealJournal = cycleJournal()..entries['2027-01-04'] = {'mood': 4};
      final lutealTips = weeklySuggestions(
        WeeklySummary(
          lutealJournal,
          lutealJournal.rhythm(lutealDay),
          lutealDay,
        ),
      );
      expect(cyrillic.hasMatch(tr(lutealTips.single)), isFalse);
    });
  });

  group('WeeklyPage', () {
    testWidgets('empty current week invites to log today', (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.text('Недельный обзор'), findsOneWidget);
      expect(find.text('21.12.2026 – 27.12.2026'), findsOneWidget);
      expect(find.text('Пока нет записей за эту неделю'), findsOneWidget);
      expect(find.byKey(const ValueKey('weekly-fill')), findsOneWidget);
      expect(find.byKey(const ValueKey('weekly-records')), findsNothing);
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const ValueKey('weekly-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('saving today from the review refreshes it and confirms', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('weekly-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      final mood = find.byKey(const ValueKey('mood4'));
      await t.ensureVisible(mood);
      await t.pumpAndSettle();
      await t.tap(mood);
      await t.pumpAndSettle();
      await t.tap(find.text('Сохранить запись'));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsNothing);
      expect(j.entries['2026-12-27']?['mood'], 4);
      expect(find.byKey(const ValueKey('weekly-saved')), findsOneWidget);
      expect(find.text('Запись сохранена'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-records')));
      expect(find.text('1 из 7 дн.'), findsOneWidget);
      expect(t.takeException(), isNull);

      // Reopening today without changes clears the saved notice.
      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('weekly-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('weekly-saved')), findsNothing);
      expect(j.entries['2026-12-27']?['mood'], 4);

      await t.tap(find.byKey(const ValueKey('weekly-offset-1')));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('weekly-saved')), findsNothing);
      expect(find.text('За прошлую неделю записей нет'), findsOneWidget);
    });

    testWidgets('cycle days across a new cycle are shown as two ranges', (
      t,
    ) async {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 11, 30), days: 5);
      addPeriod(j, DateTime.utc(2026, 12, 24), days: 4);
      j.entries['2026-12-21'] = {'mood': 3};
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-cycle-days')));
      expect(find.text('Дни цикла: 22–24, 1–4'), findsOneWidget);
      expect(t.takeException(), isNull);

      english = true;
      expect(tr('Дни цикла: 22–24, 1–4'), 'Cycle days: 22–24, 1–4');
    });

    testWidgets('full week shows calm numbers, cycle, tips and reminder', (
      t,
    ) async {
      final j = fullJournal();
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(find.text('Недельный обзор'), findsOneWidget);
      expect(find.text('21.12.2026 – 27.12.2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('weekly-fill')), findsOneWidget);
      expect(find.text('Записать сегодняшний день'), findsOneWidget);

      await reveal(t, find.byKey(const ValueKey('weekly-records')));
      expect(find.text('4 из 7 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-sleep')));
      expect(find.text('7 ч 15 мин · 4 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-sleep-delta')));
      expect(
        find.text('На 1 ч 15 мин больше, чем неделей раньше'),
        findsOneWidget,
      );
      await reveal(t, find.text('5 дн. отмечено'));
      await reveal(t, find.byKey(const ValueKey('weekly-habits')));
      expect(find.text('3 отметки'), findsOneWidget);

      await reveal(t, find.byKey(const ValueKey('weekly-pain')));
      expect(find.text('Боль: в среднем 3,7 из 5 · 3 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-strong-pain')));
      expect(find.text('Сильная боль (4–5): 2 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-mood')));
      expect(
        find.text('Настроение: в среднем 2,5 из 5 · 4 дн.'),
        findsOneWidget,
      );
      await reveal(t, find.byKey(const ValueKey('weekly-low-mood')));
      expect(find.text('Настроение 1–2: 2 дн.'), findsOneWidget);
      await reveal(t, find.text('Симптомы ПМС'));
      await reveal(t, find.text('Усталость'));
      expect(find.text('Головная боль'), findsOneWidget);
      expect(find.text('Спазмы'), findsOneWidget);
      expect(find.text('Вздутие'), findsNothing);
      await reveal(t, find.text('Настроение дня'));
      expect(find.text('Мало сил'), findsOneWidget);
      expect(find.text('Обычный день'), findsOneWidget);
      expect(find.text('Хочу тишины'), findsOneWidget);
      expect(find.text('Хочу объятий'), findsNothing);
      await reveal(t, find.text('Мои метки'));
      await reveal(t, find.text('Delta'));
      expect(find.text('Alpha'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
      expect(find.text('Gamma'), findsNothing);
      expect(find.text('· 2 дн.'), findsWidgets);

      await reveal(t, find.byKey(const ValueKey('weekly-cycle-days')));
      expect(find.text('Дни цикла на этой неделе: 1–7'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-phase')));
      expect(find.text('Фаза: Фолликулярная фаза'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-forecast')));
      expect(
        find.text('По прогнозу месячные: 15.01.2027, через 19 дн.'),
        findsOneWidget,
      );

      await reveal(t, find.text('Что может поддержать'));
      expect(find.textContaining('сильной болью'), findsOneWidget);
      expect(find.textContaining('низким настроением'), findsOneWidget);
      expect(find.textContaining('Дни менструации'), findsOneWidget);
      expect(find.textContaining('короче 6,5 часов'), findsNothing);

      await reveal(t, find.byKey(const ValueKey('weekly-ferritin')));
      expect(
        find.text('Контрольный анализ ферритина: 27.12.2026 · Сегодня'),
        findsOneWidget,
      );
      await reveal(
        t,
        find.text(
          'Обзор собран по вашим записям на этом устройстве. Это не диагноз и не оценка.',
        ),
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('previous week switches calmly and hides forecast and CTA', (
      t,
    ) async {
      final j = fullJournal();
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('weekly-offset-1')));
      await t.pumpAndSettle();
      expect(find.text('14.12.2026 – 20.12.2026'), findsOneWidget);

      await reveal(t, find.byKey(const ValueKey('weekly-records')));
      expect(find.text('3 из 7 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-sleep')));
      expect(find.text('6 ч 00 мин · 3 дн.'), findsOneWidget);
      expect(find.byKey(const ValueKey('weekly-sleep-delta')), findsNothing);
      await reveal(t, find.byKey(const ValueKey('weekly-habits')));
      expect(find.text('1 отметка'), findsOneWidget);

      await reveal(t, find.byKey(const ValueKey('weekly-cycle-days')));
      expect(find.text('Дни цикла на этой неделе: 15–21'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-phase')));
      expect(find.text('Фаза: Лютеиновая фаза'), findsOneWidget);
      expect(find.byKey(const ValueKey('weekly-forecast')), findsNothing);

      await reveal(t, find.text('Что может поддержать'));
      expect(find.textContaining('короче 6,5 часов'), findsOneWidget);
      expect(find.textContaining('сильной болью'), findsNothing);
      await reveal(
        t,
        find.text(
          'Фаза и дата — расчётные ориентиры по вашим отметкам, не диагноз и не способ контрацепции.',
        ),
      );
      expect(find.byKey(const ValueKey('weekly-ferritin')), findsNothing);
      expect(find.byKey(const ValueKey('weekly-fill')), findsNothing);
      expect(t.takeException(), isNull);

      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('weekly-offset-0')));
      await t.pumpAndSettle();
      expect(find.text('21.12.2026 – 27.12.2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('weekly-fill')), findsOneWidget);
    });

    testWidgets('empty previous week offers a way back without judging', (
      t,
    ) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-26'] = {'mood': 5};
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-records')));
      expect(find.text('1 из 7 дн.'), findsOneWidget);
      await reveal(
        t,
        find.text(
          'Отметьте менструацию в календаре, чтобы видеть день цикла и фазу.',
        ),
      );
      expect(find.text('Прогноз пока недоступен.'), findsOneWidget);

      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('weekly-offset-1')));
      await t.pumpAndSettle();
      expect(find.text('14.12.2026 – 20.12.2026'), findsOneWidget);
      expect(find.text('За прошлую неделю записей нет'), findsOneWidget);
      expect(find.byKey(const ValueKey('weekly-fill')), findsNothing);
      await t.tap(find.byKey(const ValueKey('weekly-back-current')));
      await t.pumpAndSettle();
      expect(find.text('21.12.2026 – 27.12.2026'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-records')));
      expect(find.text('1 из 7 дн.'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('sleep delta wording covers less and same', (t) async {
      final lower = sleepJournal(300, 420);
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(lower, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-sleep')));
      expect(find.text('5 ч 00 мин · 3 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-sleep-delta')));
      expect(
        find.text('На 2 ч 00 мин меньше, чем неделей раньше'),
        findsOneWidget,
      );

      final same = sleepJournal(360, 360);
      await t.pumpWidget(
        MaterialApp(
          home: WeeklyPage(
            same,
            today,
            (action) => action(),
            key: const ValueKey('same'),
          ),
        ),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-sleep')));
      expect(find.text('6 ч 00 мин · 3 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-sleep-delta')));
      expect(find.text('Столько же, сколько неделей раньше'), findsOneWidget);
    });

    testWidgets('forecast marks today and a passed date', (t) async {
      final due = DateTime.utc(2027, 1, 15);
      final j = cycleJournal()..entries['2027-01-12'] = {'mood': 4};
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, due, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-forecast')));
      expect(find.text('По прогнозу месячные сегодня.'), findsOneWidget);

      final late = DateTime.utc(2027, 1, 17);
      await t.pumpWidget(
        MaterialApp(
          home: WeeklyPage(
            j,
            late,
            (action) => action(),
            key: const ValueKey('late'),
          ),
        ),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-forecast')));
      expect(
        find.text('Прогнозная дата уже прошла: 15.01.2027.'),
        findsOneWidget,
      );
    });

    testWidgets('ferritin reminder appears only within seven days', (t) async {
      final far = Journal()..partner = false;
      far.entries['2026-12-27'] = {'mood': 5};
      far.ferritin.followUpWeeks = 8;
      far.ferritin.addSupplement(
        const FerritinSupplement(
          id: 's2',
          drug: 'Iron 50',
          doseMg: 50,
          schedule: 'daily',
          time: '08:00',
          reminder: true,
          startedOn: '2026-12-01',
        ),
      );
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(far, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-fill')));
      expect(find.byKey(const ValueKey('weekly-ferritin')), findsNothing);

      final near = Journal()..partner = false;
      near.entries['2026-12-27'] = {'mood': 5};
      near.ferritin.followUpWeeks = 8;
      near.ferritin.addSupplement(
        const FerritinSupplement(
          id: 's3',
          drug: 'Iron 50',
          doseMg: 50,
          schedule: 'daily',
          time: '08:00',
          reminder: true,
          startedOn: '2026-11-08',
        ),
      );
      await t.pumpWidget(
        MaterialApp(
          home: WeeklyPage(
            near,
            today,
            (action) => action(),
            key: const ValueKey('near'),
          ),
        ),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-ferritin')));
      expect(
        find.text('Контрольный анализ ферритина: 03.01.2027 · Через 7 дн.'),
        findsOneWidget,
      );
    });

    testWidgets('single cycle day is shown as one day with its forecast', (
      t,
    ) async {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 12, 27), days: 1);
      j.entries['2026-12-27'] = {'mood': 4};
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-cycle-days')));
      expect(find.text('День цикла: 1'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-phase')));
      expect(find.text('Фаза: Менструация'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-forecast')));
      expect(
        find.text('По прогнозу месячные: 24.01.2027, через 28 дн.'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('week without ratings or sleep shows calm placeholders', (
      t,
    ) async {
      final sleepOnly = Journal()..partner = false;
      sleepOnly.entries['2026-12-21'] = {'sleepMinutes': 420};
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(sleepOnly, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-records')));
      expect(find.text('1 из 7 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-sleep')));
      expect(find.text('7 ч 00 мин · 1 дн.'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-habits')));
      expect(find.text('0 отметок'), findsOneWidget);
      await reveal(
        t,
        find.text('Оценок боли и настроения на этой неделе нет.'),
      );
      expect(find.byKey(const ValueKey('weekly-pain')), findsNothing);
      expect(find.byKey(const ValueKey('weekly-mood')), findsNothing);
      await reveal(t, find.text('Что может поддержать'));
      expect(
        find.textContaining('короткие заметки помогают замечать перемены'),
        findsOneWidget,
      );

      final moodOnly = Journal()..partner = false;
      moodOnly.entries['2026-12-22'] = {'mood': 4};
      await t.pumpWidget(
        MaterialApp(
          home: WeeklyPage(
            moodOnly,
            today,
            (action) => action(),
            key: const ValueKey('mood-only'),
          ),
        ),
      );
      await t.pumpAndSettle();
      await reveal(t, find.text('Сон'));
      await reveal(t, find.text('нет данных'));
      expect(find.text('нет данных'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('weekly-mood')));
      expect(
        find.text('Настроение: в среднем 4,0 из 5 · 1 дн.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('weekly-low-mood')), findsNothing);
      expect(find.byKey(const ValueKey('weekly-strong-pain')), findsNothing);

      final quiet = Journal()
        ..partner = false
        ..routines.clear();
      quiet.entries['2026-12-22'] = {'mood': 4};
      await t.pumpWidget(
        MaterialApp(
          home: WeeklyPage(
            quiet,
            today,
            (action) => action(),
            key: const ValueKey('quiet'),
          ),
        ),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-records')));
      expect(find.byKey(const ValueKey('weekly-habits')), findsNothing);
      expect(find.text('Привычки'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('overdue ferritin check shows on the current week only', (
      t,
    ) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-27'] = {'mood': 5};
      j.entries['2026-12-15'] = {'mood': 4};
      j.ferritin.followUpWeeks = 8;
      j.ferritin.addSupplement(
        const FerritinSupplement(
          id: 's4',
          drug: 'Iron 50',
          doseMg: 50,
          schedule: 'daily',
          time: '08:00',
          reminder: true,
          startedOn: '2026-10-01',
        ),
      );
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-ferritin')));
      expect(
        find.text(
          'Контрольный анализ ферритина: 26.11.2026 · Просрочен на 31 дн.',
        ),
        findsOneWidget,
      );
      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('weekly-offset-1')));
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('weekly-records')));
      expect(find.text('1 из 7 дн.'), findsOneWidget);
      final scroll = find.byKey(const ValueKey('weekly-scroll'));
      for (var i = 0; i < 10; i++) {
        await t.drag(scroll, const Offset(0, -400));
        await t.pumpAndSettle();
      }
      expect(find.byKey(const ValueKey('weekly-ferritin')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'English mode covers empty weeks, single cycle day and bare week',
      (t) async {
        english = true;
        final empty = Journal()..partner = false;
        await t.pumpWidget(
          MaterialApp(home: WeeklyPage(empty, today, (action) => action())),
        );
        await t.pumpAndSettle();
        expect(find.text('Weekly review'), findsOneWidget);
        expect(find.text('No entries for this week yet'), findsOneWidget);
        expect(find.text('Log today'), findsOneWidget);
        expectNoCyrillic(t);
        await t.tap(find.byKey(const ValueKey('weekly-offset-1')));
        await t.pumpAndSettle();
        expect(find.text('No entries for the previous week'), findsOneWidget);
        expect(find.text('Show this week'), findsOneWidget);
        expectNoCyrillic(t);

        final single = Journal()..partner = false;
        addPeriod(single, DateTime.utc(2026, 12, 27), days: 1);
        single.entries['2026-12-27'] = {'mood': 4};
        await t.pumpWidget(
          MaterialApp(
            home: WeeklyPage(
              single,
              today,
              (action) => action(),
              key: const ValueKey('english-single'),
            ),
          ),
        );
        await t.pumpAndSettle();
        expectNoCyrillic(t);
        await reveal(t, find.byKey(const ValueKey('weekly-records')));
        expectNoCyrillic(t);
        await reveal(t, find.byKey(const ValueKey('weekly-cycle-days')));
        expectNoCyrillic(t);
        expect(find.text('Cycle day: 1'), findsOneWidget);
        await reveal(t, find.byKey(const ValueKey('weekly-forecast')));
        expectNoCyrillic(t);
        expect(
          find.text('Period forecast: 24 Jan 2027, in 28 d'),
          findsOneWidget,
        );
        await reveal(t, find.text('What may help'));
        expectNoCyrillic(t);

        final bare = Journal()..partner = false;
        bare.entries['2026-12-21'] = {'sleepMinutes': 420};
        bare.ferritin.followUpWeeks = 8;
        bare.ferritin.addSupplement(
          const FerritinSupplement(
            id: 's5',
            drug: 'Iron 50',
            doseMg: 50,
            schedule: 'daily',
            time: '08:00',
            reminder: true,
            startedOn: '2026-10-01',
          ),
        );
        await t.pumpWidget(
          MaterialApp(
            home: WeeklyPage(
              bare,
              today,
              (action) => action(),
              key: const ValueKey('english-bare'),
            ),
          ),
        );
        await t.pumpAndSettle();
        expectNoCyrillic(t);
        await reveal(t, find.byKey(const ValueKey('weekly-records')));
        expectNoCyrillic(t);
        await reveal(t, find.text('No pain or mood ratings this week.'));
        expectNoCyrillic(t);
        await reveal(t, find.text('What may help'));
        expectNoCyrillic(t);
        expect(find.textContaining('Write down what you feel'), findsOneWidget);
        await reveal(t, find.byKey(const ValueKey('weekly-ferritin')));
        expectNoCyrillic(t);
        expect(find.textContaining('Overdue by 31 days'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );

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
        MaterialApp(home: WeeklyPage(empty, today, (action) => action())),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final scroll = find.byKey(const ValueKey('weekly-scroll'));
      for (var i = 0; i < 6; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'empty drag $i');
      }

      final j = fullJournal();
      await t.pumpWidget(
        MaterialApp(
          home: WeeklyPage(
            j,
            today,
            (action) => action(),
            key: const ValueKey('full'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (var i = 0; i < 26; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'full drag $i');
      }
      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('weekly-offset-1')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (var i = 0; i < 10; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'previous drag $i');
      }
    });

    testWidgets('English mode leaves no Russian text in the review', (t) async {
      english = true;
      final j = fullJournal();
      await t.pumpWidget(
        MaterialApp(home: WeeklyPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      void check() => expectNoCyrillic(t);
      expect(find.text('Weekly review'), findsOneWidget);
      check();
      final scroll = find.byKey(const ValueKey('weekly-scroll'));
      for (var i = 0; i < 24; i++) {
        await t.drag(scroll, const Offset(0, -400));
        await t.pumpAndSettle();
        check();
      }
      await scrollToTop(t);
      await t.tap(find.byKey(const ValueKey('weekly-offset-1')));
      await t.pumpAndSettle();
      check();
      for (var i = 0; i < 20; i++) {
        await t.drag(scroll, const Offset(0, -400));
        await t.pumpAndSettle();
        check();
      }
    });

    testWidgets('analysis tab opens the weekly review tile', (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      await t.tap(find.text('Анализ').last);
      await t.pumpAndSettle();
      final list = find.byKey(const ValueKey((false, 2)));
      expect(list, findsOneWidget);
      final tile = find.byKey(const ValueKey('open-weekly'));
      await t.dragUntilVisible(tile, list, const Offset(0, -260));
      await t.pumpAndSettle();
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('weekly-scroll')), findsOneWidget);
      expect(find.text('Недельный обзор'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
