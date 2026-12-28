import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:nearher/backup.dart';
import 'package:nearher/data_center.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart';
import 'package:nearher/main.dart';
import 'package:nearher/style.dart';
import 'package:nearher/visit_prep_ui.dart';
import 'package:nearher/visits.dart';
import 'package:nearher/visits_ui.dart';

final today = DateTime.utc(2026, 12, 28);

VisitRecord visit({
  String id = 'v1',
  String day = '2026-12-20',
  String doctor = 'Gynecologist',
  String clinic = '',
  String reason = '',
  String outcome = '',
  String? nextOn,
}) => VisitRecord(
  id: id,
  day: day,
  doctor: doctor,
  clinic: clinic,
  reason: reason,
  outcome: outcome,
  nextOn: nextOn,
);

Journal sampleJournal() => Journal()
  ..partner = false
  ..visits.add(
    visit(
      id: 'v1',
      day: '2026-12-20',
      doctor: 'Gynecologist',
      clinic: 'City clinic',
      reason: 'Heavy periods',
      outcome: 'Iron 50 mg\nRepeat blood test',
      nextOn: '2027-01-15',
    ),
  )
  ..visits.add(visit(id: 'v2', day: '2026-11-10', doctor: 'Therapist'));

void expectNoCyrillic(WidgetTester t) {
  final cyrillic = RegExp('[А-Яа-яЁё]');
  for (final w in t.widgetList<RichText>(find.byType(RichText))) {
    final s = w.text.toPlainText();
    expect(cyrillic.hasMatch(s), isFalse, reason: 'Untranslated text: $s');
  }
  for (final w in t.widgetList<Tooltip>(find.byType(Tooltip))) {
    final s = w.message ?? '';
    expect(cyrillic.hasMatch(s), isFalse, reason: 'Untranslated tooltip: $s');
  }
}

