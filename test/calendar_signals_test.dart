import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/backup.dart';
import 'package:nearher/calendar.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/day_signals.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/trends.dart';

void main() {
  DateTime d(int day) => DateTime.utc(2026, 12, day);
  final today = d(25);
  test(
    'Cycle shades cover both prior and next cycle; no dates inferred on pause',
    () {
      final j = Journal()..partner = false;
      for (final start in [d(-27), d(1)]) {
        for (int n = 0; n < 5; n++) {
          j.days.add(iso(start.add(Duration(days: n))));
        }
      }
      final s = CalendarSignals(j.rhythm(today));
      DayShade? shade(int i) =>
          s.shade(d(i), marked: j.days.contains(iso(d(i))));
      expect(shade(1), DayShade.period);
      expect(shade(6), DayShade.follicular);
      expect(shade(14), DayShade.ovulation);
      expect(shade(20), DayShade.luteal);
      expect(shade(24), DayShade.before);
      expect(shade(28), DayShade.before);
      expect(shade(29), DayShade.forecast);
      expect(shade(35), DayShade.follicular);
      expect(shade(-3), DayShade.before);
      j.paused = true;
      final paused = CalendarSignals(j.rhythm(today));
      expect(paused.shade(today, marked: false), isNull);
      expect(paused.shade(d(1), marked: true), DayShade.period);
      expect(
        CalendarSignals(Rhythm([], today)).shade(today, marked: false),
        isNull,
      );
      expect(
        CalendarSignals(Rhythm([iso(d(1))], d(32))).shade(d(35), marked: false),
        isNull,
      );
    },
  );
  test('Swipe is reversible, clamps to today and the 14-day bound', () {
    final s = PeriodDraft({iso(d(23))}, today)..sweep(d(22), d(29));
    expect(s.days.length, 4);
    expect(s.days.contains(iso(d(26))), false);
    s.sweep(d(25), d(22));
    expect(s.days, isEmpty);
    s.sweep(d(25), d(1));
    expect(s.days.length, 14);
    expect(s.days.contains(iso(d(12))), true);
  });
  testWidgets(
    'Real long press and drag across rows saves once and can remove the range',
    (t) async {
      final j = Journal();
      int writes = 0, edits = 0, switched = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (_, set) => Calendar(
                  today,
                  j,
                  (_) => switched++,
                  month: true,
                  onEdit: (_) => edits++,
                  onSweep: (draft) => set(() {
                    writes++;
                    j.days
                      ..clear()
                      ..addAll(draft.days);
                  }),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      Finder cell(int n) => find.byKey(ValueKey('date-${iso(d(n))}'));
      Future<void> swipe(int start, int end) async {
        final finger = await t.startGesture(t.getCenter(cell(start)));
        await t.pump(const Duration(milliseconds: 650));
        await finger.moveTo(t.getCenter(cell(end)));
        await t.pump();
        expect(find.textContaining('· 5 дн.'), findsOneWidget);
        await finger.up();
        await t.pumpAndSettle();
      }

      await swipe(5, 9);
      expect(j.days, {for (int n = 5; n <= 9; n++) iso(d(n))});
      expect(writes, 1);
      await swipe(9, 5);
      expect(j.days, isEmpty);
      expect(writes, 2);
      expect(edits + switched, 0);
      await t.longPress(cell(12));
      await t.pumpAndSettle();
      expect(edits, 1);
    },
  );
  test('PMS, spotting and special dates are private, survive restoration and never mark a period', () async {
    final j = Journal()
      ..partner = false
      ..record(iso(today), {
        'pms': ['bloating', 'headache'],
        'flow': 'spot',
      });
    j.feelings[iso(today.toLocal())] = 'low_energy';
    j.dates['Private'] = iso(today);
    final code = await backupCode();
    final restored = await unsealJournal(await sealJournal(j, code), code);
    expect(restored.entries, j.entries);
    expect(restored.days, isEmpty);
    final result = outbound(restored, {
      'phase',
      'dayStatus',
      'nextPeriodWindow',
      'careChecklist',
    }, today);
    expect((jsonDecode(result!) as Map).keys.toSet(), {
      'schemaVersion',
      'publishedAt',
      'sharingEnabled',
      'dayStatus',
    });
    expect(Observations(restored, today).symptoms.length, 3);
    expect(
      () => j.record(iso(today), {
        'pms': ['fake'],
      }),
      throwsFormatException,
    );
    expect(() => j.record(iso(today), {'flow': 'fake'}), throwsFormatException);
  });
  testWidgets('Log and clear symptoms and spotting through the editor', (
    t,
  ) async {
    final j = Journal()
      ..disabledFields.addAll(
        labels.keys.where((k) => k != 'flow' && k != 'pms'),
      );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => editDay(ctx, j, today, (f) => f()),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String text) async {
      final f = find.text(text).last;
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    for (int i = 0; i < 2; i++) {
      for (final item in [
        'Open',
        'ПМС',
        'Спазмы',
        'Кровотечение',
        'Мажущие',
        'Сохранить запись',
      ]) {
        await tap(item);
      }
      if (i == 0) {
        expect(j.entries[iso(today)], {
          'pms': ['cramps'],
          'flow': 'spot',
        });
      }
    }
    expect(j.entries, isEmpty);
  });
}
