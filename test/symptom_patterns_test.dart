import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/diary.dart' show EntryPage;
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/main.dart';
import 'package:nearher/symptom_patterns.dart';
import 'package:nearher/symptom_patterns_ui.dart';
import 'package:nearher/weekly.dart' show phaseOn;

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
  j.entries['2026-12-21'] = {
    'pms': ['cramps', 'fatigue'],
    'pain': 5,
    'mood': 2,
  };
  j.entries['2026-12-22'] = {
    'pms': ['cramps'],
    'pain': 4,
    'mood': 3,
  };
  j.entries['2026-12-23'] = {
    'pms': ['cramps', 'headache'],
    'pain': 2,
    'mood': 4,
  };
  j.entries['2026-12-24'] = {
    'pms': ['fatigue'],
    'mood': 2,
  };
  j.entries['2026-12-25'] = {
    'pms': ['headache', 'fatigue', 'bloating'],
  };
  j.entries['2026-12-26'] = {
    'pms': ['headache'],
    'pain': 3,
    'mood': 1,
  };
  j.entries['2026-12-06'] = {
    'pms': ['irritable'],
    'pain': 5,
  };
  j.entries['2026-12-10'] = {
    'pms': ['sleep'],
    'mood': 2,
  };
  j.entries['2026-11-10'] = {
    'pms': ['bloating', 'headache'],
  };
  j.entries['2026-11-15'] = {
    'pms': ['bloating'],
    'pain': 4,
  };
  j.entries['2026-11-20'] = {
    'pms': ['fatigue', 'breast'],
  };
  j.entries['2026-10-31'] = {
    'pms': ['fatigue'],
  };
  return j;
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

