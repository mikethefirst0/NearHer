import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:nearher/backup.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/data_center.dart';
import 'package:nearher/day_signals.dart';
import 'package:nearher/fertility.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/main.dart';
import 'package:nearher/pause_periods_ui.dart';
import 'package:nearher/planning.dart';
import 'package:nearher/preferences.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/style.dart';
import 'package:nearher/weekly.dart';

final today = DateTime.utc(2027, 1, 2);

Journal cycleJournal() {
  final j = Journal()..partner = false;
  for (final start in [
    DateTime.utc(2026, 10, 5),
    DateTime.utc(2026, 11, 2),
    DateTime.utc(2026, 11, 30),
    DateTime.utc(2026, 12, 28),
  ]) {
    for (var i = 0; i < 4; i++) {
      j.days.add(iso(start.add(Duration(days: i))));
    }
  }
  return j;
}

Finder key(String id) => find.byKey(ValueKey(id));

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> pumpPausePage(
  WidgetTester t,
  Journal j, {
  DateTime? on,
  Size size = const Size(360, 760),
  double textScale = 1,
  VoidCallback? onSave,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    MaterialApp(
      theme: palette(false, Journal.themes.first, false),
      home: StatefulBuilder(
        builder: (_, update) => PausePeriodsPage(j, (action) {
          update(() => action());
          onSave?.call();
        }, today: on ?? DateTime.utc(2026, 12, 28)),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Set<String> leftovers(WidgetTester t) => {
  for (final w in t.widgetList<RichText>(find.byType(RichText)))
    if (untranslated(w.text.toPlainText())) w.text.toPlainText(),
  for (final w in t.widgetList<Tooltip>(find.byType(Tooltip)))
    if (untranslated(w.message ?? '')) w.message!,
};

void main() {
  tearDown(() {
    english = false;
  });

  test('PauseRange boundaries are inclusive and JSON is strict', () {
    final range = PauseRange.parse('2027-01-04', '2027-01-06');
    expect(range.covers(DateTime.utc(2027, 1, 3, 23, 59)), isFalse);
    expect(range.covers(DateTime.utc(2027, 1, 4)), isTrue);
    expect(range.covers(DateTime.utc(2027, 1, 5, 12)), isTrue);
    expect(range.covers(DateTime.utc(2027, 1, 6, 23, 59)), isTrue);
    expect(range.covers(DateTime.utc(2027, 1, 7)), isFalse);
    expect(
      range.overlaps(PauseRange.parse('2027-01-06', '2027-01-09')),
      isTrue,
    );
    expect(
      range.overlaps(PauseRange.parse('2027-01-07', '2027-01-09')),
      isFalse,
    );
    expect(
      range.overlapsInterval(
        DateTime.utc(2027, 1, 1),
        DateTime.utc(2027, 1, 4),
      ),
      isTrue,
    );
    expect(
      range.overlapsInterval(
        DateTime.utc(2026, 12, 1),
        DateTime.utc(2027, 1, 3),
      ),
      isFalse,
    );
    expect(range.toJson(), {'start': '2027-01-04', 'end': '2027-01-06'});
    expect(PauseRange.fromJson(range.toJson()), range);
    expect(range.toString(), '2027-01-04..2027-01-06');
    expect(
      PauseRange(DateTime(2027, 1, 4, 15, 30), DateTime(2027, 1, 6, 8)),
      range,
    );
    expect(
      range.hashCode,
      PauseRange.parse('2027-01-04', '2027-01-06').hashCode,
    );
    expect(
      () => PauseRange.parse('2027-01-06', '2027-01-04'),
      throwsFormatException,
    );
    expect(
      () => PauseRange.parse('2027-02-30', '2027-03-01'),
      throwsFormatException,
    );
    for (final raw in <Object?>[
      null,
      <String, String>{},
      {'start': '2027-01-04'},
      {'start': '2027-01-04', 'end': '2027-01-06', 'extra': 'x'},
      {'start': 1, 'end': '2027-01-06'},
      {'start': '2027-01-04', 'end': 'bad'},
    ]) {
      expect(() => PauseRange.fromJson(raw), throwsFormatException);
    }
  });

  test('Journal pause ranges sort, reject overlaps and enforce the limit', () {
    final j = Journal();
    expect(
      j.addPauseRange(PauseRange.parse('2027-01-10', '2027-01-12')),
      isTrue,
    );
    expect(
      j.addPauseRange(PauseRange.parse('2027-01-04', '2027-01-06')),
      isTrue,
    );
    expect(j.pauseRanges.map((r) => iso(r.start)), [
      '2027-01-04',
      '2027-01-10',
    ]);
    expect(
      j.addPauseRange(PauseRange.parse('2027-01-06', '2027-01-07')),
      isFalse,
    );
    expect(
      j.addPauseRange(PauseRange.parse('2027-01-07', '2027-01-08')),
      isTrue,
    );
    expect(j.pauseRanges.map((r) => iso(r.start)), [
      '2027-01-04',
      '2027-01-07',
      '2027-01-10',
    ]);
    final restored = Journal.read(jsonEncode(j.json()));
    expect(restored.pauseRanges, j.pauseRanges);

    final many = Journal();
    final start = DateTime.utc(2027, 2, 1);
    for (var i = 0; i < maxPauseRanges; i++) {
      final day = start.add(Duration(days: i * 2));
      expect(many.addPauseRange(PauseRange(day, day)), isTrue);
    }
    final extra = start.add(const Duration(days: maxPauseRanges * 2));
    expect(many.addPauseRange(PauseRange(extra, extra)), isFalse);
    final map = many.json()
      ..['pauseRanges'] = [
        ...many.pauseRanges.map((r) => r.toJson()),
        PauseRange(extra, extra).toJson(),
      ];
    expect(() => Journal.read(jsonEncode(map)), throwsFormatException);
  });

  test('Missing or malformed pauseRanges stay backward compatible', () {
    final j = cycleJournal();
    final old = j.json()..remove('pauseRanges');
    expect(Journal.read(jsonEncode(old)).pauseRanges, isEmpty);
    final nullValue = j.json()..['pauseRanges'] = null;
    expect(Journal.read(jsonEncode(nullValue)).pauseRanges, isEmpty);

    final unsorted = j.json()
      ..['pauseRanges'] = [
        {'start': '2027-01-10', 'end': '2027-01-12'},
        {'start': '2027-01-04', 'end': '2027-01-06'},
      ];
    expect(
      Journal.read(jsonEncode(unsorted)).pauseRanges.map((r) => iso(r.start)),
      ['2027-01-04', '2027-01-10'],
    );

    final overlapping = j.json()
      ..['pauseRanges'] = [
        {'start': '2027-01-04', 'end': '2027-01-06'},
        {'start': '2027-01-06', 'end': '2027-01-08'},
      ];
    expect(() => Journal.read(jsonEncode(overlapping)), throwsFormatException);
    final lenient = Journal.read(jsonEncode(overlapping), lenient: true);
    expect(lenient.pauseRanges, isEmpty);
    expect(lenient.days, j.days);

    for (final broken in <Object?>[
      'bad',
      {'start': '2027-01-04', 'end': '2027-01-06'},
      [
        {'start': '2027-02-30', 'end': '2027-03-01'},
      ],
    ]) {
      final map = j.json()..['pauseRanges'] = broken;
      expect(() => Journal.read(jsonEncode(map)), throwsFormatException);
      expect(Journal.read(jsonEncode(map), lenient: true).pauseRanges, isEmpty);
    }
  });

  test(
    'Dated pauses skip forecasts but leave history and average untouched',
    () {
      final base = cycleJournal().rhythm(today);
      expect(base.history.map((p) => p.interval), [28, 28, 28]);
      expect(base.lengths, [28, 28, 28]);
      expect(base.average, 28);
      expect(base.typical, 28);
      expect(base.forecastDays, 4);
      expect(iso(base.next!), '2027-01-25');
      expect(base.window, {'startDate': '2027-01-25', 'endDate': '2027-01-28'});
      expect(base.paused, isFalse);

      final pastDay = date('2026-11-10');
      final pastJ = cycleJournal()
        ..addPauseRange(PauseRange.parse('2026-11-10', '2026-11-12'));
      final past = pastJ.rhythm(today);
      expect(past.paused, isFalse);
      expect(past.pausedOn(pastDay), isTrue);
      expect(past.history.length, base.history.length);
      expect(past.lengths, base.lengths);
      expect(past.average, base.average);
      expect(past.regularity, base.regularity);
      expect(past.next, base.next);
      expect(past.window, base.window);
      expect(phaseOn(pastDay, past), phaseOn(pastDay, base));
      expect(
        CalendarSignals(past).shade(pastDay, marked: false),
        CalendarSignals(base).shade(pastDay, marked: false),
      );
      expect(Projection(past).checks, Projection(base).checks);

      final currentJ = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-01-01', '2027-01-03'));
      final current = currentJ.rhythm(today);
      expect(current.paused, isTrue);
      expect(current.pausedOn(today), isTrue);
      expect(current.phase, 'unknown');
      expect(current.window, isNull);
      expect(current.next, date('2027-01-25'));
      expect(current.upcoming().first, date('2027-01-25'));
      expect(current.history.length, base.history.length);
      expect(Projection(current).checks, Projection(base).checks);

      final futureJ = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-01-25', '2027-01-27'));
      final future = futureJ.rhythm(today);
      expect(future.paused, isFalse);
      expect(future.pausedOn(date('2027-01-27')), isTrue);
      expect(future.next, date('2027-02-22'));
      expect(future.upcoming(2), [date('2027-02-22'), date('2027-03-22')]);
      expect(future.upcoming(), isNot(contains(date('2027-01-25'))));
      expect(future.window, {
        'startDate': '2027-02-22',
        'endDate': '2027-02-25',
      });
      expect(Projection(future).at(date('2027-01-26')), isNull);
      expect(Projection(future).at(date('2027-01-27')), isNull);
      expect(Projection(future).at(date('2027-01-28')), isNull);
      expect(Projection(future).at(date('2027-02-22'))?.day, 1);
      expect(Projection(future).forecast(date('2027-01-27')), isFalse);
    },
  );

  test(
    'Forecast window clips at pause boundaries and skips covered starts',
    () {
      final clipping = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-01-27', '2027-01-28'));
      final clip = clipping.rhythm(today);
      expect(clip.next, date('2027-01-25'));
      expect(clip.window, {'startDate': '2027-01-25', 'endDate': '2027-01-26'});
      expect(
        CalendarSignals(clip).shade(date('2027-01-27'), marked: false),
        isNull,
      );
      expect(
        CalendarSignals(clip).shade(date('2027-01-25'), marked: false),
        DayShade.forecast,
      );

      final coveredStart = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-01-25', '2027-01-25'));
      final covered = coveredStart.rhythm(today);
      expect(covered.next, date('2027-02-22'));
      expect(
        CalendarSignals(covered).shade(date('2027-01-25'), marked: false),
        isNull,
      );
      expect(
        CalendarSignals(covered).shade(date('2027-01-27'), marked: false),
        isNull,
      );
      expect(
        CalendarSignals(covered).shade(date('2027-02-22'), marked: false),
        DayShade.forecast,
      );
      expect(
        CalendarSignals(covered).shade(date('2027-01-25'), marked: true),
        DayShade.period,
      );

      final longJ = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-01-25', '2027-05-20'));
      final long = longJ.rhythm(today);
      expect(long.next, date('2027-06-14'));
      expect(long.upcoming(2), [date('2027-06-14'), date('2027-07-12')]);
    },
  );

  test(
    'Recorded marks stay visible; manual pause still suppresses forecasts',
    () {
      final base = cycleJournal().rhythm(today);
      final rangeJ = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-01-05', '2027-01-08'));
      final ranged = rangeJ.rhythm(today);
      final baseJan5 = phaseOn(date('2027-01-05'), base);
      final baseJan9 = phaseOn(date('2027-01-09'), base);
      expect(baseJan5, isNot('unknown'));
      expect(phaseOn(date('2027-01-05'), ranged), 'unknown');
      expect(phaseOn(date('2027-01-09'), ranged), baseJan9);
      expect(
        CalendarSignals(ranged).shade(date('2027-01-05'), marked: false),
        isNull,
      );
      expect(
        CalendarSignals(ranged).shade(date('2027-01-09'), marked: false),
        CalendarSignals(base).shade(date('2027-01-09'), marked: false),
      );

      final recorded = cycleJournal()
        ..addPauseRange(PauseRange.parse('2026-12-29', '2026-12-31'));
      final onPeriod = recorded.rhythm(DateTime.utc(2026, 12, 29));
      expect(onPeriod.paused, isTrue);
      expect(onPeriod.phase, 'menstrual');
      expect(phaseOn(DateTime.utc(2026, 12, 29), onPeriod), 'menstrual');
      expect(
        CalendarSignals(onPeriod)
            .shade(DateTime.utc(2026, 12, 29), marked: true),
        DayShade.period,
      );
      expect(
        CalendarSignals(onPeriod)
            .shade(DateTime.utc(2026, 12, 29), marked: false),
        isNull,
      );

      final manualJ = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-02-01', '2027-02-03'));
      final manual = Rhythm(
        manualJ.days,
        today,
        paused: true,
        pauses: manualJ.pauseRanges,
      );
      expect(manual.manualPaused, isTrue);
      expect(manual.paused, isTrue);
      expect(manual.phase, 'unknown');
      expect(manual.next, isNull);
      expect(manual.upcoming(), isEmpty);
      expect(manual.window, isNull);
    },
  );

  test('Fertility window is hidden only when it overlaps a pause range', () {
    final start = DateTime.utc(2026, 12, 21);
    final now = DateTime.utc(2026, 12, 25);
    Journal demo() => Journal()
      ..partner = false
      ..estimateFertileWindow = true
      ..days.addAll([
        for (final i in [0, 28, 56]) iso(start.subtract(Duration(days: i))),
      ]);
    final open = demo();
    expect(FertilityEstimate.forOwner(open, open.rhythm(now)), isNotNull);

    final covered = demo()
      ..addPauseRange(PauseRange.parse('2027-01-01', '2027-01-02'));
    final coveredRhythm = covered.rhythm(now);
    expect(FertilityEstimate.forOwner(covered, coveredRhythm), isNull);
    expect(
      FertilityEstimate.reason(coveredRhythm),
      'Фертильное окно попадает на период паузы. Даты скрыты.',
    );

    final outside = demo()
      ..addPauseRange(PauseRange.parse('2027-01-10', '2027-01-12'));
    expect(FertilityEstimate.forOwner(outside, outside.rhythm(now)), isNotNull);
  });

  test('Partner snapshot omits pause dates and paused forecasts', () {
    final j = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-01-25', '2027-01-27'));
    final r = j.rhythm(today);
    final wire = Snapshot.make(r, 'low_energy', {
      'phase',
      'nextPeriodWindow',
    }, today);
    expect(wire.contains('pause'), isFalse);
    final parsed = jsonDecode(wire) as Map<String, dynamic>;
    expect(parsed.containsKey('pauseRanges'), isFalse);
    final window = parsed['nextPeriodWindow'] as Map<String, dynamic>;
    expect(window['startDate'], '2027-02-22');
    expect(window['endDate'], '2027-02-25');
    expect(Snapshot.parse(wire).start, window['startDate']);

    final currentJ = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-01-01', '2027-01-03'));
    final currentWire = Snapshot.make(currentJ.rhythm(today), null, {
      'phase',
      'nextPeriodWindow',
    }, today);
    expect(currentWire.contains('pause'), isFalse);
    final currentParsed = jsonDecode(currentWire) as Map<String, dynamic>;
    expect(currentParsed['phase'], 'unknown');
    expect(currentParsed.containsKey('nextPeriodWindow'), isFalse);
    expect(Snapshot.parse(currentWire).phase, 'unknown');
  });

  test('Data center counts and deletes pause ranges overlapping a period', () {
    final j = cycleJournal()
      ..addPauseRange(PauseRange.parse('2026-12-10', '2026-12-12'))
      ..addPauseRange(PauseRange.parse('2026-12-29', '2027-01-02'))
      ..addPauseRange(PauseRange.parse('2027-01-25', '2027-01-27'));
    final december = DataPeriod(
      from: DateTime.utc(2026, 12, 1),
      to: DateTime.utc(2026, 12, 31),
    );
    expect(dataKindCount(j, DataKind.cycle, december), 9);
    expect(dataKindCount(j, DataKind.cycle, const DataPeriod()), 19);
    expect(dataKindHints[DataKind.cycle], contains('паузы'));
    final undo = DataUndo.capture(j, {DataKind.cycle});
    expect(deleteData(j, {DataKind.cycle}, december), 9);
    expect(j.pauseRanges, [PauseRange.parse('2027-01-25', '2027-01-27')]);
    expect(j.days.where((d) => d.startsWith('2026-12')), isEmpty);
    expect(dataKindCount(j, DataKind.cycle, december), 0);
    undo.restore(j);
    expect(j.days.length, 16);
    expect(j.pauseRanges, [
      PauseRange.parse('2026-12-10', '2026-12-12'),
      PauseRange.parse('2026-12-29', '2027-01-02'),
      PauseRange.parse('2027-01-25', '2027-01-27'),
    ]);
    expect(dataKindCount(j, DataKind.cycle, december), 9);
  });

  testWidgets('Add, validate, list and remove pause periods with undo', (
    t,
  ) async {
    final j = cycleJournal();
    var saves = 0;
    await pumpPausePage(t, j, onSave: () => saves++);
    expect(find.text('Периодов паузы пока нет'), findsOneWidget);
    expect(key('pause-error'), findsNothing);
    expect(key('pause-added'), findsNothing);

    await t.enterText(key('pause-start'), '2027-01-04');
    await t.enterText(key('pause-end'), '2027-01-06');
    await tap(t, key('pause-add'));
    expect(j.pauseRanges, [PauseRange.parse('2027-01-04', '2027-01-06')]);
    expect(saves, 1);
    expect(key('pause-added'), findsOneWidget);
    expect(key('pause-remove-2027-01-04'), findsOneWidget);
    expect(find.text('04.01.2027 — 06.01.2027'), findsOneWidget);
    expect(find.text('Впереди'), findsOneWidget);

    await t.enterText(key('pause-start'), '2026-12-28');
    await t.enterText(key('pause-end'), '2026-12-28');
    await tap(t, key('pause-add'));
    await t.enterText(key('pause-start'), '2026-11-10');
    await t.enterText(key('pause-end'), '2026-11-10');
    await tap(t, key('pause-add'));
    expect(j.pauseRanges.length, 3);
    expect(find.text('Действует сейчас'), findsOneWidget);
    expect(find.text('Завершён'), findsOneWidget);

    await t.enterText(key('pause-start'), '2027-02-30');
    await t.enterText(key('pause-end'), '2027-03-01');
    await tap(t, key('pause-add'));
    expect(find.text('Укажите даты в формате ГГГГ-ММ-ДД'), findsOneWidget);
    expect(j.pauseRanges.length, 3);

    await t.enterText(key('pause-start'), '2027-02-10');
    await t.enterText(key('pause-end'), '2027-02-09');
    await tap(t, key('pause-add'));
    expect(
      find.text('Конец периода не может быть раньше начала'),
      findsOneWidget,
    );

    await t.enterText(key('pause-start'), '2027-01-06');
    await t.enterText(key('pause-end'), '2027-01-08');
    await tap(t, key('pause-add'));
    expect(
      find.text('Этот период пересекается с уже добавленным'),
      findsOneWidget,
    );
    expect(j.pauseRanges.length, 3);

    await tap(t, key('pause-remove-2027-01-04'));
    expect(j.pauseRanges.any((r) => iso(r.start) == '2027-01-04'), isFalse);
    expect(find.text('Период паузы удалён'), findsOneWidget);
    await t.tap(find.text('Вернуть'));
    await t.pumpAndSettle();
    expect(j.pauseRanges.any((r) => iso(r.start) == '2027-01-04'), isTrue);
    expect(key('pause-remove-2027-01-04'), findsOneWidget);
  });

  testWidgets('Limit and reset-to-today states are handled', (t) async {
    final j = cycleJournal();
    final start = DateTime.utc(2027, 2, 1);
    for (var i = 0; i < maxPauseRanges; i++) {
      final day = start.add(Duration(days: i * 2));
      j.addPauseRange(PauseRange(day, day));
    }
    await pumpPausePage(t, j, on: DateTime.utc(2026, 12, 28));
    await t.enterText(key('pause-start'), '2028-01-01');
    await t.enterText(key('pause-end'), '2028-01-02');
    await tap(t, key('pause-add'));
    expect(find.text('Можно добавить не более 24 периодов'), findsOneWidget);
    expect(j.pauseRanges.length, maxPauseRanges);

    await tap(t, key('pause-today'));
    expect(
      t.widget<TextField>(key('pause-start')).controller!.text,
      '2026-12-28',
    );
    expect(
      t.widget<TextField>(key('pause-end')).controller!.text,
      '2026-12-28',
    );
  });

  testWidgets('Settings search opens pause periods and shows the count', (
    t,
  ) async {
    final j = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-01-04', '2027-01-06'));
    t.view.physicalSize = const Size(360, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Настройки'));
    expect(find.byType(SettingsPage), findsOneWidget);
    await t.enterText(key('settings-search'), 'паузы');
    await t.pumpAndSettle();
    expect(find.text('Периоды паузы'), findsOneWidget);
    expect(find.text('Периодов: 1'), findsOneWidget);
    await tap(t, key('open-pause-ranges'));
    expect(find.byType(PausePeriodsPage), findsOneWidget);
    expect(key('pause-remove-2027-01-04'), findsOneWidget);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.byType(PausePeriodsPage), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);

    final partner = cycleJournal()..partner = true;
    await t.pumpWidget(
      NearHerApp(partner, (_) async {}, key: const ValueKey('partner')),
    );
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Настройки'));
    expect(key('open-pause-ranges'), findsNothing);
  });

  testWidgets('Pause screen renders in English without untranslated text', (
    t,
  ) async {
    english = true;
    final j = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-01-04', '2027-01-06'));
    await pumpPausePage(t, j);
    expect(find.text('Pause periods'), findsWidgets);
    expect(find.text('Add period'), findsWidgets);
    expect(find.text('Added periods'), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.byTooltip('Remove period'), findsOneWidget);
    expect(find.text('4 Jan 2027 — 6 Jan 2027'), findsOneWidget);
    expect(leftovers(t), isEmpty);

    await t.enterText(key('pause-start'), 'bad');
    await tap(t, key('pause-add'));
    expect(find.text('Enter dates as YYYY-MM-DD'), findsOneWidget);
    expect(leftovers(t), isEmpty);

    final empty = cycleJournal();
    await pumpPausePage(t, empty);
    expect(find.text('No pause periods yet'), findsOneWidget);
    expect(leftovers(t), isEmpty);
  });

  testWidgets('Pause screen fits 320x640 at 200 percent text', (t) async {
    final j = cycleJournal()
      ..addPauseRange(PauseRange.parse('2026-12-28', '2026-12-29'));
    await pumpPausePage(t, j, size: const Size(320, 640), textScale: 2);
    expect(t.takeException(), isNull);
    final add = key('pause-add');
    await t.ensureVisible(add);
    await t.pumpAndSettle();
    expect(t.getSize(add).height, greaterThanOrEqualTo(48));
    expect(t.getSize(add).width, greaterThanOrEqualTo(48));
    expect(t.takeException(), isNull);
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    final remove = key('pause-remove-2026-12-28');
    await t.ensureVisible(remove);
    await t.pumpAndSettle();
    expect(t.getSize(remove).width, greaterThanOrEqualTo(48));
    expect(t.getSize(remove).height, greaterThanOrEqualTo(48));
    expect(t.takeException(), isNull);
  });

  test('Journal rejects duplicate and contained pause ranges on add', () {
    final j = Journal();
    final range = PauseRange.parse('2027-01-04', '2027-01-06');
    expect(j.addPauseRange(range), isTrue);
    expect(j.addPauseRange(range), isFalse);
    expect(
      j.addPauseRange(PauseRange.parse('2027-01-05', '2027-01-05')),
      isFalse,
    );
    expect(
      j.addPauseRange(PauseRange.parse('2027-01-03', '2027-01-07')),
      isFalse,
    );
    expect(j.pauseRanges, [range]);

    final adjacent = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-01-04', '2027-01-06'))
      ..addPauseRange(PauseRange.parse('2027-01-07', '2027-01-08'));
    final map = adjacent.json();
    expect(map['pauseRanges'], [
      {'start': '2027-01-04', 'end': '2027-01-06'},
      {'start': '2027-01-07', 'end': '2027-01-08'},
    ]);
    final restored = Journal.read(jsonEncode(map));
    expect(restored.pauseRanges, adjacent.pauseRanges);
    expect(restored.days, adjacent.days);

    final many = cycleJournal();
    final base = DateTime.utc(2027, 2, 1);
    final tooMany = [
      for (var i = 0; i <= maxPauseRanges; i++)
        PauseRange(
          base.add(Duration(days: i * 2)),
          base.add(Duration(days: i * 2)),
        ).toJson(),
    ];
    final over = many.json()..['pauseRanges'] = tooMany;
    expect(() => Journal.read(jsonEncode(over)), throwsFormatException);
    final lenient = Journal.read(jsonEncode(over), lenient: true);
    expect(lenient.pauseRanges, isEmpty);
    expect(lenient.days, many.days);

    final mixed = many.json()
      ..['pauseRanges'] = [
        {'start': '2027-01-04', 'end': '2027-01-06'},
        {'start': 'nope', 'end': '2027-01-08'},
      ];
    expect(() => Journal.read(jsonEncode(mixed)), throwsFormatException);
    expect(Journal.read(jsonEncode(mixed), lenient: true).pauseRanges, isEmpty);
  });

  test(
    'Sealed backup keeps pause ranges and restored forecasts skip them',
    () async {
      final j = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-01-25', '2027-01-27'));
      final code = await backupCode();
      final restored = await unsealJournal(await sealJournal(j, code), code);
      expect(restored.pauseRanges, j.pauseRanges);
      final r = restored.rhythm(today);
      expect(r.next, date('2027-02-22'));
      expect(r.window, {'startDate': '2027-02-22', 'endDate': '2027-02-25'});
    },
  );

  test('Rhythm copies pause ranges immutably and manual pause still wins', () {
    final ranges = [PauseRange.parse('2027-01-25', '2027-01-27')];
    final r = Rhythm(cycleJournal().days, today, pauses: ranges);
    ranges.add(PauseRange.parse('2027-02-22', '2027-02-22'));
    expect(r.pauseRanges, [PauseRange.parse('2027-01-25', '2027-01-27')]);
    expect(
      () => r.pauseRanges.add(PauseRange.parse('2027-03-01', '2027-03-01')),
      throwsUnsupportedError,
    );
    expect(r.pausedOn(date('2027-01-25')), isTrue);
    expect(r.pausedOn(date('2027-01-24')), isFalse);
    expect(r.upcoming(0), isEmpty);
    expect(r.upcoming(1), [r.next]);

    final manual = Rhythm(
      cycleJournal().days,
      today,
      paused: true,
      pauses: r.pauseRanges,
    );
    expect(manual.manualPaused, isTrue);
    expect(manual.paused, isTrue);
    expect(manual.pausedOn(date('2027-01-25')), isTrue);
    expect(manual.pausedOn(date('2027-03-01')), isFalse);
    expect(manual.next, isNull);
    expect(manual.upcoming(3), isEmpty);
    expect(manual.window, isNull);
    expect(Projection(manual).at(date('2027-02-22')), isNull);

    final empty = Rhythm(const <String>[], today);
    expect(empty.pausedOn(today), isFalse);
    expect(empty.next, isNull);
    expect(empty.upcoming(), isEmpty);
    expect(empty.window, isNull);
  });

  test('Pauses on later forecast starts skip those starts in projections', () {
    final j = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-02-22', '2027-02-24'));
    final r = j.rhythm(today);
    expect(r.next, date('2027-01-25'));
    expect(r.upcoming(3), [
      date('2027-01-25'),
      date('2027-03-22'),
      date('2027-04-19'),
    ]);
    expect(r.window, {'startDate': '2027-01-25', 'endDate': '2027-01-28'});
    final plan = Projection(r);
    expect(plan.at(date('2027-01-25'))?.day, 1);
    expect(plan.at(date('2027-02-21'))?.day, 28);
    expect(plan.at(date('2027-02-22')), isNull);
    expect(plan.at(date('2027-02-25')), isNull);
    expect(plan.at(date('2027-03-21')), isNull);
    expect(plan.at(date('2027-03-22'))?.day, 1);
    expect(plan.at(date('2027-03-22'))?.phase, 'menstrual');
    expect(plan.at(date('2027-03-23'))?.day, 2);
    expect(plan.forecast(date('2027-02-26')), isFalse);
    expect(plan.forecast(date('2027-03-22')), isTrue);
    final signals = CalendarSignals(r);
    expect(signals.shade(date('2027-02-21'), marked: false), isNotNull);
    expect(signals.shade(date('2027-02-25'), marked: false), isNull);
    expect(signals.shade(date('2027-03-21'), marked: false), isNull);
    expect(signals.shade(date('2027-03-22'), marked: false), DayShade.forecast);

    final twoJ = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-02-22', '2027-02-24'))
      ..addPauseRange(PauseRange.parse('2027-03-22', '2027-03-24'));
    final two = twoJ.rhythm(today);
    expect(two.upcoming(2), [date('2027-01-25'), date('2027-04-19')]);
    expect(Projection(two).at(date('2027-03-25')), isNull);
    expect(Projection(two).at(date('2027-04-19'))?.day, 1);

    final bothJ = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-01-25', '2027-01-25'))
      ..addPauseRange(PauseRange.parse('2027-02-22', '2027-02-22'));
    final both = bothJ.rhythm(today);
    expect(both.next, date('2027-03-22'));
    expect(both.upcoming(2), [date('2027-03-22'), date('2027-04-19')]);
    expect(Projection(both).at(date('2027-02-23')), isNull);
    expect(Projection(both).at(date('2027-03-22'))?.day, 1);
  });

  test('Fertility window pause boundaries are inclusive at both ends', () {
    final start = DateTime.utc(2026, 12, 21);
    final now = DateTime.utc(2026, 12, 25);
    Journal demo() => Journal()
      ..partner = false
      ..estimateFertileWindow = true
      ..days.addAll([
        for (final i in [0, 28, 56]) iso(start.subtract(Duration(days: i))),
      ]);
    // The estimated fertile window is 2026-12-29 .. 2027-01-03.
    const hiddenReason =
        'Фертильное окно попадает на период паузы. Даты скрыты.';
    bool hidden(String from, String to) {
      final j = demo()..addPauseRange(PauseRange.parse(from, to));
      final r = j.rhythm(now);
      return FertilityEstimate.forOwner(j, r) == null &&
          FertilityEstimate.reason(r) == hiddenReason;
    }

    bool open(String from, String to) {
      final j = demo()..addPauseRange(PauseRange.parse(from, to));
      return FertilityEstimate.forOwner(j, j.rhythm(now)) != null;
    }

    expect(hidden('2027-01-03', '2027-01-04'), isTrue);
    expect(hidden('2026-12-27', '2026-12-29'), isTrue);
    expect(hidden('2026-12-29', '2027-01-03'), isTrue);
    expect(open('2027-01-04', '2027-01-05'), isTrue);
    expect(open('2026-12-26', '2026-12-28'), isTrue);

    final manual = Rhythm(demo().days, now, paused: true);
    expect(FertilityEstimate.reason(manual), 'Прогнозы на паузе. Даты скрыты.');
    final manualRanged = Rhythm(
      demo().days,
      now,
      paused: true,
      pauses: [PauseRange.parse('2026-12-27', '2026-12-28')],
    );
    expect(
      FertilityEstimate.reason(manualRanged),
      'Прогнозы на паузе. Даты скрыты.',
    );
  });

  test('Weekly summary hides the focus phase on paused days only', () {
    final baseJ = cycleJournal();
    final base = WeeklySummary(baseJ, baseJ.rhythm(today), today);
    expect(iso(base.focus), '2027-01-02');
    expect(base.focusCycleDay, 6);
    expect(base.focusPhase, 'follicular');
    expect(base.nextPeriod, date('2027-01-25'));

    final currentJ = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-01-01', '2027-01-03'));
    final current = WeeklySummary(currentJ, currentJ.rhythm(today), today);
    expect(current.focusCycleDay, 6);
    expect(current.focusPhase, 'unknown');
    expect(current.nextPeriod, date('2027-01-25'));
    expect(current.cycleRanges, [(1, 6)]);

    final yesterdayJ = cycleJournal()
      ..addPauseRange(PauseRange.parse('2026-12-31', '2027-01-01'));
    final yesterday = WeeklySummary(
      yesterdayJ,
      yesterdayJ.rhythm(today),
      today,
    );
    expect(yesterday.focusPhase, 'follicular');

    final pastJ = cycleJournal()
      ..addPauseRange(PauseRange.parse('2026-12-26', '2026-12-27'));
    final pastR = pastJ.rhythm(today);
    expect(phaseOn(date('2026-12-27'), pastR), 'luteal');
    final pastWeek = WeeklySummary(pastJ, pastR, today, offset: 1);
    expect(iso(pastWeek.focus), '2026-12-27');
    expect(pastWeek.focusPhase, 'luteal');
    expect(pastWeek.nextPeriod, date('2027-01-25'));

    final skippedJ = cycleJournal()
      ..addPauseRange(PauseRange.parse('2027-01-25', '2027-01-25'));
    final skipped = WeeklySummary(skippedJ, skippedJ.rhythm(today), today);
    expect(skipped.nextPeriod, date('2027-02-22'));

    final manual = Rhythm(cycleJournal().days, today, paused: true);
    final manualSummary = WeeklySummary(cycleJournal(), manual, today);
    expect(manualSummary.nextPeriod, isNull);
    expect(manualSummary.focusPhase, 'unknown');
  });

  test('Data center pause boundaries, open periods and all-time undo', () {
    final ranges = [
      PauseRange.parse('2026-11-28', '2026-11-30'),
      PauseRange.parse('2026-12-01', '2026-12-02'),
      PauseRange.parse('2026-12-30', '2027-01-02'),
      PauseRange.parse('2027-01-03', '2027-01-04'),
    ];
    final j = Journal()
      ..partner = false
      ..addPauseRange(ranges[0])
      ..addPauseRange(ranges[1])
      ..addPauseRange(ranges[2])
      ..addPauseRange(ranges[3]);
    int cycle(DataPeriod p) => dataKindCount(j, DataKind.cycle, p);
    expect(
      cycle(
        DataPeriod(
          from: DateTime.utc(2026, 12, 1),
          to: DateTime.utc(2026, 12, 31),
        ),
      ),
      2,
    );
    expect(cycle(DataPeriod(from: DateTime.utc(2026, 12, 2))), 3);
    expect(cycle(DataPeriod(from: DateTime.utc(2026, 12, 3))), 2);
    expect(cycle(DataPeriod(to: DateTime.utc(2026, 12, 1))), 2);
    expect(cycle(DataPeriod(to: DateTime.utc(2026, 11, 27))), 0);
    expect(cycle(const DataPeriod()), 4);

    final undo = DataUndo.capture(j, {DataKind.cycle});
    final touching = DataPeriod(
      from: DateTime.utc(2026, 12, 2),
      to: DateTime.utc(2026, 12, 2),
    );
    expect(cycle(touching), 1);
    expect(deleteData(j, {DataKind.cycle}, touching), 1);
    expect(j.pauseRanges, [ranges[0], ranges[2], ranges[3]]);
    undo.restore(j);
    expect(j.pauseRanges, ranges);

    final all = DataUndo.capture(j, {DataKind.cycle});
    expect(deleteData(j, {DataKind.cycle}, const DataPeriod()), 4);
    expect(j.pauseRanges, isEmpty);
    expect(cycle(const DataPeriod()), 0);
    all.restore(j);
    expect(j.pauseRanges, ranges);
    expect(cycle(const DataPeriod()), 4);
  });

  testWidgets('Pause form clears feedback on edit and submits from keyboard', (
    t,
  ) async {
    final j = cycleJournal();
    await pumpPausePage(t, j);
    await t.enterText(key('pause-start'), 'bad');
    await t.enterText(key('pause-end'), 'bad');
    await tap(t, key('pause-add'));
    expect(find.text('Укажите даты в формате ГГГГ-ММ-ДД'), findsOneWidget);
    expect(j.pauseRanges, isEmpty);

    await t.enterText(key('pause-start'), '2027-01-04');
    await t.pump();
    expect(key('pause-error'), findsNothing);

    await t.enterText(key('pause-end'), '2027-01-05');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await t.pumpAndSettle();
    expect(j.pauseRanges, [PauseRange.parse('2027-01-04', '2027-01-05')]);
    expect(key('pause-added'), findsOneWidget);

    await t.enterText(key('pause-start'), '2027-01-05');
    await t.pump();
    expect(key('pause-added'), findsNothing);

    await t.enterText(key('pause-end'), '2027-01-04');
    await tap(t, key('pause-add'));
    expect(
      find.text('Конец периода не может быть раньше начала'),
      findsOneWidget,
    );

    await tap(t, key('pause-today'));
    expect(
      find.text('Конец периода не может быть раньше начала'),
      findsNothing,
    );
    expect(
      t.widget<TextField>(key('pause-start')).controller!.text,
      '2026-12-28',
    );
    expect(
      t.widget<TextField>(key('pause-end')).controller!.text,
      '2026-12-28',
    );
    expect(j.pauseRanges.length, 1);
  });

  testWidgets(
    'Removing last period empties the list and adding drops stale undo',
    (t) async {
      final j = cycleJournal()
        ..addPauseRange(PauseRange.parse('2027-01-04', '2027-01-06'));
      await pumpPausePage(t, j);
      await tap(t, key('pause-remove-2027-01-04'));
      expect(j.pauseRanges, isEmpty);
      expect(find.text('Периодов паузы пока нет'), findsOneWidget);
      expect(find.text('Вернуть'), findsOneWidget);

      await t.enterText(key('pause-start'), '2027-02-01');
      await t.enterText(key('pause-end'), '2027-02-02');
      await tap(t, key('pause-add'));
      expect(j.pauseRanges, [PauseRange.parse('2027-02-01', '2027-02-02')]);
      expect(find.text('Периодов паузы пока нет'), findsNothing);
      expect(find.text('Вернуть'), findsNothing);

      await tap(t, key('pause-remove-2027-02-01'));
      expect(find.text('Вернуть'), findsOneWidget);
      await t.tap(find.text('Вернуть'));
      await t.pumpAndSettle();
      expect(j.pauseRanges, [PauseRange.parse('2027-02-01', '2027-02-02')]);
    },
  );

  testWidgets('Pause screen shows statuses, errors and removal in English', (
    t,
  ) async {
    english = true;
    final j = cycleJournal()
      ..addPauseRange(PauseRange.parse('2026-12-01', '2026-12-02'))
      ..addPauseRange(PauseRange.parse('2026-12-28', '2026-12-29'))
      ..addPauseRange(PauseRange.parse('2027-01-04', '2027-01-06'));
    await pumpPausePage(t, j);
    expect(find.text('Finished'), findsOneWidget);
    expect(find.text('Active now'), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('1 Dec 2026 — 2 Dec 2026'), findsOneWidget);
    expect(find.text('28 Dec 2026 — 29 Dec 2026'), findsOneWidget);
    expect(find.byTooltip('Remove period'), findsNWidgets(3));
    expect(leftovers(t), isEmpty);

    await t.enterText(key('pause-start'), '2027-02-10');
    await t.enterText(key('pause-end'), '2027-02-09');
    await tap(t, key('pause-add'));
    expect(
      find.text('The end date cannot be earlier than the start date'),
      findsOneWidget,
    );
    expect(leftovers(t), isEmpty);

    await t.enterText(key('pause-start'), '2027-01-06');
    await t.enterText(key('pause-end'), '2027-01-08');
    await tap(t, key('pause-add'));
    expect(find.text('This period overlaps an existing one'), findsOneWidget);
    expect(leftovers(t), isEmpty);

    await t.enterText(key('pause-start'), '2027-02-01');
    await t.enterText(key('pause-end'), '2027-02-01');
    await tap(t, key('pause-add'));
    expect(find.text('Pause period added'), findsOneWidget);
    expect(find.text('1 Feb 2027'), findsOneWidget);
    expect(leftovers(t), isEmpty);

    await tap(t, key('pause-remove-2026-12-01'));
    expect(find.text('Pause period removed'), findsOneWidget);
    expect(find.text('Restore'), findsOneWidget);
    expect(leftovers(t), isEmpty);
    await t.tap(find.text('Restore'));
    await t.pumpAndSettle();
    expect(key('pause-remove-2026-12-01'), findsOneWidget);
    expect(leftovers(t), isEmpty);

    final full = cycleJournal();
    final start = DateTime.utc(2027, 3, 1);
    for (var i = 0; i < maxPauseRanges; i++) {
      final day = start.add(Duration(days: i * 2));
      full.addPauseRange(PauseRange(day, day));
    }
    await pumpPausePage(t, full, on: DateTime.utc(2026, 12, 28));
    await t.enterText(key('pause-start'), '2028-01-01');
    await t.enterText(key('pause-end'), '2028-01-02');
    await tap(t, key('pause-add'));
    expect(find.text('You can add up to 24 periods'), findsOneWidget);
    expect(leftovers(t), isEmpty);
  });

  testWidgets('Settings pause tile shows the hint and refreshes the count', (
    t,
  ) async {
    final j = cycleJournal();
    t.view.physicalSize = const Size(360, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Настройки'));
    await t.enterText(key('settings-search'), 'паузы');
    await t.pumpAndSettle();
    expect(key('open-pause-ranges'), findsOneWidget);
    expect(find.text('Скрыть прогноз в выбранные даты'), findsOneWidget);

    await tap(t, key('open-pause-ranges'));
    expect(find.byType(PausePeriodsPage), findsOneWidget);
    await t.ensureVisible(key('pause-start'));
    await t.pumpAndSettle();
    await t.enterText(key('pause-start'), '2027-03-01');
    await t.ensureVisible(key('pause-end'));
    await t.pumpAndSettle();
    await t.enterText(key('pause-end'), '2027-03-02');
    await tap(t, key('pause-add'));
    expect(j.pauseRanges.length, 1);

    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.byType(PausePeriodsPage), findsNothing);
    expect(find.text('Периодов: 1'), findsOneWidget);
    expect(find.text('Скрыть прогноз в выбранные даты'), findsNothing);
  });
}
