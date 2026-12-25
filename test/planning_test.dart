import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/planning.dart';
import 'package:nearher/planner_ui.dart';
import 'package:nearher/main.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/transfer.dart';
import 'package:nearher/backup.dart';

void main() {
  test('Drip skips spotting and excluded records, no invented gap marks', () {
    final text = jsonEncode({
      'cycleDays': [
        {
          'date': '2026-01-01',
          'bleeding': {'value': 'medium'},
        },
        {
          'date': '2026-01-02',
          'bleeding': {'value': 0},
        },
        {
          'date': '2026-01-03',
          'bleeding': {'value': 1},
        },
        {
          'date': '2026-01-04',
          'bleeding': {'value': 2, 'exclude': true},
        },
      ],
    });
    final p = CycleImport(text, Journal(), DateTime.utc(2026, 12, 25));
    expect(p.additions, {'2026-01-01', '2026-01-03'});
    expect(p.source.ignored, 2);
  });
  test('Clue import ignores mood, spotting and duplicates', () {
    final p = CycleImport(
      'date,category,value\n2026-01-01,period,heavy\n2026-01-01,period,medium\n2026-01-02,mood,happy\n2026-01-03,period,spotting',
      Journal(),
      DateTime.utc(2026, 12, 25),
    );
    expect(p.additions, {'2026-01-01'});
    expect(p.source.repeated, 1);
  });
  test('Flo variants retain known days only', () {
    for (final item in {
      '"Period Start Date","Period End Date"\n"2026-01-05","2026-01-09"': 5,
      'start_date;period_length\n10.01.2026;4': 4,
      'period_start\n2026-04-01': 1,
      'Date,Event\n2026-01-01,period_start\n2026-01-30,period_start': 2,
    }.entries) {
      final p = CycleImport(item.key, Journal(), DateTime.utc(2026, 12, 25));
      expect(p.additions.length, item.value);
    }
  });
  test('Backtest uses only older completed intervals and skips exclusions', () {
    final today = DateTime.utc(2026, 12, 25);
    final starts = [
      0,
      30,
      58,
      84,
    ].map((n) => iso(today.subtract(Duration(days: n)))).toList();
    final r = Rhythm(starts, today);
    expect(Projection(r).checks.map((c) => c.error), [3, 2]);
    expect(
      Projection(Rhythm(starts, today, excluded: {starts[2]}))
          .checks
          .single
          .error,
      4,
    );
    expect(Projection(Rhythm(starts, today, paused: true)).checks, isEmpty);
  });
  test(
    'Personal archive round trip with separate key and no device lock',
    () async {
      final journal = Journal()
        ..partner = false
        ..deviceLock = true
        ..example(DateTime.utc(2026, 12, 25));
      journal.notes.add('private-test-message');
      journal.dates['test'] = '2027-01-01';
      final code = await backupCode();
      final sealed = await sealJournal(journal, code);
      expect(sealed.contains('private-test-message'), false);
      expect(sealed.contains(code), false);
      final restored = await unsealJournal(sealed, code);
      expect(restored.deviceLock, false);
      expect(restored.days, journal.days);
      expect(restored.entries, journal.entries);
      expect(restored.notes, journal.notes);
      expect(restored.dates, journal.dates);
      await expectLater(
        unsealJournal(sealed, await backupCode()),
        throwsA(anything),
      );
      expect(() => Snapshot.parse(sealed), throwsFormatException);
      await expectLater(
        sealJournal(Journal()..partner = true, code),
        throwsFormatException,
      );
    },
  );
  final today = DateTime.utc(2026, 12, 25);
  test('Calendar math across new year, leap year and plural forms', () {
    expect(relativeDay(DateTime.utc(2027, 1, 6), today), 'Через 12 дней');
    expect(relativeDay(DateTime.utc(2027, 1, 15), today), 'Через 21 день');
    expect(
      relativeDay(DateTime.utc(2024, 3, 1), DateTime.utc(2024, 2, 28)),
      'Через 2 дня',
    );
    expect(
      freshness(today, today.add(const Duration(days: 2))),
      contains('обновить'),
    );
  });
  test('Manual status wins over the phase', () {
    expect(tip('want_silence', 'menstrual'), tip('want_silence', 'ovulation'));
    expect(tip('low_energy', 'unknown'), contains('важное'));
  });
  test('Trip, range and pause', () {
    final j = Journal()..example(today);
    final p = Projection(j.rhythm(today));
    expect(p.margin, 1);
    expect(p.weighted, 29);
    expect(p.duration, 5);
    expect(p.at(DateTime.utc(2027, 1, 6))?.day, 1);
    expect(p.forecast(DateTime.utc(2027, 1, 10)), true);
    expect(p.forecast(DateTime.utc(2027, 1, 11)), false);
    j.paused = true;
    expect(Projection(j.rhythm(today)).at(today), isNull);
    expect(Projection(Rhythm(['2026-10-10'], today)).at(today), isNull);
  });
  test(
    'Dates, notes and checklist are local, role-separated, absent from QR',
    () {
      final j = Journal()..example(today);
      j.dates['private-owner'] = '2027-01-02';
      j.partnerDates['private-partner'] = '2026-12-26';
      j.notes.add('private-note');
      j.packed.add('private-item');
      final restored = Journal.read(jsonEncode(j.json()));
      expect(restored.dates.length, 1);
      expect(restored.partnerDates.length, 1);
      expect(
        upcoming(restored.partnerDates, today).first.key,
        'private-partner',
      );
      expect(
        Snapshot.make(restored.rhythm(today), null, {
          'phase',
          'dates',
        }, today).contains('private'),
        false,
      );
    },
  );
  test('Cycle import preview, conflicts and exclusions without writing', () {
    final j = Journal()..days.add('2026-11-09');
    final p = CycleImport(
      'startDate;periodLength;excludeFromPrediction\n2026-11-09;1;false\n2026-11-10;2;true\n2026-10-01;4;true',
      j,
      today,
    );
    expect(p.conflicts, 1);
    expect(p.duplicates, 1);
    expect(p.additions.length, 4);
    expect(p.excluded, {'2026-10-01'});
    expect(j.days.length, 1);
    final full = Journal()..example(today);
    expect(
      CycleImport(cycleCsv(full.rhythm(today)), Journal(), today).additions,
      full.days,
    );
  });
  test(
    'Legacy JSON accepts cycles only and fails closed for invalid imports',
    () {
      final j = Journal();
      final raw = jsonEncode({
        'version': 1,
        'cycles': [
          {'startDate': '2026-10-01', 'cycleLength': 28, 'periodLength': 4},
        ],
        'theme': 'other',
      });
      expect(CycleImport(raw, j, today).additions.length, 4);
      for (final text in [
        raw.replaceFirst('2026-10-01', '2027-10-01'),
        raw.replaceFirst('2026-10-01', '2026-02-30'),
        '{}',
        'startDate,periodLength\n2026-06-01,-2',
      ]) {
        expect(() => CycleImport(text, j, today), throwsFormatException);
      }
      expect(j.days, isEmpty);
    },
  );
  testWidgets(
    'Future date opens packing list, stores item without marking bleeding',
    (tester) async {
      final j = Journal()..partner = false;
      await tester.pumpWidget(NearHerApp(j, (_) async {}));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Календарь'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Вперёд'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('1').first);
      await tester.pumpAndSettle();
      expect(find.byType(TripPage), findsOneWidget);
      await tester.tap(find.text('Средства гигиены'));
      await tester.pumpAndSettle();
      expect(j.packed.length, 1);
      expect(j.days, isEmpty);
    },
  );
}