Future<void> reveal(
  WidgetTester t,
  Finder finder, {
  double delta = 240,
  int maxScrolls = 80,
}) async {
  await t.scrollUntilVisible(
    finder,
    delta,
    scrollable: find.byType(Scrollable).first,
    maxScrolls: maxScrolls,
  );
  await t.pumpAndSettle();
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester t, Finder finder) async {
  await t.pumpAndSettle();
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> pumpVisits(WidgetTester t, Journal j, {Key? key}) async {
  await t.pumpWidget(
    MaterialApp(home: VisitLogPage(j, today, (a) => a(), key: key)),
  );
  await t.pumpAndSettle();
}

Future<void> expandVisit(WidgetTester t, String id) async {
  final card = find.byKey(ValueKey('visit-card-$id'));
  await reveal(t, card);
  await t.tap(card);
  await t.pumpAndSettle();
}

void main() {
  tearDown(() => english = false);

  group('Visit model', () {
    test('validates fields, dates and cleaning', () {
      expect(() => visit(id: ''), throwsFormatException);
      expect(() => visit(id: 'bad id'), throwsFormatException);
      expect(() => visit(id: 'a' * 33), throwsFormatException);
      expect(() => visit(day: '2026-02-30'), throwsFormatException);
      expect(() => visit(day: '28.12.2026'), throwsFormatException);
      expect(() => visit(doctor: '   '), throwsFormatException);
      expect(() => visit(doctor: 'a' * 81), throwsFormatException);
      expect(() => visit(doctor: 'Bad\nname'), throwsFormatException);
      expect(() => visit(clinic: 'a' * 81), throwsFormatException);
      expect(() => visit(clinic: 'Bad\tclinic'), throwsFormatException);
      expect(() => visit(reason: 'a' * 161), throwsFormatException);
      expect(() => visit(reason: 'Bad\x7freason'), throwsFormatException);
      expect(() => visit(outcome: 'a' * 601), throwsFormatException);
      expect(() => visit(outcome: 'Bad\x7foutcome'), throwsFormatException);
      expect(() => visit(nextOn: '2027-02-30'), throwsFormatException);
      expect(() => visit(nextOn: '15.01.2027'), throwsFormatException);
      expect(
        () => visit(day: '2026-12-20', nextOn: '2026-12-19'),
        throwsFormatException,
      );

      final v = visit(
        id: 'v_1-a',
        day: ' 2026-12-20 ',
        doctor: '  Gynecologist  ',
        clinic: '  City clinic ',
        reason: '  Heavy periods ',
        outcome: '  Iron 50 mg\nRepeat blood test  ',
        nextOn: '   ',
      );
      expect(v.day, '2026-12-20');
      expect(v.doctor, 'Gynecologist');
      expect(v.clinic, 'City clinic');
      expect(v.reason, 'Heavy periods');
      expect(v.outcome, 'Iron 50 mg\nRepeat blood test');
      expect(v.nextOn, isNull);
      expect(v.when, DateTime.utc(2026, 12, 20));
      expect(v.next, isNull);

      final sameDay = visit(day: '2026-12-20', nextOn: ' 2026-12-20 ');
      expect(sameDay.nextOn, '2026-12-20');
      expect(sameDay.next, DateTime.utc(2026, 12, 20));
      expect(isValidVisitDate('2026-02-28'), isTrue);
      expect(isValidVisitDate('2026-02-29'), isFalse);
      expect(isValidVisitDate('2026-2-8'), isFalse);

      final json = v.toJson();
      expect(json.keys.toSet(), {
        'id',
        'day',
        'doctor',
        'clinic',
        'reason',
        'outcome',
        'nextOn',
      });
      expect(json['nextOn'], isNull);
      final back = VisitRecord.fromJson(jsonDecode(jsonEncode(json)));
      expect(back.id, v.id);
      expect(back.day, v.day);
      expect(back.doctor, v.doctor);
      expect(back.clinic, v.clinic);
      expect(back.reason, v.reason);
      expect(back.outcome, v.outcome);
      expect(back.nextOn, isNull);
    });

    test('accepts boundary lengths and keeps dates strict', () {
      final longest = visit(
        id: 'a' * 32,
        doctor: 'd' * maxVisitDoctorLength,
        clinic: 'c' * maxVisitClinicLength,
        reason: 'r' * maxVisitReasonLength,
        outcome: 'o' * maxVisitOutcomeLength,
        nextOn: '2026-12-20',
      );
      expect(longest.id.length, 32);
      expect(longest.doctor.length, maxVisitDoctorLength);
      expect(longest.clinic.length, maxVisitClinicLength);
      expect(longest.reason.length, maxVisitReasonLength);
      expect(longest.outcome.length, maxVisitOutcomeLength);
      expect(longest.nextOn, '2026-12-20');

      expect(visit(id: 'a_b-9').id, 'a_b-9');
      expect(() => visit(id: 'a.b'), throwsFormatException);
      expect(() => visit(id: 'ид'), throwsFormatException);
      expect(() => visit(id: 'a' * 33), throwsFormatException);
      expect(() => visit(outcome: 'Line\tTab'), throwsFormatException);
      expect(() => visit(outcome: 'Line\r\nBreak'), throwsFormatException);
      expect(
        () => visit(doctor: 'd' * (maxVisitDoctorLength + 1)),
        throwsFormatException,
      );
      expect(
        () => visit(clinic: 'c' * (maxVisitClinicLength + 1)),
        throwsFormatException,
      );
      expect(
        () => visit(reason: 'r' * (maxVisitReasonLength + 1)),
        throwsFormatException,
      );
      expect(
        () => visit(outcome: 'o' * (maxVisitOutcomeLength + 1)),
        throwsFormatException,
      );

      expect(isValidVisitDate('2026-12-20'), isTrue);
      expect(isValidVisitDate(' 2026-12-20 '), isFalse);
      expect(isValidVisitDate('2026-12-32'), isFalse);
      expect(isValidVisitDate(''), isFalse);

      final blankNext = VisitRecord.fromJson({
        ...visit(id: 'blank').toJson(),
        'nextOn': '   ',
      });
      expect(blankNext.nextOn, isNull);
      expect(blankNext.next, isNull);
      final sameDay = visit(day: '2026-12-20', nextOn: ' 2026-12-20 ');
      expect(sameDay.nextOn, '2026-12-20');
      expect(sameDay.next, DateTime.utc(2026, 12, 20));
    });

    test('parses JSON strictly', () {
      final good = visit(id: 'v1', nextOn: '2027-01-15').toJson();
      expect(VisitRecord.fromJson(good).nextOn, '2027-01-15');

      expect(() => VisitRecord.fromJson(null), throwsFormatException);
      expect(() => VisitRecord.fromJson('string'), throwsFormatException);
      expect(
        () =>
            VisitRecord.fromJson(Map<String, dynamic>.from(good)..remove('id')),
        throwsFormatException,
      );
      expect(
        () => VisitRecord.fromJson({...good, 'extra': 'x'}),
        throwsFormatException,
      );
      expect(
        () => VisitRecord.fromJson({...good, 'id': 1}),
        throwsFormatException,
      );
      expect(
        () => VisitRecord.fromJson({...good, 'nextOn': 20270115}),
        throwsFormatException,
      );
      expect(
        () => VisitRecord.fromJson({...good, 'doctor': '  '}),
        throwsFormatException,
      );
      expect(
        () => VisitRecord.fromJson({
          ...good,
          'day': '2026-12-20',
          'nextOn': '2026-12-19',
        }),
        throwsFormatException,
      );
      for (final field in [
        'id',
        'day',
        'doctor',
        'clinic',
        'reason',
        'outcome',
      ]) {
        final wrongType = Map<String, dynamic>.from(good)..[field] = 7;
        expect(
          () => VisitRecord.fromJson(wrongType),
          throwsFormatException,
          reason: field,
        );
      }
      expect(() => VisitRecord.fromJson({}), throwsFormatException);
      final noNext = VisitRecord.fromJson({...good, 'nextOn': null});
      expect(noNext.nextOn, isNull);
      final emptyNext = VisitRecord.fromJson({...good, 'nextOn': ''});
      expect(emptyNext.nextOn, isNull);
    });
  });

  group('VisitLogData', () {
    test('adds, updates, removes and restores records', () {
      final data = VisitLogData();
      expect(data.add(visit(id: 'v1')), isTrue);
      expect(data.add(visit(id: 'v1', doctor: 'Other')), isFalse);
      expect(data.byId('v1')!.doctor, 'Gynecologist');
      expect(data.byId('missing'), isNull);

      expect(data.update(visit(id: 'v1', doctor: 'Updated')), isTrue);
      expect(data.byId('v1')!.doctor, 'Updated');
      expect(data.update(visit(id: 'missing')), isFalse);

      for (var i = 0; i < maxVisits - 1; i++) {
        expect(data.add(visit(id: 'x$i')), isTrue);
      }
      expect(data.records.length, maxVisits);
      expect(data.add(visit(id: 'overflow')), isFalse);
      expect(data.restoreRecord(visit(id: 'overflow')), isFalse);

      final removed = data.remove('v1');
      expect(removed, isNotNull);
      expect(removed!.record.id, 'v1');
      expect(removed.index, 0);
      expect(data.byId('v1'), isNull);
      expect(data.remove('v1'), isNull);
      expect(data.records.length, maxVisits - 1);

      expect(
        data.restoreRecord(visit(id: 'v1', doctor: 'Restored'), index: 0),
        isTrue,
      );
      expect(data.records.first.id, 'v1');
      expect(data.records.first.doctor, 'Restored');
      expect(data.records.length, maxVisits);
      expect(data.remove('v1')!.index, 0);
      expect(data.restoreRecord(visit(id: 'rest2'), index: -5), isTrue);
      expect(data.records.first.id, 'rest2');
      expect(data.remove('rest2')!.index, 0);
      expect(data.restoreRecord(visit(id: 'rest3'), index: 999), isTrue);
      expect(data.records.last.id, 'rest3');
      expect(data.records.length, maxVisits);
      expect(data.add(visit(id: 'overflow')), isFalse);

      data.clear();
      expect(data.records, isEmpty);
      expect(data.add(visit(id: 'fresh')), isTrue);
    });

    test('restores without an index and requires the exact container', () {
      final data = VisitLogData();
      expect(data.restoreRecord(visit(id: 'a', doctor: 'Alpha')), isTrue);
      expect(data.restoreRecord(visit(id: 'b', doctor: 'Beta')), isTrue);
      expect(
        data.restoreRecord(visit(id: 'c', doctor: 'Gamma'), index: 2),
        isTrue,
      );
      expect(data.records.map((r) => r.id), ['a', 'b', 'c']);
      expect(data.restoreRecord(visit(id: 'a')), isFalse);
      expect(
        data.restoreRecord(visit(id: 'd', doctor: 'Delta'), index: 3),
        isTrue,
      );
      expect(data.records.map((r) => r.id), ['a', 'b', 'c', 'd']);

      expect(data.update(visit(id: 'b', doctor: 'Updated')), isTrue);
      expect(data.records.map((r) => r.id), ['a', 'b', 'c', 'd']);
      expect(data.records[1].doctor, 'Updated');

      final full = VisitLogData();
      full.restore({
        'visits': [
          for (var i = 0; i < maxVisits; i++)
            visit(id: 'm$i', day: '2026-12-01', doctor: 'Doctor $i').toJson(),
        ],
      });
      expect(full.records.length, maxVisits);

      final good = [visit(id: 'x').toJson()];
      for (final payload in <Object?>[
        {'visits': good, 'extra': 1},
        {'items': good},
        {'visits': 'broken'},
        {'visits': null},
        [good],
      ]) {
        expect(
          () => data.restore(payload),
          throwsFormatException,
          reason: '$payload',
        );
        expect(data.records.map((r) => r.id), ['a', 'b', 'c', 'd']);
      }
    });

    test('orders newest first by day, doctor and id', () {
      final data = VisitLogData()
        ..add(visit(id: 'b', day: '2026-12-20', doctor: 'Therapist'))
        ..add(visit(id: 'a', day: '2026-12-20', doctor: 'therapist'))
        ..add(visit(id: 'c', day: '2026-12-20', doctor: 'Gynecologist'))
        ..add(visit(id: 'd', day: '2026-12-21', doctor: 'Gynecologist'))
        ..add(visit(id: 'e', day: '2026-11-01', doctor: 'Gynecologist'));
      expect(data.ordered().map((r) => r.id), ['d', 'c', 'a', 'b', 'e']);
      expect(data.records.map((r) => r.id), ['b', 'a', 'c', 'd', 'e']);
    });

    test('finds the nearest upcoming visit on or after today', () {
      final data = VisitLogData();
      expect(data.nextVisitOn(today), isNull);

      data
        ..add(visit(id: 'past', day: '2026-12-01', nextOn: '2026-12-27'))
        ..add(visit(id: 'none', day: '2026-12-20'))
        ..add(
          visit(
            id: 'late',
            day: '2026-12-20',
            doctor: 'Therapist',
            nextOn: '2027-02-01',
          ),
        );
      expect(data.nextVisitOn(today)!.id, 'late');

      data
        ..add(
          visit(
            id: 'today',
            day: '2026-12-20',
            doctor: 'Gynecologist',
            nextOn: '2026-12-28',
          ),
        )
        ..add(
          visit(
            id: 'early',
            day: '2026-12-20',
            doctor: 'Therapist',
            nextOn: '2027-01-10',
          ),
        )
        ..add(
          visit(
            id: 'tie',
            day: '2026-12-20',
            doctor: 'Gynecologist',
            nextOn: '2027-01-10',
          ),
        );
      expect(data.nextVisitOn(today)!.id, 'today');
      expect(data.nextVisitOn(DateTime.utc(2026, 12, 29))!.id, 'tie');
      expect(data.nextVisitOn(DateTime.utc(2027, 1, 11))!.id, 'late');
      expect(data.nextVisitOn(DateTime.utc(2027, 2, 2)), isNull);
    });

    test('breaks next-visit ties by doctor name ignoring case', () {
      final data = VisitLogData()
        ..add(visit(id: 't', doctor: 'therapist', nextOn: '2027-01-10'))
        ..add(visit(id: 'g', doctor: 'Gynecologist', nextOn: '2027-01-10'))
        ..add(visit(id: 'g2', doctor: 'gynecologist', nextOn: '2027-01-10'))
        ..add(visit(id: 'late', doctor: 'Cardiologist', nextOn: '2027-01-11'));
      expect(data.nextVisitOn(today)!.id, 'g');
      expect(data.nextVisitOn(DateTime(2026, 12, 28, 23, 59))!.id, 'g');
      expect(data.nextVisitOn(DateTime.utc(2026, 12, 29))!.id, 'g');
      expect(data.nextVisitOn(DateTime.utc(2027, 1, 11))!.id, 'late');
    });

    test('round-trips JSON and rejects broken data atomically', () {
      final data = VisitLogData()
        ..add(visit(id: 'v1', nextOn: '2027-01-15', outcome: 'Line 1\nLine 2'));
      final encoded = jsonEncode(data.json());
      final restored = VisitLogData()..restore(jsonDecode(encoded));
      expect(restored.records.single.id, 'v1');
      expect(restored.records.single.nextOn, '2027-01-15');
      expect(restored.records.single.outcome, 'Line 1\nLine 2');

      restored.restore(null);
      expect(restored.records.length, 1);

      expect(() => restored.restore({}), throwsFormatException);
      expect(restored.records.length, 1);

      expect(() => restored.restore('broken'), throwsFormatException);
      expect(restored.records.length, 1);

      final good = visit(id: 'ok').toJson();
      final brokenList = [
        for (final id in ['a', 'b']) visit(id: id).toJson(),
        {...good, 'id': 'a'},
      ];
      expect(
        () => restored.restore({'visits': brokenList}),
        throwsFormatException,
      );
      expect(restored.records.single.id, 'v1');

      expect(
        () => restored.restore({
          'visits': [
            for (var i = 0; i < maxVisits + 1; i++) visit(id: 'm$i').toJson(),
          ],
        }),
        throwsFormatException,
      );
      expect(restored.records.single.id, 'v1');

      expect(
        () => restored.restore({
          'visits': [
            good,
            {...good, 'doctor': 'Broken', 'day': '2026-13-01'},
          ],
        }),
        throwsFormatException,
      );
      expect(restored.records.single.id, 'v1');
      expect(restored.byId('a'), isNull);
    });
  });

  group('Journal, backup and data centre', () {
    test('journal round-trips visits and tolerates broken data', () {
      final j = sampleJournal()..entries['2026-12-28'] = {'mood': 4};
      final encoded = jsonEncode(j.json());
      final restored = Journal.read(encoded);
      expect(restored.visits.records.length, 2);
      expect(restored.visits.byId('v1')!.nextOn, '2027-01-15');
      expect(
        restored.visits.byId('v1')!.outcome,
        'Iron 50 mg\nRepeat blood test',
      );
      expect(restored.visits.byId('v2')!.doctor, 'Therapist');
      expect(restored.entries['2026-12-28']?['mood'], 4);

      final raw = jsonDecode(encoded) as Map<String, dynamic>;
      (raw['visits'] as Map<String, dynamic>)['visits'] = [
        {'id': 'v1', 'day': '2026-12-20'},
      ];
      expect(() => Journal.read(jsonEncode(raw)), throwsFormatException);
      (raw['visits'] as Map<String, dynamic>)['visits'] = [
        visit(id: 'v1').toJson(),
        {'id': 'v2', 'day': '2026-12-20'},
      ];
      final partial = Journal.read(jsonEncode(raw), lenient: true);
      expect(partial.visits.records, isEmpty);
      expect(partial.entries['2026-12-28']?['mood'], 4);

      raw['visits'] = 'broken';
      expect(() => Journal.read(jsonEncode(raw)), throwsFormatException);
      final lenient = Journal.read(jsonEncode(raw), lenient: true);
      expect(lenient.visits.records, isEmpty);
      expect(lenient.entries['2026-12-28']?['mood'], 4);

      final old = jsonDecode(encoded) as Map<String, dynamic>..remove('visits');
      expect(Journal.read(jsonEncode(old)).visits.records, isEmpty);
    });

    test('backup carries visits and restores them', () async {
      final j = sampleJournal();
      final code = await backupCode();
      final sealed = await sealJournal(j, code);
      expect(jsonEncode(j.json()), contains('"visits"'));
      final restored = await unsealJournal(sealed, code);
      expect(restored.visits.records.length, 2);
      expect(restored.visits.byId('v1')!.nextOn, '2027-01-15');
      expect(restored.visits.byId('v2')!.day, '2026-11-10');
    });

    test('data centre counts, deletes and undoes visit data', () {
      final j = Journal()
        ..partner = false
        ..visitPrep.setVisitDay('2026-12-15')
        ..visitPrep.addQuestion('Ask about iron?')
        ..visits.add(visit(id: 'dec1', day: '2026-12-05'))
        ..visits.add(visit(id: 'dec2', day: '2026-12-20'))
        ..visits.add(visit(id: 'nov', day: '2026-11-10'));
      final december = DataPeriod(
        from: DateTime.utc(2026, 12, 1),
        to: DateTime.utc(2026, 12, 31),
      );
      expect(dataKindLabels[DataKind.visit], 'Визит к врачу');
      expect(
        dataKindHints[DataKind.visit],
        'Дата визита, вопросы и история приёмов',
      );
      // prep: day + one question = 2; three saved visits.
      expect(dataKindCount(j, DataKind.visit, const DataPeriod()), 5);
      expect(dataKindCount(j, DataKind.visit, december), 4);
      expect(previewData(j, {DataKind.visit}, december).total, 4);

      final undo = DataUndo.capture(j, {DataKind.visit});
      final removed = deleteData(j, {DataKind.visit}, december);
      expect(removed, 4);
      expect(j.visitPrep.visitDay, isNull);
      expect(j.visitPrep.questions, isEmpty);
      expect(j.visits.records.map((r) => r.id), ['nov']);

      undo.restore(j);
      expect(j.visitPrep.visitDay, '2026-12-15');
      expect(j.visitPrep.questions.map((q) => q.text), ['Ask about iron?']);
      expect(j.visits.records.map((r) => r.id), ['dec1', 'dec2', 'nov']);

      final allCount = dataKindCount(j, DataKind.visit, const DataPeriod());
      expect(allCount, 5);
      expect(deleteData(j, {DataKind.visit}, const DataPeriod()), allCount);
      expect(j.visits.records, isEmpty);
      expect(j.visitPrep.visitDay, isNull);
    });

    test('data centre keeps prep and visits outside the period', () {
      final j = Journal()
        ..partner = false
        ..visitPrep.setVisitDay('2026-11-15')
        ..visits.add(visit(id: 'dec', day: '2026-12-05'))
        ..visits.add(visit(id: 'nov', day: '2026-11-10'));
      final december = DataPeriod(
        from: DateTime.utc(2026, 12, 1),
        to: DateTime.utc(2026, 12, 31),
      );
      expect(dataKindCount(j, DataKind.visit, december), 1);
      expect(deleteData(j, {DataKind.visit}, december), 1);
      expect(j.visitPrep.visitDay, '2026-11-15');
      expect(j.visits.records.map((r) => r.id), ['nov']);
    });

    test(
      'data centre keeps undated preparation questions outside a period',
      () {
        final j = Journal()
          ..partner = false
          ..visitPrep.addQuestion('Ask about iron?')
          ..visits.add(visit(id: 'dec', day: '2026-12-05'))
          ..visits.add(visit(id: 'nov', day: '2026-11-10'));
        final december = DataPeriod(
          from: DateTime.utc(2026, 12, 1),
          to: DateTime.utc(2026, 12, 31),
        );
        expect(dataKindCount(j, DataKind.visit, const DataPeriod()), 3);
        expect(dataKindCount(j, DataKind.visit, december), 1);
        expect(previewData(j, {DataKind.visit}, december).total, 1);

        final undo = DataUndo.capture(j, {DataKind.visit});
        expect(deleteData(j, {DataKind.visit}, december), 1);
        expect(j.visitPrep.questions.map((q) => q.text), ['Ask about iron?']);
        expect(j.visits.records.map((r) => r.id), ['nov']);

        undo.restore(j);
        expect(j.visitPrep.questions.map((q) => q.text), ['Ask about iron?']);
        expect(j.visits.records.map((r) => r.id), ['dec', 'nov']);
      },
    );
  });

  group('Visits screen', () {
    testWidgets('empty state opens form and validates input', (t) async {
      final j = Journal()..partner = false;
      await pumpVisits(t, j);
      expect(find.text('История визитов'), findsOneWidget);
      expect(find.text('Пока нет записанных визитов'), findsOneWidget);
      expect(
        t.getSize(find.byKey(const ValueKey('visits-add'))).height,
        greaterThanOrEqualTo(48),
      );

      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      expect(find.text('Новый визит'), findsOneWidget);
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('visits-day')))
            .controller!
            .text,
        '2026-12-28',
      );

      await t.enterText(find.byKey(const ValueKey('visits-day')), '2026-02-30');
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Дата визита в формате ГГГГ-ММ-ДД.'), findsOneWidget);
      expect(j.visits.records, isEmpty);

      await t.enterText(find.byKey(const ValueKey('visits-day')), '2026-12-10');
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Введите врача или специальность.'), findsOneWidget);

      await t.enterText(
        find.byKey(const ValueKey('visits-doctor')),
        'Gynecologist',
      );
      await t.enterText(
        find.byKey(const ValueKey('visits-next')),
        '2027-13-01',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(
        find.text(
          'Дата следующего визита в формате ГГГГ-ММ-ДД или пустое поле.',
        ),
        findsOneWidget,
      );

      await t.enterText(
        find.byKey(const ValueKey('visits-next')),
        '2026-12-09',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(
        find.text('Дата следующего визита не может быть раньше даты визита.'),
        findsOneWidget,
      );
      expect(j.visits.records, isEmpty);

      await t.enterText(find.byKey(const ValueKey('visits-next')), '');
      await tapVisible(t, find.byKey(const ValueKey('visits-day-today')));
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('visits-day')))
            .controller!
            .text,
        '2026-12-28',
      );
      expect(find.byKey(const ValueKey('visits-error')), findsNothing);
      await tapVisible(t, find.byKey(const ValueKey('visits-cancel')));
      expect(find.text('Новый визит'), findsNothing);
      expect(find.text('Пока нет записанных визитов'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('form defaults to the visit preparation date', (t) async {
      final j = Journal()
        ..partner = false
        ..visitPrep.setVisitDay('2027-02-03');
      await pumpVisits(t, j);
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('visits-day')))
            .controller!
            .text,
        '2027-02-03',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-cancel')));
      expect(t.takeException(), isNull);
    });

    testWidgets('adds a visit and shows saved notice', (t) async {
      final j = Journal()..partner = false;
      await pumpVisits(t, j);
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      await t.enterText(find.byKey(const ValueKey('visits-day')), '2026-12-20');
      await t.enterText(
        find.byKey(const ValueKey('visits-doctor')),
        '  Gynecologist ',
      );
      await t.enterText(
        find.byKey(const ValueKey('visits-clinic')),
        'City clinic',
      );
      await t.enterText(
        find.byKey(const ValueKey('visits-reason')),
        'Heavy periods',
      );
      await t.enterText(
        find.byKey(const ValueKey('visits-outcome')),
        'Iron 50 mg\nRepeat blood test',
      );
      await t.enterText(
        find.byKey(const ValueKey('visits-next')),
        '2027-01-15',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));

      expect(find.text('Новый визит'), findsNothing);
      expect(j.visits.records.length, 1);
      final v = j.visits.records.single;
      expect(v.doctor, 'Gynecologist');
      expect(v.day, '2026-12-20');
      expect(v.clinic, 'City clinic');
      expect(v.reason, 'Heavy periods');
      expect(v.outcome, 'Iron 50 mg\nRepeat blood test');
      expect(v.nextOn, '2027-01-15');
      expect(find.text('Визит добавлен'), findsOneWidget);
      expect(find.byKey(const ValueKey('visits-notice')), findsOneWidget);
      expect(
        t
            .widgetList<Semantics>(
              find.ancestor(
                of: find.byKey(const ValueKey('visits-notice')),
                matching: find.byType(Semantics),
              ),
            )
            .any((s) => s.properties.liveRegion == true),
        isTrue,
      );
      expect(
        t.widget<Text>(find.byKey(const ValueKey('visits-next-day'))).data,
        displayDay('2027-01-15'),
      );

      final card = find.byKey(ValueKey('visit-card-${v.id}'));
      await reveal(t, card);
      expect(find.text('Gynecologist'), findsWidgets);
      expect(find.textContaining('City clinic'), findsOneWidget);
      await t.tap(card);
      await t.pumpAndSettle();
      expect(find.text('Повод'), findsOneWidget);
      expect(find.text('Итоги и назначения'), findsOneWidget);
      expect(find.text('Heavy periods'), findsOneWidget);
      expect(find.text('Iron 50 mg\nRepeat blood test'), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(ValueKey('visit-next-${v.id}'))).data,
        'Следующий визит: ${displayDay('2027-01-15')}',
      );

      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      expect(find.text('Новый визит'), findsOneWidget);
      await tapVisible(t, find.byKey(const ValueKey('visits-cancel')));
      expect(find.byKey(const ValueKey('visits-notice')), findsNothing);
      expect(find.text('Визит добавлен'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('form rejects control characters and clears error on edit', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await pumpVisits(t, j);
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      await t.enterText(
        find.byKey(const ValueKey('visits-doctor')),
        'Doctor\x7f',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Проверьте поля визита.'), findsOneWidget);
      expect(find.text('Новый визит'), findsOneWidget);
      expect(j.visits.records, isEmpty);
      await t.enterText(find.byKey(const ValueKey('visits-doctor')), 'Doctor');
      await t.pump();
      expect(find.text('Проверьте поля визита.'), findsNothing);
      await t.enterText(
        find.byKey(const ValueKey('visits-outcome')),
        'Line\x7fBreak',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Проверьте поля визита.'), findsOneWidget);
      expect(j.visits.records, isEmpty);
      await t.enterText(
        find.byKey(const ValueKey('visits-outcome')),
        'Line one\nLine two',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(j.visits.records.length, 1);
      expect(j.visits.records.single.outcome, 'Line one\nLine two');
      expect(t.takeException(), isNull);
    });

    testWidgets('form reports length limits and accepts boundary lengths', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await pumpVisits(t, j, key: const ValueKey('lengths'));
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));

      void setText(String key, String value) {
        t.widget<TextField>(find.byKey(ValueKey(key))).controller!.text = value;
      }

      Future<void> save() async {
        await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      }

      setText('visits-doctor', 'Doctor');
      setText('visits-next', '2027-01-15');
      setText('visits-clinic', 'c' * (maxVisitClinicLength + 1));
      await save();
      expect(find.text('Клиника или место — до 80 символов.'), findsOneWidget);
      expect(j.visits.records, isEmpty);

      setText('visits-clinic', 'c' * maxVisitClinicLength);
      setText('visits-reason', 'r' * (maxVisitReasonLength + 1));
      await save();
      expect(find.text('Повод — до 160 символов.'), findsOneWidget);

      setText('visits-reason', 'r' * maxVisitReasonLength);
      setText('visits-outcome', 'o' * (maxVisitOutcomeLength + 1));
      await save();
      expect(
        find.text('Итоги и назначения — до 600 символов.'),
        findsOneWidget,
      );

      setText('visits-outcome', 'o' * maxVisitOutcomeLength);
      setText('visits-doctor', 'd' * (maxVisitDoctorLength + 1));
      await save();
      expect(
        find.text('Врач или специальность — до 80 символов.'),
        findsOneWidget,
      );
      expect(j.visits.records, isEmpty);

      setText('visits-doctor', 'd' * maxVisitDoctorLength);
      await save();
      expect(find.text('Новый визит'), findsNothing);
      final v = j.visits.records.single;
      expect(v.doctor.length, maxVisitDoctorLength);
      expect(v.clinic.length, maxVisitClinicLength);
      expect(v.reason.length, maxVisitReasonLength);
      expect(v.outcome.length, maxVisitOutcomeLength);
      expect(v.nextOn, '2027-01-15');
      expect(t.takeException(), isNull);
    });

    testWidgets('shows details, next visit panel and ordering', (t) async {
      t.view.physicalSize = const Size(800, 2200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final j = sampleJournal()
        ..visits.add(
          visit(
            id: 'v3',
            day: '2026-12-20',
            doctor: 'Endocrinologist',
            nextOn: '2027-01-05',
          ),
        );
      await pumpVisits(t, j);
      expect(
        t
            .widgetList<ExpansionTile>(find.byType(ExpansionTile))
            .map((w) => w.key)
            .toList(),
        const [
          ValueKey('visit-card-v3'),
          ValueKey('visit-card-v1'),
          ValueKey('visit-card-v2'),
        ],
      );
      expect(
        t.widget<Text>(find.byKey(const ValueKey('visits-next-day'))).data,
        displayDay('2027-01-05'),
      );
      expect(
        t.widget<Plain>(find.byKey(const ValueKey('visits-next-doctor'))).data,
        'Endocrinologist',
      );

      await expandVisit(t, 'v1');
      expect(find.text('Повод'), findsOneWidget);
      expect(find.text('Итоги и назначения'), findsOneWidget);
      expect(find.text('Heavy periods'), findsOneWidget);
      expect(find.text('Iron 50 mg\nRepeat blood test'), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const ValueKey('visit-next-v1'))).data,
        'Следующий визит: ${displayDay('2027-01-15')}',
      );
      await expandVisit(t, 'v2');
      expect(find.text('Подробности не записаны.'), findsOneWidget);
      expect(find.byKey(const ValueKey('visit-next-v2')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('details show only the sections that are filled', (t) async {
      t.view.physicalSize = const Size(800, 2200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final j = Journal()
        ..partner = false
        ..visits.add(
          visit(id: 'reason-only', day: '2026-12-21', reason: 'Heavy periods'),
        )
        ..visits.add(
          visit(id: 'outcome-only', day: '2026-12-20', outcome: 'Iron 50 mg'),
        );
      await pumpVisits(t, j, key: const ValueKey('single-sections'));
      await expandVisit(t, 'reason-only');
      expect(find.text('Повод'), findsOneWidget);
      expect(find.text('Итоги и назначения'), findsNothing);
      expect(find.text('Подробности не записаны.'), findsNothing);
      expect(find.text('Heavy periods'), findsOneWidget);

      await expandVisit(t, 'outcome-only');
      expect(find.text('Повод'), findsOneWidget);
      expect(find.text('Итоги и назначения'), findsOneWidget);
      expect(find.text('Iron 50 mg'), findsOneWidget);
      expect(find.text('Подробности не записаны.'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('next visit panel falls back to visit preparation', (t) async {
      final j = sampleJournal()..visitPrep.setVisitDay('2027-01-10');
      await pumpVisits(t, j, key: const ValueKey('prep-future'));
      expect(
        t.widget<Text>(find.byKey(const ValueKey('visits-next-day'))).data,
        displayDay('2027-01-10'),
      );
      expect(find.text('Из подготовки к визиту'), findsOneWidget);

      j.visitPrep.setVisitDay('2026-12-01');
      await pumpVisits(t, j, key: const ValueKey('prep-past'));
      expect(
        t.widget<Text>(find.byKey(const ValueKey('visits-next-day'))).data,
        displayDay('2027-01-15'),
      );
      expect(
        t.widget<Plain>(find.byKey(const ValueKey('visits-next-doctor'))).data,
        'Gynecologist',
      );

      j.visits.remove('v1');
      await pumpVisits(t, j, key: const ValueKey('no-next'));
      expect(find.byKey(const ValueKey('visits-next-day')), findsNothing);
      expect(
        find.text(
          'Дата следующего визита не указана. Её можно добавить в записи о приёме или в подготовке к визиту.',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'История визитов хранится только на этом устройстве. Записи не заменяют медицинские документы и выписки.',
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'next visit panel prefers the earlier date and skips invalid preparation dates',
      (t) async {
        final j = Journal()
          ..partner = false
          ..visits.add(visit(id: 'v1', nextOn: '2027-01-15'))
          ..visitPrep.setVisitDay('2027-02-01');
        await pumpVisits(t, j, key: const ValueKey('record-first'));
        expect(
          t.widget<Text>(find.byKey(const ValueKey('visits-next-day'))).data,
          displayDay('2027-01-15'),
        );
        expect(find.text('Из подготовки к визиту'), findsNothing);
        expect(
          t
              .widget<Plain>(find.byKey(const ValueKey('visits-next-doctor')))
              .data,
          'Gynecologist',
        );

        j.visitPrep.setVisitDay('2027-01-15');
        await pumpVisits(t, j, key: const ValueKey('same-day'));
        expect(find.text('Из подготовки к визиту'), findsNothing);
        expect(
          t
              .widget<Plain>(find.byKey(const ValueKey('visits-next-doctor')))
              .data,
          'Gynecologist',
        );

        j.visitPrep.visitDay = '2027-02-30';
        await pumpVisits(t, j, key: const ValueKey('bad-prep'));
        expect(
          t.widget<Text>(find.byKey(const ValueKey('visits-next-day'))).data,
          displayDay('2027-01-15'),
        );

        j.visits
          ..remove('v1')
          ..add(visit(id: 'v2', day: '2026-11-10', doctor: 'Therapist'));
        await pumpVisits(t, j, key: const ValueKey('bad-prep-only'));
        expect(find.byKey(const ValueKey('visits-next-day')), findsNothing);
        expect(
          find.text(
            'Дата следующего визита не указана. Её можно добавить в записи о приёме или в подготовке к визиту.',
          ),
          findsOneWidget,
        );

        await tapVisible(t, find.byKey(const ValueKey('visits-add')));
        expect(
          t
              .widget<TextField>(find.byKey(const ValueKey('visits-day')))
              .controller!
              .text,
          '2026-12-28',
        );
        await tapVisible(t, find.byKey(const ValueKey('visits-cancel')));
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('edits, deletes and restores a visit', (t) async {
      final j = sampleJournal();
      await pumpVisits(t, j);
      await expandVisit(t, 'v1');
      final edit = find.byKey(const ValueKey('visit-edit-v1'));
      final delete = find.byKey(const ValueKey('visit-delete-v1'));
      expect(t.getSize(edit).height, greaterThanOrEqualTo(48));
      expect(t.getSize(delete).height, greaterThanOrEqualTo(48));
      expect(t.getSize(delete).width, greaterThanOrEqualTo(48));
      expect(find.byTooltip('Удалить визит'), findsOneWidget);

      await tapVisible(t, edit);
      expect(find.text('Изменить визит'), findsOneWidget);
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('visits-doctor')))
            .controller!
            .text,
        'Gynecologist',
      );
      await t.enterText(
        find.byKey(const ValueKey('visits-doctor')),
        'Updated doctor',
      );
      await t.enterText(
        find.byKey(const ValueKey('visits-outcome')),
        'Continue iron',
      );
      await t.enterText(
        find.byKey(const ValueKey('visits-next')),
        '2027-02-01',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Изменить визит'), findsNothing);
      expect(j.visits.byId('v1')!.doctor, 'Updated doctor');
      expect(j.visits.byId('v1')!.outcome, 'Continue iron');
      expect(j.visits.byId('v1')!.nextOn, '2027-02-01');
      expect(j.visits.records.length, 2);
      expect(find.text('Визит сохранён'), findsOneWidget);
      expect(find.text('Визит добавлен'), findsNothing);

      await expandVisit(t, 'v1');
      expect(find.text('Updated doctor'), findsWidgets);
      expect(find.text('Continue iron'), findsOneWidget);
      await tapVisible(t, find.byKey(const ValueKey('visit-delete-v1')));
      expect(j.visits.byId('v1'), isNull);
      expect(j.visits.records.map((r) => r.id), ['v2']);
      expect(find.text('Визит удалён'), findsOneWidget);
      await tapVisible(t, find.text('Вернуть'));
      expect(j.visits.records.map((r) => r.id), ['v1', 'v2']);
      expect(j.visits.byId('v1')!.doctor, 'Updated doctor');
      expect(find.text('Визит восстановлен'), findsOneWidget);
      expect(find.byKey(const ValueKey('visits-notice')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('editing can clear the next visit date', (t) async {
      final j = Journal()
        ..partner = false
        ..visits.add(visit(id: 'v1', nextOn: '2027-01-15'));
      await pumpVisits(t, j, key: const ValueKey('clear-next'));
      await expandVisit(t, 'v1');
      await tapVisible(t, find.byKey(const ValueKey('visit-edit-v1')));
      await t.enterText(find.byKey(const ValueKey('visits-next')), '');
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(j.visits.byId('v1')!.nextOn, isNull);
      expect(find.text('Визит сохранён'), findsOneWidget);
      expect(find.byKey(const ValueKey('visit-next-v1')), findsNothing);
      expect(find.byKey(const ValueKey('visits-next-day')), findsNothing);
      expect(find.text('Из подготовки к визиту'), findsNothing);
      expect(
        find.text(
          'Дата следующего визита не указана. Её можно добавить в записи о приёме или в подготовке к визиту.',
        ),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'deleting the only visit shows the empty state and undo restores it',
      (t) async {
        final j = Journal()
          ..partner = false
          ..visits.add(visit(id: 'v1', nextOn: '2027-01-15'));
        await pumpVisits(t, j, key: const ValueKey('single'));
        await expandVisit(t, 'v1');
        await tapVisible(t, find.byKey(const ValueKey('visit-delete-v1')));
        expect(j.visits.records, isEmpty);
        expect(find.text('Пока нет записанных визитов'), findsOneWidget);
        expect(find.byKey(const ValueKey('visit-card-v1')), findsNothing);
        expect(find.text('Визит удалён'), findsOneWidget);

        await tapVisible(t, find.text('Вернуть'));
        expect(j.visits.records.single.id, 'v1');
        expect(j.visits.records.single.nextOn, '2027-01-15');
        expect(find.text('Пока нет записанных визитов'), findsNothing);
        expect(find.text('Визит восстановлен'), findsOneWidget);
        expect(
          t.widget<Text>(find.byKey(const ValueKey('visits-next-day'))).data,
          displayDay('2027-01-15'),
        );
        final card = find.byKey(const ValueKey('visit-card-v1'));
        await reveal(t, card);
        expect(card, findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('pending undo survives adding another visit', (t) async {
      final j = Journal()
        ..partner = false
        ..visits.add(visit(id: 'v1', doctor: 'Old'));
      await pumpVisits(t, j, key: const ValueKey('pending'));
      await expandVisit(t, 'v1');
      await tapVisible(t, find.byKey(const ValueKey('visit-delete-v1')));
      expect(find.text('Пока нет записанных визитов'), findsOneWidget);

      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      await t.enterText(find.byKey(const ValueKey('visits-doctor')), 'New');
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(j.visits.records.single.doctor, 'New');
      expect(find.text('Визит добавлен'), findsOneWidget);
      expect(find.text('Вернуть'), findsOneWidget);

      await tapVisible(t, find.text('Вернуть'));
      expect(j.visits.records.length, 2);
      expect(j.visits.records.map((r) => r.doctor).toSet(), {'Old', 'New'});
      expect(find.text('Визит восстановлен'), findsOneWidget);
      expect(find.text('Визит добавлен'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('blocks adding at the limit and reports save failures', (
      t,
    ) async {
      t.view.physicalSize = const Size(800, 2400);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);

      final full = Journal()..partner = false;
      for (var i = 0; i < maxVisits; i++) {
        full.visits.add(
          visit(id: 'v$i', day: '2026-12-01', doctor: 'Doctor $i'),
        );
      }
      await pumpVisits(t, full, key: const ValueKey('full'));
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      expect(find.text('Новый визит'), findsNothing);
      expect(
        find.text(
          'В истории уже 100 визитов. Удалите ненужную запись, чтобы добавить новый.',
        ),
        findsOneWidget,
      );

      final j = Journal()..partner = false;
      for (var i = 0; i < maxVisits - 1; i++) {
        j.visits.add(visit(id: 'v$i', day: '2026-12-01', doctor: 'Doctor $i'));
      }
      await pumpVisits(t, j, key: const ValueKey('limit-add'));
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      j.visits.add(visit(id: 'ext', day: '2026-12-27', doctor: 'External'));
      expect(j.visits.records.length, maxVisits);
      await t.enterText(find.byKey(const ValueKey('visits-doctor')), 'New');
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Не удалось сохранить визит.'), findsOneWidget);
      expect(j.visits.records.length, maxVisits);
      expect(j.visits.byId('ext'), isNotNull);
      expect(find.text('Визит добавлен'), findsNothing);

      await expandVisit(t, 'ext');
      await tapVisible(t, find.byKey(const ValueKey('visit-edit-ext')));
      expect(find.text('Изменить визит'), findsOneWidget);
      await t.enterText(
        find.byKey(const ValueKey('visits-clinic')),
        'New clinic',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Визит сохранён'), findsOneWidget);
      expect(j.visits.records.length, maxVisits);
      expect(j.visits.byId('ext')!.clinic, 'New clinic');
      expect(t.takeException(), isNull);
    });

    testWidgets('reports save failure when the edited visit disappeared', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..visits.add(visit(id: 'v1'));
      await pumpVisits(t, j, key: const ValueKey('edit-gone'));
      await expandVisit(t, 'v1');
      await tapVisible(t, find.byKey(const ValueKey('visit-edit-v1')));
      await t.enterText(find.byKey(const ValueKey('visits-doctor')), 'Updated');
      j.visits.remove('v1');
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Не удалось сохранить визит.'), findsOneWidget);
      expect(j.visits.byId('v1'), isNull);
      expect(j.visits.records, isEmpty);
      expect(find.text('Пока нет записанных визитов'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('failed undo reports an error instead of a restored notice', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..visits.add(visit(id: 'v1'));
      await pumpVisits(t, j, key: const ValueKey('undo-fail'));
      await expandVisit(t, 'v1');
      await tapVisible(t, find.byKey(const ValueKey('visit-delete-v1')));
      expect(j.visits.byId('v1'), isNull);
      expect(find.text('Визит удалён'), findsOneWidget);
      j.visits.add(visit(id: 'v1', doctor: 'Other'));
      await t.pump();
      await tapVisible(t, find.text('Вернуть'));
      expect(j.visits.records.single.doctor, 'Other');
      expect(find.text('Визит восстановлен'), findsNothing);
      expect(find.text('Не удалось вернуть визит.'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('English mode translates screen, form and errors', (t) async {
      english = true;
      final empty = Journal()..partner = false;
      await pumpVisits(t, empty, key: const ValueKey('en-empty'));
      expect(find.text('Visit history'), findsOneWidget);
      expect(find.text('No visits recorded yet'), findsOneWidget);
      expectNoCyrillic(t);

      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      expect(find.text('New visit'), findsOneWidget);
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Enter the doctor or specialty.'), findsOneWidget);
      expectNoCyrillic(t);
      await t.enterText(find.byKey(const ValueKey('visits-doctor')), 'Bad\x7f');
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('Check the visit fields.'), findsOneWidget);
      expectNoCyrillic(t);
      await tapVisible(t, find.byKey(const ValueKey('visits-cancel')));

      final enJournal = sampleJournal()..visitPrep.setVisitDay('2027-01-10');
      await pumpVisits(t, enJournal, key: const ValueKey('en-filled'));
      expect(find.text('Next visit'), findsOneWidget);
      expect(find.text('From visit preparation'), findsOneWidget);
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      expectNoCyrillic(t);
      await tapVisible(t, find.byKey(const ValueKey('visits-cancel')));

      await expandVisit(t, 'v1');
      expect(find.text('Outcomes and prescriptions'), findsOneWidget);
      expect(find.text('Next visit: 15 Jan 2027'), findsOneWidget);
      expect(find.byTooltip('Delete visit'), findsOneWidget);
      expectNoCyrillic(t);
      await tapVisible(t, find.byKey(const ValueKey('visit-delete-v1')));
      expect(find.text('Visit deleted'), findsOneWidget);
      await tapVisible(t, find.text('Restore'));
      expect(enJournal.visits.byId('v1'), isNotNull);
      expect(find.text('Visit restored'), findsOneWidget);
      expectNoCyrillic(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('English mode covers date errors, limits and notices', (
      t,
    ) async {
      english = true;
      final empty = Journal()..partner = false;
      await pumpVisits(t, empty, key: const ValueKey('en-extra-empty'));
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      await t.enterText(find.byKey(const ValueKey('visits-day')), '2026-02-30');
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(
        find.text('Visit date must be in YYYY-MM-DD format.'),
        findsOneWidget,
      );
      expectNoCyrillic(t);

      await t.enterText(find.byKey(const ValueKey('visits-day')), '2026-12-10');
      await t.enterText(find.byKey(const ValueKey('visits-doctor')), 'Doctor');
      await t.enterText(
        find.byKey(const ValueKey('visits-next')),
        '2026-12-09',
      );
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(
        find.text('The next visit date cannot be earlier than the visit date.'),
        findsOneWidget,
      );
      expectNoCyrillic(t);

      await t.enterText(
        find.byKey(const ValueKey('visits-next')),
        '2027-01-15',
      );
      t
              .widget<TextField>(find.byKey(const ValueKey('visits-clinic')))
              .controller!
              .text =
          'c' * (maxVisitClinicLength + 1);
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(
        find.text('Clinic or place — up to 80 characters.'),
        findsOneWidget,
      );
      expectNoCyrillic(t);

      t
              .widget<TextField>(find.byKey(const ValueKey('visits-clinic')))
              .controller!
              .text =
          '';
      await tapVisible(t, find.byKey(const ValueKey('visits-save')));
      expect(find.text('New visit'), findsNothing);
      expect(empty.visits.records.length, 1);
      expect(find.text('Visit added'), findsOneWidget);
      expectNoCyrillic(t);

      final addedId = empty.visits.records.single.id;
      await expandVisit(t, addedId);
      await tapVisible(t, find.byKey(ValueKey('visit-delete-$addedId')));
      expect(find.text('Visit deleted'), findsOneWidget);
      expectNoCyrillic(t);
      await tapVisible(t, find.text('Restore'));
      expect(empty.visits.byId(addedId), isNotNull);
      expect(find.text('Visit restored'), findsOneWidget);
      expectNoCyrillic(t);

      final noNext = Journal()
        ..partner = false
        ..visits.add(visit(id: 'v1'));
      await pumpVisits(t, noNext, key: const ValueKey('en-no-next'));
      expect(
        find.text(
          'No next visit date is set. You can add it to a visit entry or in visit preparation.',
        ),
        findsOneWidget,
      );
      expectNoCyrillic(t);

      final full = Journal()..partner = false;
      for (var i = 0; i < maxVisits; i++) {
        full.visits.add(
          visit(id: 'v$i', day: '2026-12-01', doctor: 'Doctor $i'),
        );
      }
      await pumpVisits(t, full, key: const ValueKey('en-full'));
      await tapVisible(t, find.byKey(const ValueKey('visits-add')));
      expect(
        find.text(
          'The history already has 100 visits. Delete an unneeded entry to add a new one.',
        ),
        findsOneWidget,
      );
      expectNoCyrillic(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('compact screen with 200% text has no layout exceptions', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

      final empty = Journal()..partner = false;
      await pumpVisits(t, empty, key: const ValueKey('compact-empty'));
      expect(t.takeException(), isNull);
      final add = find.byKey(const ValueKey('visits-add'));
      await reveal(t, add);
      expect(t.getSize(add).height, greaterThanOrEqualTo(48));
      expect(t.takeException(), isNull);

      final j = sampleJournal();
      await pumpVisits(t, j, key: const ValueKey('compact-filled'));
      expect(t.takeException(), isNull);
      final scroll = find.byKey(const ValueKey('visits-scroll'));
      for (var i = 0; i < 6; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'drag $i');
      }

      await pumpVisits(t, j, key: const ValueKey('compact-two'));
      await expandVisit(t, 'v1');
      expect(t.takeException(), isNull);
      final edit = find.byKey(const ValueKey('visit-edit-v1'));
      final delete = find.byKey(const ValueKey('visit-delete-v1'));
      await reveal(t, edit);
      expect(t.getSize(edit).height, greaterThanOrEqualTo(48));
      expect(t.getSize(edit).width, greaterThanOrEqualTo(48));
      expect(t.getSize(delete).height, greaterThanOrEqualTo(48));
      expect(t.getSize(delete).width, greaterThanOrEqualTo(48));
      await t.tap(edit);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final save = find.byKey(const ValueKey('visits-save'));
      await t.ensureVisible(save);
      await t.pumpAndSettle();
      expect(t.getSize(save).height, greaterThanOrEqualTo(48));
      final cancel = find.byKey(const ValueKey('visits-cancel'));
      await t.ensureVisible(cancel);
      await t.pumpAndSettle();
      expect(t.getSize(cancel).height, greaterThanOrEqualTo(48));
      await t.tap(cancel);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });

    testWidgets('analysis tab opens visit history and prep links to it', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      await t.tap(find.text('Анализ').last);
      await t.pumpAndSettle();
      final list = find.byKey(const ValueKey((false, 2)));
      expect(list, findsOneWidget);
      final tile = find.byKey(const ValueKey('open-visits'));
      await t.dragUntilVisible(tile, list, const Offset(0, -260));
      await t.pumpAndSettle();
      expect(find.text('Итоги приёмов и следующие шаги'), findsOneWidget);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.byType(VisitLogPage), findsOneWidget);
      expect(find.byKey(const ValueKey('visits-scroll')), findsOneWidget);
      expect(find.text('Пока нет записанных визитов'), findsOneWidget);

      final prep = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(prep, today, (a) => a())),
      );
      await t.pumpAndSettle();
      final history = find.byKey(const ValueKey('visit-open-history'));
      await reveal(t, history);
      expect(t.getSize(history).height, greaterThanOrEqualTo(48));
      await t.tap(history);
      await t.pumpAndSettle();
      expect(find.byType(VisitLogPage), findsOneWidget);
      expect(find.text('Пока нет записанных визитов'), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.byType(VisitPrepPage), findsOneWidget);

      english = true;
      await t.pumpWidget(
        MaterialApp(
          key: const ValueKey('en-prep'),
          home: VisitPrepPage(prep, today, (a) => a()),
        ),
      );
      await t.pumpAndSettle();
      await reveal(t, find.byKey(const ValueKey('visit-open-history')));
      expect(find.text('Visit history'), findsOneWidget);
      expectNoCyrillic(t);
      expect(t.takeException(), isNull);
    });
  });
}
