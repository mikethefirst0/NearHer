import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/backup.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/report.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/trends.dart';

void main() {
  final day = DateTime.utc(2026, 12, 25, 12);
  final key = iso(day);
  test('Sleep accepts hours and h:mm, not clock overflow', () {
    expect(parseSleep('7:30'), 450);
    expect(parseSleep('8'), 480);
    expect(parseSleep('24:00'), 1440);
    for (final raw in ['24:01', '-2', '7:75', '2.3', '']) {
      expect(parseSleep(raw), isNull);
    }
  });
  test('Missing values are not zeros; tag casing is normalized', () {
    final j = Journal()
      ..record(key, {
        'sleepMinutes': 420,
        'tags': ['Бег'],
      })
      ..record('2026-12-23', {
        'sleepMinutes': 480,
        'tags': ['бег'],
      })
      ..record('2026-12-24', {'mood': 3});
    final o = Observations(j, day);
    expect(o.meanSleep, 450);
    expect(o.tags['бег']!.length, 2);
    expect(recentTags(j), ['Бег']);
    expect(Observations(Journal(), day).meanSleep, isNull);
  });
  test('Invalid private metrics fail before storage', () {
    for (final data in <Map<String, dynamic>>[
      {'sleepMinutes': 1441},
      {
        'tags': ['a', 'A'],
      },
      {
        'tags': [42],
      },
      {'sleepMinutes': -1},
    ]) {
      expect(() => Journal()..record(key, data), throwsFormatException);
    }
  });
  test('Persist and restore private fields without sharing them', () async {
    final j = Journal()
      ..partner = false
      ..record(key, {
        'sleepMinutes': 431,
        'tags': ['privateTag'],
        'pain': 2,
      });
    j.feelings[iso(day.toLocal())] = 'normal_day';
    final code = await backupCode();
    final restored = await unsealJournal(await sealJournal(j, code), code);
    expect(restored.entries, j.entries);
    expect(Journal.read(jsonEncode(j.json())).entries, j.entries);
    final report = DoctorReport(j, day, 1, symptoms: true);
    final wire = outbound(j, {'dayStatus'}, day);
    expect(wire, isNotNull);
    for (final text in [report.csv, report.html, wire!]) {
      expect(text, isNot(contains('privateTag')));
      expect(text, isNot(contains('sleepMinutes')));
      expect(text, isNot(contains('431')));
    }
  });
  testWidgets('Save sleep and custom tags from the editor', (t) async {
    final j = Journal()
      ..disabledFields.addAll(
        labels.keys.where((e) => e != 'sleepMinutes' && e != 'tags'),
      );
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => editDay(ctx, j, day, (f) => f()),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await tap('Open');
    for (final p in [
      ('Указать длительность', '7:30'),
      ('Своя метка', 'Чтение'),
    ]) {
      await tap(p.$1);
      await t.enterText(find.byKey(const ValueKey('privateValue')), p.$2);
      await tap('Готово');
    }
    await tap('Сохранить запись');
    expect(j.entries[key]!['sleepMinutes'], 450);
    expect(j.entries[key]!['tags'], ['Чтение']);
    await tap('Open');
    await tap('Чтение');
    await tap('Сохранить запись');
    expect(j.entries[key], {'sleepMinutes': 450});
  });
}
