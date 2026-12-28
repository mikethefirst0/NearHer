import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/transfer.dart';
import 'package:nearher/report.dart';

void main() {
  final today = DateTime.utc(2026, 12, 25);
  const csv =
      'period_start,period_end\n2026-01-01,2026-01-05\n2026-02-30,2026-03-02\n"2026-02-01,"2026-02-05\n2026-02-10,2026-02-05\n2026-03-01,2026-03-04,extra\n2026-02-01,2026-02-04';
  test(
    'Flo operationalData: partial dates, duplicates, future and predictions',
    () {
      final j = Journal();
      final raw = jsonEncode({
        'operationalData': {
          'cycles': [
            for (int i = 0; i < 2; i++)
              {
                'period_start_date': '2026-01-30',
                'period_end_date': '2026-02-02',
              },
            {'period_start_date': '2026-02-28'},
            {'period_start_date': '2026-03-26', 'predicted': true},
            {'period_start_date': '2027-01-01'},
            {
              'period_start_date': '2026-04-30',
              'period_end_date': '2026-04-01',
            },
          ],
          'notes': ['ignored'],
        },
      });
      final p = CycleImport(raw, j, today);
      expect(p.source.format, 'Flo JSON');
      expect(p.source.startsOnly, 1);
      expect(p.duplicates, 1);
      expect(p.source.invalid, 2);
      expect(p.additions, {
        '2026-01-30',
        '2026-01-31',
        '2026-02-01',
        '2026-02-02',
        '2026-02-28',
      });
      expect(j.days, isEmpty);
      j.days.addAll(p.additions);
      expect(CycleImport(raw, j, today).additions, isEmpty);
    },
  );
  test(
    'Clue measurements: local dates, no missing days filled or notes imported',
    () {
      final raw = jsonEncode([
        {
          'type': 'period',
          'date': '2026-01-01T23:00:00-05:00',
          'value': {'option': 'heavy'},
        },
        {
          'type': 'spotting',
          'date': '2026-01-02',
          'value': {'option': 'light'},
        },
        {
          'type': 'period',
          'date': '2026-01-03',
          'value': {'option': 'very_heavy'},
        },
        {'type': 'mood', 'date': '2026-01-04', 'value': 'heavy'},
        {'type': 'period', 'date': '2026-01-05', 'value': 'spotting'},
      ]);
      final p = CycleImport(raw, Journal(), today);
      expect(p.source.format, 'Clue JSON');
      expect(p.additions, {'2026-01-01', '2026-01-03'});
      expect(p.groups.length, 1);
      expect(p.source.ignored, 3);
    },
  );
  test('Mixed CSV keeps good rows and counts invalid lines', () {
    final p = CycleImport(csv, Journal(), today);
    expect(p.additions.length, 9);
    expect(p.source.invalidRows, [3, 4, 5, 6]);
    expect(p.groups.length, 2);
  });
  test('Russian headers and tab-separated daily flow', () {
    expect(
      CycleImport(
        '﻿Дата начала;Длительность менструации\n05.03.2026;3',
        Journal(),
        today,
      ).additions.length,
      3,
    );
    expect(
      CycleImport(
        'date\tflow\n2026-02-15\tlight\n2026-02-16\tspotting\n2026-02-17\theavy',
        Journal(),
        today,
      ).additions.length,
      2,
    );
  });
  test('Invalid input never changes the journal', () {
    final j = Journal()..days.add('2026-04-09');
    for (final raw in [
      '',
      '{}',
      '[',
      '{"cycles":"[]"}',
      'date,flow\n2026-01-01,heavy\u0000',
      'period_start,period_length\n2026-01-01,31\n2026-01-02,x',
      'date,category,value\n2026-01-02,mood,heavy',
      'a' * (8388608 + 1),
    ]) {
      expect(() => CycleImport(raw, j, today), throwsFormatException);
    }
    expect(j.days, {'2026-04-09'});
  });
  testWidgets('Preview, deselect one period, apply once, duplicates disabled', (
    t,
  ) async {
    final j = Journal();
    await t.pumpWidget(
      MaterialApp(home: TransferPage(j, (f) => f(), pick: () async => csv)),
    );
    Future<void> tap(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap('Выбрать файл');
    expect(j.days, isEmpty);
    await tap('Выбрать периоды');
    await tap('01.01.2026');
    expect(j.days, isEmpty);
    await tap('Добавить в календарь');
    expect(j.days.length, 4);
    expect(j.days.contains('2026-02-04'), true);
    await tap('Выбрать файл');
    await tap('Отменить импорт');
    expect(j.days.length, 4);
    j.days.addAll(CycleImport(csv, j, today).additions);
    await tap('Выбрать файл');
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Добавить в календарь'),
          )
          .onPressed,
      isNull,
    );
  });
  test(
    'Report uses completed nonexcluded intervals, shows end dates and spread',
    () {
      final j = Journal();
      for (final start in [
        '2026-08-01',
        '2026-09-08',
        '2026-10-03',
        '2026-11-03',
        '2026-12-01',
      ]) {
        for (int i = 0; i < 5; i++) {
          j.days.add(iso(date(start).add(Duration(days: i))));
        }
      }
      j.excluded.add('2026-08-01');
      final report = DoctorReport(j, today, 6);
      expect(report.lengths, [25, 28, 31]);
      expect(report.mean, 28);
      expect(report.periodMean, 5);
      expect(report.cycles.length, 5);
      expect(report.cycles.first.last, '2026-12-05');
      expect(report.cycles[1][4], '2026-11-30');
      for (final text in [report.csv, report.html]) {
        expect(text, contains('-3 … 3'));
        expect(text, contains('Разброс'));
      }
      expect(
        DoctorReport(Journal(), today, 12).html,
        contains('Нет завершённых'),
      );
    },
  );
}
