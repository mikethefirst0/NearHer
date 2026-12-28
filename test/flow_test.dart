import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/main.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/legacy.dart';

void main() {
  final t = DateTime.utc(2026, 12, 25);
  test('Completed only; median differs from arithmetic forecast', () {
    final r = Rhythm(
      [0, 27, 56, 101].map((n) => iso(t.subtract(Duration(days: n)))),
      t,
    );
    expect(r.typical, 29);
    expect(r.average, 34);
    expect(r.day, 1);
    expect(Rhythm([], t).day, isNull);
    expect(Rhythm([iso(t)], t).average, 28);
  });
  test('Leap day, one-day gap, exclusion, pause, phases', () {
    final r = Rhythm(
      ['2024-02-28', '2024-03-01', '2024-03-29'],
      DateTime.utc(2024, 3, 29),
      excluded: {'2024-02-28'},
    );
    expect(r.periods.last.length, 3);
    expect(r.average, isNull);
    for (final e in {
      1: 'menstrual',
      12: 'follicular',
      13: 'ovulation',
      16: 'ovulation',
      17: 'luteal',
    }.entries) {
      final days = [iso(t.subtract(Duration(days: e.key - 1)))];
      expect(Rhythm(days, t).phase, e.value);
      expect(Rhythm(days, t, paused: true).window, isNull);
    }
  });
  test(
    'Synthetic Tauri store is projected in memory, not restored as full backup',
    () {
      final raw = jsonEncode({
        'cycles': jsonEncode([
          {
            'startDate': '2024-02-28',
            'cycleLength': 30,
            'periodLength': 3,
            'excludeFromPrediction': true,
          },
        ]),
      });
      final j = projectLegacy(raw);
      expect(j.days, contains('2024-02-29'));
      expect(j.excluded, contains('2024-02-28'));
      expect(() => projectLegacy('{"cycles":[]}'), throwsFormatException);
    },
  );
  test('Journal round trip preserves settings, habits and exclusions', () {
    final j = Journal()
      ..example(t)
      ..partner = false
      ..paused = true;
    j.excluded.add(j.days.first);
    j.habits.add('a');
    j.feelings[iso(t)] = 'low_energy';
    expect(Journal.read(jsonEncode(j.json())).json(), j.json());
    expect(() => Journal.read('{"version":2}'), throwsFormatException);
  });
  test('Only opted-in fields and valid snapshots', () {
    final r = Rhythm([iso(t)], t);
    final s = Snapshot.make(r, 'low_energy', {'phase'}, t);
    expect(jsonDecode(s).keys.toList(), [
      'schemaVersion',
      'sharingEnabled',
      'publishedAt',
      'phase',
    ]);
    expect(Snapshot.parse(s).phase, 'menstrual');
    for (final patch in [
      {'cycles': []},
      {'phase': 'invalid'},
      {'sharingEnabled': false},
      {
        'nextPeriodWindow': {
          'startDate': '2024-02-30',
          'endDate': '2024-03-01',
        },
      },
    ]) {
      expect(
        () => Snapshot.parse(jsonEncode({...jsonDecode(s) as Map, ...patch})),
        throwsFormatException,
      );
    }
    expect(() => Snapshot.make(r, null, {}, t), throwsFormatException);
  });
  test('v1 frames in reverse order, duplicates, malformed headers', () {
    final s = Snapshot.make(Rhythm([iso(t)], t), 'low_energy', {
      'phase',
      'dayStatus',
      'nextPeriodWindow',
    }, t);
    final chunks = frames(s, size: 42).reversed.toList();
    final a = Assembly();
    expect(a.add(chunks.first), isNull);
    expect(a.add(chunks.first), isNull);
    for (final f in chunks.skip(1).take(chunks.length - 2)) {
      expect(a.add(f), isNull);
    }
    expect(a.add(chunks.last), s);
    expect(() => Assembly().add('cpair-qr:v1:0/2:data'), throwsFormatException);
  });
  testWidgets('Start empty, mark, persist, undo, enter calendar', (
    tester,
  ) async {
    final j = Journal();
    String? persisted;
    await tester.pumpWidget(
      NearHerApp(j, (v) async {
        persisted = jsonEncode(v.json());
      }),
    );
    await tester.tap(find.text('Для себя'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Начать с нуля'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Отметить день месячных'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отметить день месячных'));
    await tester.pumpAndSettle();
    expect(Journal.read(persisted!).days.length, 1);
    await tester.tap(find.text('Отменить'));
    await tester.pumpAndSettle();
    expect(j.days, isEmpty);
    await tester.tap(find.text('Календарь'));
    await tester.pumpAndSettle();
    expect(find.text('Отметки менструации'), findsOneWidget);
  });
  testWidgets('Partner never renders the owner journal', (tester) async {
    final j = Journal()
      ..example(t)
      ..partner = true;
    await tester.pumpWidget(NearHerApp(j, (_) async {}));
    await tester.pumpAndSettle();
    expect(find.text('Получить сводку'), findsOneWidget);
    expect(find.text('Календарь'), findsNothing);
    expect(find.text('Анализ'), findsNothing);
  });
  testWidgets('Compact owner viewport with enlarged text', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await tester.pumpWidget(
      NearHerApp(Journal()..partner = false, (_) async {}),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
