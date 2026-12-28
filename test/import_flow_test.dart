import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/transfer.dart';

void main() {
  final today = DateTime.utc(2026, 12, 25);
  const day = '2026-01-01', second = '2026-01-02';
  const csv =
      'date,flow\n2026-01-01,light\n2026-01-02,heavy\n2026-02-01,medium';
  test(
    'Flo uses day indexes inside the recorded period, never imports free text',
    () {
      final j = Journal();
      final p = CycleImport(
        jsonEncode({
          'operationalData': {
            'cycles': [
              {
                'period_start_date': day,
                'period_end_date': '2026-01-04',
                'period_intensity': '{"0":1,"1":2,"2":3,"3":0,"4":1}',
                'note': 'ignored',
              },
              {
                'period_start_date': '2026-02-01',
                'period_intensity': 'not JSON',
              },
            ],
          },
        }),
        j,
        today,
      );
      expect(p.availableLevels(j, p.additions), {
        day: 'light',
        second: 'medium',
        '2026-01-03': 'heavy',
        '2026-01-04': 'spot',
      });
      expect(p.applySelection(j, p.additions, {}), 0);
      expect(j.entries, isEmpty);
      expect(j.days.length, 5);
    },
  );
  test('Clue avoids conflicting repeats and unknown labels; Drip excludes ignored observations', () {
    final j = Journal();
    final clue = CycleImport(
      jsonEncode([
        for (final option in ['medium', 'heavy'])
          {
            'type': 'period',
            'value': {'option': option},
            'date': day,
          },
        {
          'type': 'period',
          'value': {'option': 'light'},
          'date': second,
        },
        {'type': 'period', 'value': 'very_heavy', 'date': '2026-01-03'},
      ]),
      j,
      today,
    );
    expect(clue.source.ambiguous, {day});
    expect(clue.availableLevels(j, clue.additions), {second: 'light'});
    final drip = CycleImport(
      jsonEncode({
        'cycleDays': [
          {
            'date': day,
            'bleeding': {'value': 'light', 'exclude': true},
          },
          {
            'date': second,
            'bleeding': {'value': 'heavy'},
          },
        ],
      }),
      j,
      today,
    );
    expect(drip.availableLevels(j, drip.additions), {second: 'heavy'});
  });
  test(
    'Keep unselected dates out and recheck freshly edited fields on apply',
    () {
      final j = Journal()..record(day, {'note': 'local'});
      final p = CycleImport(csv, j, today);
      final approved = p.availableLevels(j, p.additions);
      j.record(second, {'flow': 'spot', 'mood': 4});
      expect(p.applySelection(j, {day, second}, approved), 1);
      expect(j.entries[day], {'flow': 'light', 'note': 'local'});
      expect(j.entries[second], {'flow': 'spot', 'mood': 4});
      expect(j.entries.length, 2);
      expect(j.days, {day, second});
      expect(Journal.read(jsonEncode(j.json())).entries, j.entries);
    },
  );
  test('Stale calendar invalidates the plan without writing', () {
    final j = Journal();
    final p = CycleImport(csv, j, today);
    j.days.add('2026-03-01');
    expect(
      () => p.applySelection(j, p.additions, p.source.intensities),
      throwsStateError,
    );
    expect(j.days, {'2026-03-01'});
    expect(j.entries, isEmpty);
  });
  testWidgets('Existing dates are optional and never silently filled', (
    t,
  ) async {
    final j = Journal()
      ..days.addAll([day, second])
      ..record(day, {'note': 'keep'})
      ..record(second, {'flow': 'medium'});
    await t.pumpWidget(
      MaterialApp(home: TransferPage(j, (f) => f(), pick: () async => csv)),
    );
    Future<void> tap(String label) async {
      final finder = find.text(label);
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    await tap('Выбрать файл');
    await tap('Перенести интенсивность');
    await tap('Добавить даты и отметки');
    expect(j.entries[day], {'note': 'keep'});
    expect(j.entries['2026-02-01'], {'flow': 'medium'});
    await tap('Выбрать файл');
    await tap('Дополнить прежние даты');
    await tap('Дополнить дневник');
    expect(j.entries[day], {'note': 'keep', 'flow': 'light'});
    expect(j.entries[second], {'flow': 'medium'});
    await tap('Выбрать файл');
    expect(find.text('Дополнить прежние даты'), findsNothing);
  });
}