Future<void> reveal(
  WidgetTester t,
  Finder finder, {
  double delta = 240,
  int maxScrolls = 80,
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

Future<void> scrollToTop(WidgetTester t, Finder target) async {
  await t.dragUntilVisible(
    target,
    find.byKey(const ValueKey('patterns-scroll')),
    const Offset(0, 400),
  );
  await t.pumpAndSettle();
}

void main() {
  tearDown(() => english = false);

  group('SymptomPatterns model', () {
    test('empty journal has no patterns', () {
      final j = Journal()..partner = false;
      final p = SymptomPatterns(j, today);
      expect(p.empty, isTrue);
      expect(p.symptoms, isEmpty);
      expect(p.phaseNotes, isEmpty);
      expect(p.markedTotal, 0);
      expect(p.daysWithSymptoms, 0);
      expect(p.daysWithPhase, 0);
      expect(p.hasPhaseContext, isFalse);
    });

    test('symptoms without cycle history stay in the unknown phase', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {
        'pms': ['fatigue', 'cramps'],
        'pain': 5,
        'mood': 1,
      };
      final p = SymptomPatterns(j, today);
      expect(p.empty, isFalse);
      expect(p.symptoms.map((s) => s.id).toList(), [
        'pms:fatigue',
        'pms:cramps',
        'pain',
        'mood',
      ]);
      expect(p.markedTotal, 4);
      expect(p.daysWithSymptoms, 1);
      expect(p.daysWithPhase, 0);
      expect(p.hasPhaseContext, isFalse);
      expect(p.phaseNotes, isEmpty);
      for (final s in p.symptoms) {
        expect(s.total, 1);
        expect(s.phasedTotal, 0);
        expect(s.unphased, 1);
        expect(s.topPhases, isEmpty);
        expect(s.countIn('unknown'), 1);
        expect(s.allDays, [DateTime.utc(2026, 12, 21)]);
      }
      expect(p.symptoms.first.label, 'Усталость');
      expect(p.symptoms.last.label, 'Низкое настроение');
    });

    test('classifies phases, applies thresholds and keeps stable order', () {
      final j = cycleJournal();
      final rhythm = j.rhythm(today);
      expect(phaseOn(date('2026-10-31'), rhythm), 'unknown');
      expect(phaseOn(date('2026-11-10'), rhythm), 'follicular');
      expect(phaseOn(date('2026-11-15'), rhythm), 'ovulation');
      expect(phaseOn(date('2026-11-20'), rhythm), 'luteal');
      expect(phaseOn(date('2026-12-06'), rhythm), 'ovulation');
      expect(phaseOn(date('2026-12-10'), rhythm), 'luteal');
      expect(phaseOn(date('2026-12-21'), rhythm), 'menstrual');
      expect(phaseOn(date('2026-12-26'), rhythm), 'follicular');

      final p = SymptomPatterns(j, today);
      expect(p.symptoms.map((s) => s.id).toList(), [
        'pms:fatigue',
        'pms:headache',
        'pain',
        'mood',
        'pms:bloating',
        'pms:cramps',
        'pms:sleep',
        'pms:breast',
        'pms:irritable',
      ]);
      expect(p.markedTotal, 26);
      expect(p.daysWithSymptoms, 12);
      expect(p.daysWithPhase, 11);
      expect(p.hasPhaseContext, isTrue);

      final fatigue = p.symptoms.first;
      expect(fatigue.label, 'Усталость');
      expect(fatigue.total, 5);
      expect(fatigue.phasedTotal, 4);
      expect(fatigue.unphased, 1);
      expect(fatigue.countIn('menstrual'), 3);
      expect(fatigue.countIn('luteal'), 1);
      expect(fatigue.allDays, [
        DateTime.utc(2026, 10, 31),
        DateTime.utc(2026, 11, 20),
        DateTime.utc(2026, 12, 21),
        DateTime.utc(2026, 12, 24),
        DateTime.utc(2026, 12, 25),
      ]);
      expect(fatigue.topPhases, ['menstrual']);
      expect(fatigue.tied, isFalse);

      final headache = p.symptoms[1];
      expect(headache.total, 4);
      expect(headache.countIn('menstrual'), 2);
      expect(headache.countIn('follicular'), 2);
      expect(headache.topPhases, ['menstrual', 'follicular']);
      expect(headache.tied, isTrue);

      final low = p.symptoms[3];
      expect(low.id, 'mood');
      expect(low.label, 'Низкое настроение');
      expect(low.topPhases, ['menstrual']);

      final bloating = p.symptoms[4];
      expect(bloating.topPhases, ['menstrual', 'follicular', 'ovulation']);
      expect(bloating.tied, isTrue);

      expect(p.phaseNotes.map((n) => n.phase).toList(), [
        'menstrual',
        'follicular',
        'ovulation',
        'luteal',
      ]);
      expect(p.phaseNotes[0].items, [('Усталость', 3), ('Спазмы', 3)]);
      expect(p.phaseNotes[1].items, [('Головная боль', 2), ('Вздутие', 1)]);
      expect(p.phaseNotes[2].items, [('Сильная боль', 2), ('Вздутие', 1)]);
      expect(p.phaseNotes[3].items, [
        ('Усталость', 1),
        ('Трудности со сном', 1),
      ]);
    });

    test('ignores bad dates, future days, wrong types and duplicates', () {
      final j = Journal()..partner = false;
      j.entries['bad-date'] = {
        'pms': ['fatigue'],
        'pain': 5,
        'mood': 1,
      };
      j.entries['2026-02-30'] = {
        'pms': ['fatigue'],
      };
      j.entries['2026-12-28'] = {
        'pms': ['fatigue'],
        'pain': 5,
        'mood': 1,
      };
      j.entries['2026-12-27'] = {
        'pms': ['fatigue', 'fatigue', 'unknown', 5, null],
        'pain': 3,
        'mood': 3,
      };
      j.entries['2026-12-26'] = {
        'pms': ['mood', 'mood'],
        'pain': '5',
        'mood': '1',
      };
      j.entries['2026-12-25'] = {'pms': 'fatigue', 'pain': 4, 'mood': 2};
      final p = SymptomPatterns(j, today);
      expect(p.symptoms.map((s) => s.id).toList(), [
        'pms:fatigue',
        'pms:mood',
        'pain',
        'mood',
      ]);
      expect(p.symptoms[0].label, 'Усталость');
      expect(p.symptoms[1].label, 'Перепады настроения');
      expect(p.symptoms[2].label, 'Сильная боль');
      expect(p.symptoms[3].label, 'Низкое настроение');
      expect(p.markedTotal, 4);
      expect(p.daysWithSymptoms, 3);
      expect(p.daysWithPhase, 0);
      expect(p.symptoms[0].allDays, [DateTime.utc(2026, 12, 27)]);
      expect(p.symptoms[1].allDays, [DateTime.utc(2026, 12, 26)]);
      expect(p.symptoms[2].allDays, [DateTime.utc(2026, 12, 25)]);
      expect(p.symptoms[3].allDays, [DateTime.utc(2026, 12, 25)]);
    });

    test('span window filters old days and validates its bound', () {
      final j = cycleJournal();
      final p30 = SymptomPatterns(j, today, span: 30);
      expect(p30.markedTotal, 19);
      expect(p30.daysWithSymptoms, 8);
      expect(p30.daysWithPhase, 8);
      expect(p30.symptoms.map((s) => s.id).toList(), [
        'mood',
        'pms:fatigue',
        'pms:headache',
        'pms:cramps',
        'pain',
        'pms:sleep',
        'pms:bloating',
        'pms:irritable',
      ]);
      final fatigue = p30.symptoms[1];
      expect(fatigue.total, 3);
      expect(fatigue.phasedTotal, 3);
      expect(fatigue.unphased, 0);
      expect(fatigue.topPhases, ['menstrual']);
      expect(p30.phaseNotes.map((n) => n.phase).toList(), [
        'menstrual',
        'follicular',
        'ovulation',
        'luteal',
      ]);

      final p90 = SymptomPatterns(j, today, span: 90);
      expect(p90.markedTotal, 26);
      expect(p90.daysWithSymptoms, 12);
      expect(p90.daysWithPhase, 11);

      final p180 = SymptomPatterns(j, today, span: 180);
      expect(p180.markedTotal, 26);

      expect(() => SymptomPatterns(j, today, span: 0), throwsArgumentError);
      expect(() => SymptomPatterns(j, today, span: -1), throwsArgumentError);

      final boundary = Journal()..partner = false;
      boundary.entries['2026-09-27'] = {
        'pms': ['fatigue'],
      };
      boundary.entries['2026-09-28'] = {
        'pms': ['fatigue'],
      };
      boundary.entries['2026-09-29'] = {
        'pms': ['fatigue'],
      };
      boundary.entries['2026-12-26'] = {
        'pms': ['fatigue'],
      };
      boundary.entries['2026-12-27'] = {
        'pms': ['fatigue'],
      };
      final all = SymptomPatterns(boundary, today);
      expect(all.markedTotal, 5);
      final window = SymptomPatterns(boundary, today, span: 90);
      expect(window.markedTotal, 3);
      expect(window.symptoms.single.allDays, [
        DateTime.utc(2026, 9, 29),
        DateTime.utc(2026, 12, 26),
        DateTime.utc(2026, 12, 27),
      ]);
      final one = SymptomPatterns(boundary, today, span: 1);
      expect(one.markedTotal, 1);
      expect(one.symptoms.single.allDays, [DateTime.utc(2026, 12, 27)]);
    });

    test('pauses hide phase context except recorded period days', () {
      final paused = cycleJournal()..paused = true;
      final p = SymptomPatterns(paused, today);
      expect(p.daysWithPhase, 5);
      final fatigue = p.symptoms.firstWhere((s) => s.id == 'pms:fatigue');
      expect(fatigue.total, 5);
      expect(fatigue.countIn('menstrual'), 3);
      expect(fatigue.countIn('unknown'), 2);
      expect(fatigue.topPhases, ['menstrual']);
      expect(p.phaseNotes.map((n) => n.phase).toList(), ['menstrual']);

      final dated = Journal()..partner = false;
      addPeriod(dated, DateTime.utc(2026, 12, 21));
      dated.pauseRanges.add(
        PauseRange(DateTime.utc(2026, 12, 27), DateTime.utc(2026, 12, 27)),
      );
      dated.entries['2026-12-23'] = {
        'pms': ['fatigue'],
      };
      dated.entries['2026-12-27'] = {
        'pms': ['fatigue'],
      };
      final d = SymptomPatterns(dated, today);
      expect(d.symptoms.single.countIn('menstrual'), 1);
      expect(d.symptoms.single.countIn('unknown'), 1);
      expect(d.daysWithPhase, 1);
    });

    test('SymptomPattern deduplicates and sorts days per phase', () {
      final s = SymptomPattern('x', 'X', {
        'luteal': [
          DateTime.utc(2026, 12, 24),
          DateTime.utc(2026, 12, 21),
          DateTime.utc(2026, 12, 24),
        ],
        'follicular': <DateTime>[],
      });
      expect(s.daysByPhase.keys, ['luteal']);
      expect(s.daysByPhase['luteal'], [
        DateTime.utc(2026, 12, 21),
        DateTime.utc(2026, 12, 24),
      ]);
      expect(s.total, 2);
      expect(s.topPhases, ['luteal']);
    });

    test('SymptomPattern separates known, unknown and custom phase keys', () {
      final s = SymptomPattern('x', 'X', {
        'luteal': [DateTime.utc(2026, 12, 24)],
        'menstrual': [DateTime.utc(2026, 12, 21)],
        'unknown': [DateTime.utc(2026, 10, 31)],
        'other': [DateTime.utc(2026, 11, 10)],
      });
      expect(s.total, 4);
      expect(s.phasedTotal, 2);
      expect(s.unphased, 1);
      expect(s.countIn('other'), 1);
      expect(s.topPhases, ['menstrual', 'luteal']);
      expect(s.tied, isTrue);
      expect(s.allDays, [
        DateTime.utc(2026, 10, 31),
        DateTime.utc(2026, 11, 10),
        DateTime.utc(2026, 12, 21),
        DateTime.utc(2026, 12, 24),
      ]);
      expect(() => s.daysByPhase['other'] = [], throwsUnsupportedError);
      expect(
        () => s.daysByPhase['luteal']!.add(DateTime.utc(2026, 12, 25)),
        throwsUnsupportedError,
      );
      expect(
        () => s.allDays.add(DateTime.utc(2026, 12, 25)),
        throwsUnsupportedError,
      );
    });

    test('counts only marked days when reporting known phases', () {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 11, 2));
      addPeriod(j, DateTime.utc(2026, 11, 30));
      addPeriod(j, DateTime.utc(2026, 12, 21));
      j.entries['2026-12-21'] = {
        'pms': ['fatigue'],
      };
      j.entries['2026-12-22'] = {'sleepMinutes': 430, 'mood': 5};
      j.entries['2026-10-31'] = {
        'pms': ['cramps'],
      };
      final p = SymptomPatterns(j, today);
      expect(p.markedTotal, 2);
      expect(p.daysWithSymptoms, 2);
      expect(p.daysWithPhase, 1);
      expect(p.hasPhaseContext, isTrue);
      expect(
        p.symptoms.map((s) => (s.id, s.countIn('menstrual'), s.unphased)),
        [('pms:fatigue', 1, 0), ('pms:cramps', 0, 1)],
      );

      final contextOnly = Journal()..partner = false;
      addPeriod(contextOnly, DateTime.utc(2026, 11, 2));
      addPeriod(contextOnly, DateTime.utc(2026, 11, 30));
      addPeriod(contextOnly, DateTime.utc(2026, 12, 21));
      contextOnly.entries['2026-12-22'] = {'sleepMinutes': 430};
      contextOnly.entries['2026-10-31'] = {
        'pms': ['fatigue'],
      };
      final c = SymptomPatterns(contextOnly, today);
      expect(c.markedTotal, 1);
      expect(c.daysWithSymptoms, 1);
      expect(c.daysWithPhase, 0);
      expect(c.hasPhaseContext, isFalse);
      expect(c.symptoms.single.unphased, 1);
    });

    test('accepts fractional pain and mood values at thresholds', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-27'] = {'pain': 4.0, 'mood': 2.0};
      j.entries['2026-12-26'] = {'pain': 3.9, 'mood': 2.1};
      j.entries['2026-12-25'] = {'pain': 4.5, 'mood': 1.5};
      final p = SymptomPatterns(j, today);
      expect(p.symptoms.map((s) => s.id).toList(), ['pain', 'mood']);
      expect(p.markedTotal, 4);
      expect(p.daysWithSymptoms, 2);
      expect(p.symptoms[0].allDays, [
        DateTime.utc(2026, 12, 25),
        DateTime.utc(2026, 12, 27),
      ]);
      expect(p.symptoms[1].allDays, [
        DateTime.utc(2026, 12, 25),
        DateTime.utc(2026, 12, 27),
      ]);
    });

    test('normalizes today to a civil day before filtering', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-27'] = {
        'pms': ['fatigue'],
      };
      j.entries['2026-12-28'] = {
        'pms': ['headache'],
      };
      final p = SymptomPatterns(j, DateTime(2026, 12, 27, 23, 59));
      expect(p.today, DateTime.utc(2026, 12, 27));
      expect(p.markedTotal, 1);
      expect(p.symptoms.single.id, 'pms:fatigue');
      expect(p.symptoms.single.allDays, [DateTime.utc(2026, 12, 27)]);
    });
  });

  group('SymptomPatternsPage', () {
    testWidgets('empty journal shows empty state and opens the diary', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(find.text('Паттерны симптомов'), findsOneWidget);
      expect(find.text('Пока нет отметок симптомов'), findsOneWidget);
      expect(find.byKey(const ValueKey('patterns-fill')), findsOneWidget);
      expect(find.byKey(const ValueKey('patterns-span-90')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('patterns-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('symptoms without a cycle stay unphased and open a day', (
      t,
    ) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {
        'pms': ['fatigue', 'cramps'],
        'pain': 5,
        'mood': 1,
      };
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('patterns-summary')));
      expect(find.text('4 отметки · 1 день'), findsOneWidget);
      expect(find.text('Дней с известной фазой цикла: 0'), findsOneWidget);
      await reveal(t, find.text('Фазы пока не определены'));
      expect(find.text('Фазы пока не определены'), findsOneWidget);
      expect(find.text('Что видно по фазам'), findsNothing);

      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      expect(
        find.descendant(of: tile, matching: find.text('Усталость')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.text('1 день')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.text('· фазы пока не определены'),
        ),
        findsOneWidget,
      );
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('pattern-pms:fatigue-phase-unknown')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.text('1 дн.')),
        findsOneWidget,
      );
      final day = find.byKey(
        const ValueKey('pattern-day-pms:fatigue-2026-12-21'),
      );
      await reveal(t, day);
      expect(
        find.descendant(of: day, matching: find.text('21.12.2026')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: day, matching: find.text('Пока мало данных')),
        findsOneWidget,
      );
      await t.tap(day);
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('full page shows overview, breakdown and day context', (
      t,
    ) async {
      final j = cycleJournal();
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('patterns-summary')));
      expect(find.text('26 отметок · 12 дней'), findsOneWidget);
      expect(find.text('Дней с известной фазой цикла: 11'), findsOneWidget);
      expect(find.text('Фазы пока не определены'), findsNothing);

      final menstrualNote = find.byKey(
        const ValueKey('pattern-note-menstrual'),
      );
      await reveal(t, menstrualNote);
      expect(
        find.descendant(of: menstrualNote, matching: find.text('Усталость')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: menstrualNote, matching: find.text('Спазмы')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: menstrualNote, matching: find.text('3 дн.')),
        findsNWidgets(2),
      );
      final ovulation = find.byKey(const ValueKey('pattern-note-ovulation'));
      await reveal(t, ovulation);
      expect(
        find.descendant(of: ovulation, matching: find.text('Вздутие')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: ovulation, matching: find.text('Сильная боль')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('pattern-note-luteal')), findsOneWidget);

      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      expect(
        find.descendant(of: tile, matching: find.text('5 дней')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.text('· чаще в фазе: Менструация'),
        ),
        findsOneWidget,
      );
      await t.tap(tile);
      await t.pumpAndSettle();
      final menstrual = find.byKey(
        const ValueKey('pattern-pms:fatigue-phase-menstrual'),
      );
      expect(menstrual, findsOneWidget);
      expect(
        find.descendant(of: menstrual, matching: find.text('3 дн.')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('pattern-pms:fatigue-phase-luteal')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('pattern-pms:fatigue-phase-unknown')),
        findsOneWidget,
      );
      final day = find.byKey(
        const ValueKey('pattern-day-pms:fatigue-2026-12-25'),
      );
      await reveal(t, day);
      expect(
        find.descendant(of: day, matching: find.text('25.12.2026')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: day,
          matching: find.text('День цикла 5 · Менструация'),
        ),
        findsOneWidget,
      );
      await t.tap(day);
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('known-phase entry without symptoms keeps the phases hint', (
      t,
    ) async {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 11, 2));
      addPeriod(j, DateTime.utc(2026, 11, 30));
      addPeriod(j, DateTime.utc(2026, 12, 21));
      j.entries['2026-12-22'] = {'sleepMinutes': 430, 'mood': 5};
      j.entries['2026-10-31'] = {
        'pms': ['fatigue'],
      };
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('patterns-summary')));
      expect(find.text('1 отметка · 1 день'), findsOneWidget);
      expect(find.text('Дней с известной фазой цикла: 0'), findsOneWidget);
      await reveal(t, find.text('Фазы пока не определены'));
      expect(find.text('Фазы пока не определены'), findsOneWidget);
      expect(find.text('Что видно по фазам'), findsNothing);
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      expect(
        find.descendant(
          of: tile,
          matching: find.text('· фазы пока не определены'),
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('mixed phased and unphased days keep a separated subtitle', (
      t,
    ) async {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 11, 2));
      addPeriod(j, DateTime.utc(2026, 11, 30));
      addPeriod(j, DateTime.utc(2026, 12, 21));
      j.entries['2026-12-21'] = {
        'pms': ['fatigue'],
      };
      j.entries['2026-10-31'] = {
        'pms': ['fatigue'],
      };
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      expect(
        find.descendant(of: tile, matching: find.text('2 дня')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.text('· чаще в фазе: Менструация'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tile, matching: find.text('Менструация')),
        findsNothing,
      );
      await t.tap(tile);
      await t.pumpAndSettle();
      final menstrual = find.byKey(
        const ValueKey('pattern-pms:fatigue-phase-menstrual'),
      );
      final unknown = find.byKey(
        const ValueKey('pattern-pms:fatigue-phase-unknown'),
      );
      expect(menstrual, findsOneWidget);
      expect(unknown, findsOneWidget);
      expect(
        find.descendant(of: menstrual, matching: find.text('1 дн.')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: unknown, matching: find.text('1 дн.')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('day rows span the tile and line up with its title', (t) async {
      final j = cycleJournal();
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      final title = find.descendant(of: tile, matching: find.text('Усталость'));
      final titleLeft = t.getRect(title).left;
      await t.tap(tile);
      await t.pumpAndSettle();
      final breakdown = find.byKey(
        const ValueKey('pattern-pms:fatigue-phase-menstrual'),
      );
      await reveal(t, breakdown);
      final breakdownRect = t.getRect(breakdown);
      final day = find.byKey(
        const ValueKey('pattern-day-pms:fatigue-2026-12-24'),
      );
      await reveal(t, day);
      final dayRect = t.getRect(day);
      expect(dayRect.left, closeTo(titleLeft, 0.01));
      expect(dayRect.left, closeTo(breakdownRect.left, 0.01));
      expect(dayRect.width, closeTo(breakdownRect.width, 0.01));
      expect(dayRect.height, greaterThanOrEqualTo(48));
      final dayText = find.descendant(
        of: day,
        matching: find.text('24.12.2026'),
      );
      expect(t.getRect(dayText).left, closeTo(titleLeft, 0.01));
      expect(t.takeException(), isNull);
    });

    testWidgets('period chips and symptom tile meet 48dp tap targets', (
      t,
    ) async {
      final j = cycleJournal();
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      final span90 = find.byKey(const ValueKey('patterns-span-90'));
      final fill = find.byKey(const ValueKey('patterns-fill'));
      expect(t.getSize(span90).height, greaterThanOrEqualTo(48));
      expect(t.getSize(fill).height, greaterThanOrEqualTo(48));
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      expect(t.getSize(tile).height, greaterThanOrEqualTo(48));
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'editing a day from a tile confirms the save and keeps it open',
      (t) async {
        final j = cycleJournal();
        await t.pumpWidget(
          MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
        );
        await t.pumpAndSettle();
        final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
        await reveal(t, tile);
        await t.tap(tile);
        await t.pumpAndSettle();
        final day = find.byKey(
          const ValueKey('pattern-day-pms:fatigue-2026-12-24'),
        );
        await reveal(t, day);
        await t.tap(day);
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsOneWidget);
        await t.tap(find.text('Сохранить запись'));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsNothing);
        expect(find.byType(SnackBar), findsNothing);
        expect(j.entries['2026-12-24'], {
          'pms': ['fatigue'],
          'mood': 2,
        });
        expect(
          find.byKey(const ValueKey('pattern-pms:fatigue-phase-menstrual')),
          findsOneWidget,
        );

        await reveal(t, day);
        await t.tap(day);
        await t.pumpAndSettle();
        await reveal(t, find.byKey(const ValueKey('pms-panel')));
        await t.tap(find.byKey(const ValueKey('pms-panel')));
        await t.pumpAndSettle();
        await reveal(t, find.text('Усталость'));
        await t.tap(find.text('Усталость'));
        await t.pumpAndSettle();
        await t.tap(find.text('Сохранить запись'));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsNothing);
        expect(j.entries['2026-12-24'], {'mood': 2});
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text('Запись сохранена'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('pattern-pms:fatigue-phase-menstrual')),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      },
    );

    testWidgets(
      'fill today confirms only real changes and clears the notice on chip change',
      (t) async {
        final j = cycleJournal();
        await t.pumpWidget(
          MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
        );
        await t.pumpAndSettle();
        final fill = find.byKey(const ValueKey('patterns-fill'));
        await t.tap(fill);
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsOneWidget);
        await reveal(t, find.text('Сохранить запись'));
        await t.tap(find.text('Сохранить запись'));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsNothing);
        expect(find.byKey(const ValueKey('patterns-saved')), findsNothing);
        await reveal(t, find.byKey(const ValueKey('patterns-summary')));
        expect(find.text('26 отметок · 12 дней'), findsOneWidget);

        await scrollToTop(t, fill);
        await t.tap(fill);
        await t.pumpAndSettle();
        await reveal(t, find.byKey(const ValueKey('pms-panel')));
        await t.tap(find.byKey(const ValueKey('pms-panel')));
        await t.pumpAndSettle();
        await reveal(t, find.text('Усталость'));
        await t.tap(find.text('Усталость'));
        await t.pumpAndSettle();
        await reveal(t, find.text('Сохранить запись'));
        await t.tap(find.text('Сохранить запись'));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsNothing);
        expect(j.entries['2026-12-27']?['pms'], ['fatigue']);
        expect(find.byKey(const ValueKey('patterns-saved')), findsOneWidget);
        expect(find.text('Запись сохранена'), findsOneWidget);
        await reveal(t, find.byKey(const ValueKey('patterns-summary')));
        expect(find.text('27 отметок · 13 дней'), findsOneWidget);
        expect(find.text('Дней с известной фазой цикла: 12'), findsOneWidget);

        final span90 = find.byKey(const ValueKey('patterns-span-90'));
        await scrollToTop(t, span90);
        await t.tap(span90);
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('patterns-saved')), findsNothing);
        expect(t.widget<ChoiceChip>(span90).selected, isTrue);
        expect(find.text('27 отметок · 13 дней'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('removing the last symptom mark returns to the empty state', (
      t,
    ) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {
        'pms': ['fatigue'],
      };
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      final day = find.byKey(
        const ValueKey('pattern-day-pms:fatigue-2026-12-21'),
      );
      await reveal(t, day);
      await t.tap(day);
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('pms-panel')));
      await t.tap(find.byKey(const ValueKey('pms-panel')));
      await t.pumpAndSettle();
      await reveal(t, find.text('Усталость'));
      await t.tap(find.text('Усталость'));
      await t.pumpAndSettle();
      await reveal(t, find.text('Сохранить запись'));
      await t.tap(find.text('Сохранить запись'));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsNothing);
      expect(j.entries['2026-12-21'], isNull);
      expect(find.text('Пока нет отметок симптомов'), findsOneWidget);
      expect(find.byKey(const ValueKey('pattern-pms:fatigue')), findsNothing);
      expect(find.byKey(const ValueKey('patterns-summary')), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Запись сохранена'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('period chips filter old marks and show the empty period', (
      t,
    ) async {
      final j = Journal()..partner = false;
      j.entries['2026-08-01'] = {
        'pms': ['fatigue'],
      };
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      final span90 = find.byKey(const ValueKey('patterns-span-90'));
      final span180 = find.byKey(const ValueKey('patterns-span-180'));
      final spanAll = find.byKey(const ValueKey('patterns-span-all'));
      expect(t.widget<ChoiceChip>(spanAll).selected, isTrue);
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      expect(tile, findsOneWidget);

      await scrollToTop(t, span90);
      await t.tap(span90);
      await t.pumpAndSettle();
      expect(t.widget<ChoiceChip>(span90).selected, isTrue);
      expect(t.widget<ChoiceChip>(spanAll).selected, isFalse);
      expect(find.text('За этот период отметок симптомов нет'), findsOneWidget);
      expect(find.byKey(const ValueKey('patterns-fill')), findsNothing);
      await t.tap(find.byKey(const ValueKey('patterns-show-all')));
      await t.pumpAndSettle();
      expect(t.widget<ChoiceChip>(spanAll).selected, isTrue);
      await reveal(t, tile);
      expect(tile, findsOneWidget);

      await scrollToTop(t, span180);
      await t.tap(span180);
      await t.pumpAndSettle();
      expect(t.widget<ChoiceChip>(span180).selected, isTrue);
      expect(t.widget<ChoiceChip>(spanAll).selected, isFalse);
      await reveal(t, tile);
      expect(tile, findsOneWidget);

      await scrollToTop(t, span90);
      await t.tap(span90);
      await t.pumpAndSettle();
      expect(t.widget<ChoiceChip>(span90).selected, isTrue);
      expect(t.widget<ChoiceChip>(span180).selected, isFalse);
      expect(find.text('За этот период отметок симптомов нет'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('English mode covers the full page without Cyrillic', (
      t,
    ) async {
      english = true;
      final j = cycleJournal();
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(find.text('Symptom patterns'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('patterns-summary')));
      expect(find.text('26 marks · 12 days'), findsOneWidget);
      expect(find.text('Days with a known cycle phase: 11'), findsOneWidget);
      expectNoCyrillic(t);
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.text('Cycle day 5 · Period'), findsOneWidget);
      expectNoCyrillic(t);
      final headache = find.byKey(const ValueKey('pattern-pms:headache'));
      await reveal(t, headache);
      expect(
        find.descendant(
          of: headache,
          matching: find.text('· evenly split: Period, Follicular phase'),
        ),
        findsOneWidget,
      );
      expectNoCyrillic(t);
      final scroll = find.byKey(const ValueKey('patterns-scroll'));
      for (var i = 0; i < 22; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expectNoCyrillic(t);
      }
      expect(
        find.text(
          'Patterns are built from your records on this device. Overlapping with a phase does not prove the cause of a symptom and is not a substitute for consulting a doctor.',
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('English mode translates empty, period and saved states', (
      t,
    ) async {
      english = true;
      final empty = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(empty, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(find.text('No symptom marks yet'), findsOneWidget);
      expect(find.text('Log today'), findsOneWidget);
      expectNoCyrillic(t);

      final old = Journal()..partner = false;
      old.entries['2026-08-01'] = {
        'pms': ['fatigue'],
      };
      await t.pumpWidget(
        MaterialApp(
          home: SymptomPatternsPage(
            old,
            today,
            (a) => a(),
            key: const ValueKey('english-old'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('1 mark · 1 day'), findsOneWidget);
      final oldTile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, oldTile);
      expect(find.text('· phases not determined yet'), findsOneWidget);
      expectNoCyrillic(t);
      final oldSpan90 = find.byKey(const ValueKey('patterns-span-90'));
      await scrollToTop(t, oldSpan90);
      await t.tap(oldSpan90);
      await t.pumpAndSettle();
      expect(find.text('No symptom marks in this period'), findsOneWidget);
      expect(find.text('Show all time'), findsOneWidget);
      expectNoCyrillic(t);
      await t.tap(find.byKey(const ValueKey('patterns-show-all')));
      await t.pumpAndSettle();
      await reveal(t, oldTile);
      expect(oldTile, findsOneWidget);
      expectNoCyrillic(t);

      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 11, 2));
      addPeriod(j, DateTime.utc(2026, 11, 30));
      addPeriod(j, DateTime.utc(2026, 12, 21));
      j.entries['2026-12-21'] = {
        'pms': ['cramps'],
      };
      await t.pumpWidget(
        MaterialApp(
          home: SymptomPatternsPage(
            j,
            today,
            (a) => a(),
            key: const ValueKey('english-save'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('1 mark · 1 day'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('patterns-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('pms-panel')));
      await t.tap(find.byKey(const ValueKey('pms-panel')));
      await t.pumpAndSettle();
      await reveal(t, find.text('Fatigue'));
      await t.tap(find.text('Fatigue'));
      await t.pumpAndSettle();
      await reveal(t, find.text('Save entry'));
      await t.tap(find.text('Save entry'));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsNothing);
      expect(j.entries['2026-12-27']?['pms'], ['fatigue']);
      expect(find.byKey(const ValueKey('patterns-saved')), findsOneWidget);
      expect(find.text('Entry saved'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('patterns-summary')));
      expect(find.text('2 marks · 2 days'), findsOneWidget);
      expect(find.text('Days with a known cycle phase: 2'), findsOneWidget);
      final fatigueTile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, fatigueTile);
      expect(
        find.descendant(of: fatigueTile, matching: find.text('1 day')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: fatigueTile,
          matching: find.text('Follicular phase'),
        ),
        findsOneWidget,
      );
      expectNoCyrillic(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('English day edit confirms the save without Cyrillic', (
      t,
    ) async {
      english = true;
      final j = cycleJournal();
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      final day = find.byKey(
        const ValueKey('pattern-day-pms:fatigue-2026-12-24'),
      );
      await reveal(t, day);
      await t.tap(day);
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('pms-panel')));
      await t.tap(find.byKey(const ValueKey('pms-panel')));
      await t.pumpAndSettle();
      await reveal(t, find.text('Fatigue'));
      await t.tap(find.text('Fatigue'));
      await t.pumpAndSettle();
      await reveal(t, find.text('Save entry'));
      await t.tap(find.text('Save entry'));
      await t.pumpAndSettle();
      expect(j.entries['2026-12-24'], {'mood': 2});
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Entry saved'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('pattern-pms:fatigue-phase-menstrual')),
        findsOneWidget,
      );
      expectNoCyrillic(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('English empty state logs today and shows the saved notice', (
      t,
    ) async {
      english = true;
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: SymptomPatternsPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(find.text('No symptom marks yet'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('patterns-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('pms-panel')));
      await t.tap(find.byKey(const ValueKey('pms-panel')));
      await t.pumpAndSettle();
      await reveal(t, find.text('Fatigue'));
      await t.tap(find.text('Fatigue'));
      await t.pumpAndSettle();
      await reveal(t, find.text('Save entry'));
      await t.tap(find.text('Save entry'));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsNothing);
      expect(j.entries['2026-12-27']?['pms'], ['fatigue']);
      expect(find.byKey(const ValueKey('patterns-saved')), findsOneWidget);
      expect(find.text('Entry saved'), findsOneWidget);
      await reveal(t, find.byKey(const ValueKey('patterns-summary')));
      expect(find.text('1 mark · 1 day'), findsOneWidget);
      expect(find.text('Days with a known cycle phase: 0'), findsOneWidget);
      await reveal(t, find.text('Phases are not determined yet'));
      expect(find.text('Phases are not determined yet'), findsOneWidget);
      final tile = find.byKey(const ValueKey('pattern-pms:fatigue'));
      await reveal(t, tile);
      expect(
        find.descendant(of: tile, matching: find.text('1 day')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tile,
          matching: find.text('· phases not determined yet'),
        ),
        findsOneWidget,
      );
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
        MaterialApp(home: SymptomPatternsPage(empty, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final scroll = find.byKey(const ValueKey('patterns-scroll'));
      for (var i = 0; i < 6; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'empty drag $i');
      }

      final j = cycleJournal();
      await t.pumpWidget(
        MaterialApp(
          home: SymptomPatternsPage(
            j,
            today,
            (a) => a(),
            key: const ValueKey('compact-full'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await reveal(t, find.byKey(const ValueKey('pattern-pms:fatigue')));
      await t.tap(find.byKey(const ValueKey('pattern-pms:fatigue')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      for (var i = 0; i < 26; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'full drag $i');
      }
    });

    testWidgets('analysis tab opens the symptom patterns tile', (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      await t.tap(find.text('Анализ').last);
      await t.pumpAndSettle();
      final list = find.byKey(const ValueKey((false, 2)));
      expect(list, findsOneWidget);
      final tile = find.byKey(const ValueKey('open-symptom-patterns'));
      await t.dragUntilVisible(tile, list, const Offset(0, -260));
      await t.pumpAndSettle();
      expect(find.text('Как отметки связаны с фазами цикла'), findsOneWidget);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('patterns-scroll')), findsOneWidget);
      expect(find.text('Паттерны симптомов'), findsOneWidget);
      expect(find.text('Пока нет отметок симптомов'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
