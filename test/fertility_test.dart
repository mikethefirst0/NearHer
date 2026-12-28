import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/calendar.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/cycle_profile.dart';
import 'package:nearher/fertility.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/snapshot.dart';

void main() {
  final start = DateTime.utc(2026, 12, 21);
  final now = DateTime.utc(2026, 12, 25);
  Journal demo() => Journal()
    ..partner = false
    ..days.addAll([
      for (final i in [0, 28, 56]) iso(start.subtract(Duration(days: i))),
    ]);
  FertilityEstimate? estimate(Journal j) =>
      FertilityEstimate.forOwner(j, j.rhythm(now));
  test(
    'Explicit local opt-in, legacy default and unchanged partner payload',
    () {
      final j = demo();
      String wire() => Snapshot.make(j.rhythm(now), null, {
        'phase',
        'nextPeriodWindow',
      }, now);
      final before = wire();
      expect(estimate(j), isNull);
      j.estimateFertileWindow = true;
      expect(wire(), before);
      final map = j.json();
      expect(estimate(Journal.read(jsonEncode(map))), isNotNull);
      map.remove('estimateFertileWindow');
      expect(estimate(Journal.read(jsonEncode(map))), isNull);
      map['estimateFertileWindow'] = 'true';
      expect(estimate(Journal.read(jsonEncode(map))), isNull);
      j.discreet = true;
      expect(estimate(j), isNull);
      j.discreet = false;
      j.partner = true;
      expect(estimate(j), isNull);
    },
  );
  test('Six calendar dates span a year boundary; manual selection uses its own length', () {
    final j = demo()..estimateFertileWindow = true;
    final range = estimate(j)!;
    expect(iso(range.start), '2026-12-29');
    expect(iso(range.end), '2027-01-03');
    expect(range.contains(date('2026-12-28')), isFalse);
    expect(range.contains(range.end), isTrue);
    expect(range.contains(date('2027-01-04')), isFalse);
    j.autoLengths = false;
    j.fallback = 30;
    expect(iso(estimate(j)!.end), '2027-01-05');
    expect(FertilityEstimate.forOwner(j, j.rhythm(date('2027-02-01'))), isNull);
  });
  test(
    'Count within selected depth; suppress exclusions, overlap and pause',
    () {
      final j = demo()..estimateFertileWindow = true;
      j.limit = 2;
      expect(estimate(j), isNull);
      j.limit = 3;
      j.excluded.add(iso(start.subtract(const Duration(days: 28))));
      expect(estimate(j), isNull);
      j.excluded.clear();
      j.paused = true;
      expect(estimate(j), isNull);
      j.paused = false;
      expect(estimate(j), isNotNull);
      j.autoLengths = false;
      j.fallback = 21;
      j.days.add('2026-12-22');
      expect(estimate(j), isNull);
    },
  );
  testWidgets(
    'Settings show exact missing data and pause without deleting the preference',
    (t) async {
      final j = demo()..days.remove(iso(start));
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
      final toggle = find.byKey(const ValueKey('fertile-toggle'));
      await t.ensureVisible(toggle);
      await t.pumpAndSettle();
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(find.textContaining('Учтено: 2 из 3'), findsOneWidget);
      j.paused = true;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: CycleProfile(j, (f) => f())),
          ),
        ),
      );
      expect(find.textContaining('Прогнозы на паузе'), findsOneWidget);
      expect(j.estimateFertileWindow, isTrue);
    },
  );
  testWidgets('Month markers coexist with events; a draft has no estimate', (
    t,
  ) async {
    final j = demo()..estimateFertileWindow = true;
    j.dates['Пример'] = '2026-12-30';
    Future<void> show({bool draft = false}) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Calendar(
                now,
                j,
                (_) {},
                month: true,
                draft: draft ? PeriodDraft(j.days, now) : null,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    await show();
    expect(find.byType(FertilityNote), findsOneWidget);
    expect(find.byKey(const ValueKey('fertile-2026-12-30')), findsOneWidget);
    expect(find.text('Важная дата'), findsOneWidget);
    await show(draft: true);
    expect(find.byType(FertilityNote), findsNothing);
    j.paused = true;
    await show();
    expect(find.byType(FertilityNote), findsNothing);
  });
}
