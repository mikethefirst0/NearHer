import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/trends.dart';
import 'package:nearher/care.dart';
import 'package:nearher/envelope.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/main.dart';
import 'package:nearher/guard.dart';
import 'package:nearher/report.dart';

void main() {
  testWidgets('Locked at launch, after background and on failed verification', (
    tester,
  ) async {
    bool accept = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      MaterialApp(
        home: PrivacyGate(
          enabled: true,
          verify: () async => accept,
          child: const Text('Synthetic content'),
        ),
      ),
    );
    expect(find.text('Synthetic content'), findsNothing);
    await tester.tap(find.text('Разблокировать'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic content'), findsNothing);
    accept = true;
    await tester.tap(find.text('Разблокировать'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic content'), findsOneWidget);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('Synthetic content'), findsNothing);
  });
  final today = DateTime.utc(2026, 12, 25);
  test('Round trip synthetic v1 envelope and reject other pair', () async {
    final payload = jsonEncode({
      'schemaVersion': 1,
      'publishedAt': today.toIso8601String(),
      'sharingEnabled': true,
      'phase': 'menstrual',
    });
    expect(Snapshot.parse(payload).phase, 'menstrual');
    final code = await newCode();
    final a = await protect(payload, code), b = await protect(payload, code);
    expect(a == b, isFalse);
    expect(await openEnvelope(a, code) == payload, true);
    await expectLater(openEnvelope(b, await newCode()), throwsA(anything));
    await expectLater(openEnvelope(payload, code), throwsFormatException);
  });
  test('Preview 0.1 data survives and custom routines keep IDs', () {
    final original = Journal()..habits.add('2026-12-25:Размяться');
    final map = original.json()
      ..remove('routines')
      ..remove('entries');
    final j = Journal.read(jsonEncode(map));
    expect(j.saveRoutine('Прогулка', id: 'Размяться'), true);
    expect(j.habits.contains('2026-12-25:Размяться'), true);
    expect(j.saveRoutine(' прогулка '), false);
    expect(j.saveRoutine('Чай'), true);
    expect(j.saveRoutine('Сон'), true);
    expect(j.saveRoutine('Шестая'), false);
  });
  test('Private journal stays out of summary, requests opt in separately', () {
    final j = Journal()..example(today);
    j.record(iso(today), {'sex': 'intimate', 'note': 'synthetic', 'pain': 3});
    final restored = Journal.read(jsonEncode(j.json()));
    expect(restored.entries[iso(today)]!['pain'], 3);
    final s = Snapshot.make(
      j.rhythm(today),
      null,
      {'careChecklist'},
      today,
      requests: ['movie', 'invalid', 'movie'],
    );
    expect(Snapshot.parse(s).requests, ['movie']);
    expect(jsonDecode(s).keys.toList(), [
      'schemaVersion',
      'sharingEnabled',
      'publishedAt',
      'careChecklist',
    ]);
  });
  test('Six measurements, missing days and independent time filters', () {
    final j = Journal();
    for (int i = 0; i < 6; i++) {
      j.record(iso(today.subtract(Duration(days: i * 2))), {
        'temperature': i < 3 ? 36.7 : 36.4,
        'pain': 4,
        'mood': 2,
      });
    }
    final o = Observations(j, today);
    expect(o.shift, true);
    expect(o.delta, closeTo(.3, .00001));
    expect(o.pain, 6);
    expect(o.mood, 6);
    expect(Observations(j, today, span: 7).delta, isNull);
  });
  test('Chapters are gradual without streaks', () {
    expect(availableLessons({'a:1', 'a:2'}, {}), 2);
    expect(availableLessons({'a:1', 'b:2'}, {'0'}), 3);
    expect(availableLessons({'a:1', 'b:2', 'c:3'}, {'0', '1', '2'}), 4);
  });
  testWidgets('Diary handles invalid temperature, decimal comma and save', (
    tester,
  ) async {
    final j = Journal()..partner = false;
    await tester.pumpWidget(NearHerApp(j, (_) async {}));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Записать симптомы'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Записать симптомы'));
    await tester.pumpAndSettle();
    expect(find.byType(EntryPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pain4')));
    final field = find.byKey(const ValueKey('temperature'));
    await tester.scrollUntilVisible(
      field,
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(field, '41');
    await tester.tap(find.text('Сохранить запись'));
    await tester.pumpAndSettle();
    expect(j.entries, isEmpty);
    expect(find.text('Укажите от 35 до 40 °C'), findsOneWidget);
    await tester.enterText(field, '36,7');
    await tester.tap(find.text('Сохранить запись'));
    await tester.pumpAndSettle();
    expect(j.entries.values.single['temperature'], 36.7);
    expect(j.entries.values.single['pain'], 4);
  });
  test('Report explicit fields, date range and privacy', () {
    final j = Journal()..example(today);
    j.record(iso(today), {
      'note': 'private',
      'sex': 'intimate',
      'pain': 3,
      'temperature': 36.43,
    });
    final report = DoctorReport(j, today, 3, symptoms: true);
    expect(report.cycles.length, 3);
    expect(report.entries.length, 7);
    expect(report.html.contains('private'), false);
    expect(report.csv.contains('intimate'), false);
    expect(report.csv.contains('36.43'), true);
    expect(DoctorReport(j, today, 3).entries, isEmpty);
  });
}
