import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/care.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/cycle_profile.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/planning.dart';
import 'package:nearher/snapshot.dart';

void main() {
  final today = DateTime.utc(2026, 12, 25);
  Journal sample(int spread) {
    final j = Journal()..partner = false;
    var d = today;
    j.days.add(iso(d));
    for (final n in [25, 26, 25 + spread]) {
      d = d.subtract(Duration(days: n));
      for (int i = 0; i < 4; i++) {
        j.days.add(iso(d.add(Duration(days: i))));
      }
    }
    return j;
  }

  test('Regularity uses completed eligible intervals and original cutoffs', () {
    for (final e in {
      7: 'Длины циклов близки',
      8: 'Длины немного различаются',
      9: 'Длины немного различаются',
      10: 'Длины заметно различаются',
    }.entries) {
      final j = sample(e.key);
      expect(j.rhythm(today).regularity, e.value);
      j.excluded.add(iso(today.subtract(const Duration(days: 25))));
      expect(j.rhythm(today).regularity, 'Пока мало данных');
    }
  });
  test(
    'Manual planning agrees with summary and never replaces observed medians',
    () {
      final j = sample(7)
        ..autoLengths = false
        ..lifeStage = 'postpartum'
        ..fallback = 31
        ..periodHint = 6;
      final r = Journal.read(jsonEncode(j.json())).rhythm(today);
      expect(r.typical, 26);
      expect(r.markingDays, 6);
      expect(r.next, today.add(const Duration(days: 31)));
      expect(Projection(r).duration, 6);
      expect(Projection(r).checks, isEmpty);
      final raw = Snapshot.make(r, null, {'nextPeriodWindow'}, today);
      expect(raw, isNot(contains('postpartum')));
      expect(Snapshot.parse(raw).end, iso(today.add(const Duration(days: 36))));
      j.autoLengths = true;
      final a = j.rhythm(today);
      expect(a.average, 28);
      expect(a.forecastDays, 4);
      expect(a.window!['endDate'], iso(today.add(const Duration(days: 31))));
      expect(j.fallback, 31);
      j.excluded.add(iso(today));
      expect(j.rhythm(today).window, isNull);
      j.autoLengths = false;
      expect(j.rhythm(today).next, isNull);
      j.excluded.clear();
      j.paused = true;
      expect(j.rhythm(today).next, isNull);
    },
  );
  test('Legacy defaults, unknown life stage and single period fallback', () {
    final map = Journal().json()
      ..remove('lifeStage')
      ..remove('autoLengths');
    final j = Journal.read(jsonEncode(map))..periodHint = 7;
    expect(j.autoLengths, isTrue);
    expect(j.lifeStage, 'unspecified');
    expect(j.rhythm(today).next, isNull);
    j.days.add(iso(today));
    expect(
      j.rhythm(today).window!['endDate'],
      iso(today.add(const Duration(days: 34))),
    );
    map['lifeStage'] = 'other';
    expect(Journal.read(jsonEncode(map)).lifeStage, 'unspecified');
  });
  testWidgets('Mode, stage and stepper bounds persist locally', (t) async {
    final j = Journal()
      ..fallback = 21
      ..periodHint = 10;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (_, update) => CycleProfile(j, update),
            ),
          ),
        ),
      ),
    );
    Finder key(String s) => find.byKey(ValueKey(s));
    await t.tap(key('auto-lengths'));
    await t.pumpAndSettle();
    expect(j.autoLengths, isFalse);
    expect(t.widget<IconButton>(key('cycle-minus')).onPressed, isNull);
    expect(t.widget<IconButton>(key('period-plus')).onPressed, isNull);
    await t.tap(key('cycle-plus'));
    await t.pumpAndSettle();
    await t.ensureVisible(key('life-stage'));
    await t.tap(key('life-stage'));
    await t.pumpAndSettle();
    await t.tap(find.text('После родов').last);
    await t.pumpAndSettle();
    final restored = Journal.read(jsonEncode(j.json()));
    expect(restored.lifeStage, 'postpartum');
    expect(restored.fallback, 22);
    expect(restored.paused, isFalse);
    expect(restored.autoLengths, isFalse);
  });
  testWidgets(
    'Collapsing care path preserves practice and current reflection',
    (t) async {
      final actions = <String>{'day:0'};
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CarePath('day', actions, {}, (_) {}, (_) {}, reset: () {}),
            ),
          ),
        ),
      );
      await t.tap(find.byTooltip('Свернуть путь заботы'));
      await t.pumpAndSettle();
      expect(find.text('Ситуация для размышления'), findsNothing);
      await t.tap(find.byTooltip('Развернуть путь заботы'));
      await t.pumpAndSettle();
      expect(
        t.widget<CheckboxListTile>(find.byType(CheckboxListTile).first).value,
        isTrue,
      );
      expect(actions, {'day:0'});
    },
  );
}
