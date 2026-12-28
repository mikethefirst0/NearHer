import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:nearher/backup.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/data_center.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/main.dart';
import 'package:nearher/meds.dart';
import 'package:nearher/meds_ui.dart';
import 'package:nearher/visit_prep.dart';

final today = DateTime.utc(2026, 12, 28);

Med med({
  String id = 'm1',
  String name = 'Iron',
  String dose = '50 mg',
  String time = '09:00',
  bool alternate = false,
  String startOn = '2026-12-01',
  String? endOn,
  String note = '',
  Iterable<String> taken = const [],
}) => Med(
  id: id,
  name: name,
  dose: dose,
  time: time,
  alternate: alternate,
  startOn: startOn,
  endOn: endOn,
  note: note,
  taken: taken,
);

Journal sampleJournal() => Journal()
  ..partner = false
  ..meds.add(med(id: 'm1', name: 'Iron', taken: ['2026-12-27']));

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

Future<void> pumpMeds(WidgetTester t, Journal j, {Key? key}) async {
  await t.pumpWidget(
    MaterialApp(home: MedsPage(j, today, (a) => a(), key: key)),
  );
  await t.pumpAndSettle();
}

void main() {
  tearDown(() => english = false);

  group('Med model', () {
    test('validates fields, dates and times strictly', () {
      expect(() => med(id: ''), throwsFormatException);
      expect(() => med(id: 'bad id'), throwsFormatException);
      expect(() => med(id: 'a' * 33), throwsFormatException);
      expect(() => med(name: '   '), throwsFormatException);
      expect(() => med(name: 'a' * 65), throwsFormatException);
      expect(() => med(name: 'Bad\nname'), throwsFormatException);
      expect(() => med(dose: 'a' * 49), throwsFormatException);
      expect(() => med(dose: '50\tmg'), throwsFormatException);
      expect(() => med(time: '9:00'), throwsFormatException);
      expect(() => med(time: '24:00'), throwsFormatException);
      expect(() => med(time: '09:60'), throwsFormatException);
      expect(() => med(startOn: '2026-02-30'), throwsFormatException);
      expect(() => med(startOn: '28.12.2026'), throwsFormatException);
      expect(
        () => med(startOn: '2026-12-10', endOn: '2026-12-09'),
        throwsFormatException,
      );
      expect(() => med(endOn: '2026-13-01'), throwsFormatException);
      expect(() => med(note: 'a' * 161), throwsFormatException);
      expect(() => med(note: 'a\x7fb'), throwsFormatException);
      expect(() => med(taken: ['2026-02-29']), throwsFormatException);
      expect(() => med(taken: ['28.12.2026']), throwsFormatException);
      expect(
        () => med(
          taken: [
            for (var i = 0; i < 1001; i++)
              iso(DateTime.utc(2020, 1, 1).add(Duration(days: i))),
          ],
        ),
        throwsFormatException,
      );

      final m = med(
        id: 'm_1-a',
        name: '  Iron  ',
        dose: '  50 mg ',
        time: '00:00',
        startOn: '2026-12-10',
        endOn: '  ',
        note: '  Take with food\nEvening  ',
        taken: ['2026-12-12', '2026-12-10', '2026-12-12'],
      );
      expect(m.name, 'Iron');
      expect(m.dose, '50 mg');
      expect(m.endOn, isNull);
      expect(m.note, 'Take with food\nEvening');
      expect(m.taken, ['2026-12-10', '2026-12-12']);

      final oneDay = med(startOn: '2026-12-10', endOn: '2026-12-10');
      expect(oneDay.isActiveOn(DateTime.utc(2026, 12, 10)), isTrue);
      expect(isValidMedTime('23:59'), isTrue);
      expect(isValidMedTime('24:00'), isFalse);
      expect(isValidMedDate('2026-02-28'), isTrue);
      expect(isValidMedDate('2026-02-29'), isFalse);
    });

    test('computes active days, schedule and adherence', () {
      final daily = med(
        startOn: '2026-12-01',
        endOn: '2026-12-10',
        taken: [
          '2026-11-30',
          '2026-12-01',
          '2026-12-05',
          '2026-12-10',
          '2026-12-11',
        ],
      );
      expect(daily.isActiveOn(DateTime.utc(2026, 11, 30)), isFalse);
      expect(daily.isActiveOn(DateTime.utc(2026, 12, 1)), isTrue);
      expect(daily.isActiveOn(DateTime.utc(2026, 12, 10)), isTrue);
      expect(daily.isActiveOn(DateTime.utc(2026, 12, 11)), isFalse);
      expect(daily.isFinishedOn(DateTime.utc(2026, 12, 10)), isFalse);
      expect(daily.isFinishedOn(DateTime.utc(2026, 12, 11)), isTrue);
      expect(daily.scheduledOn(DateTime.utc(2026, 12, 5)), isTrue);
      expect(daily.takenOn(DateTime.utc(2026, 12, 5)), isTrue);
      expect(daily.adherence(today), (scheduled: 10, taken: 3));
      expect(daily.adherence(DateTime.utc(2026, 12, 10), days: 5), (
        scheduled: 5,
        taken: 1,
      ));
      expect(daily.adherence(DateTime.utc(2026, 12, 10), days: 6), (
        scheduled: 6,
        taken: 2,
      ));
      expect(daily.adherence(DateTime.utc(2026, 11, 30)), (
        scheduled: 0,
        taken: 0,
      ));
      expect(() => daily.adherence(today, days: 0), throwsArgumentError);

      final alt = med(
        startOn: '2026-11-30',
        alternate: true,
        taken: ['2026-11-30', '2026-12-02', '2026-12-28'],
      );
      expect(alt.scheduledOn(DateTime.utc(2026, 11, 30)), isTrue);
      expect(alt.scheduledOn(DateTime.utc(2026, 12, 1)), isFalse);
      expect(alt.scheduledOn(DateTime.utc(2026, 12, 2)), isTrue);
      expect(alt.scheduledOn(DateTime.utc(2026, 12, 28)), isTrue);
      expect(alt.adherence(today), (scheduled: 15, taken: 3));

      final future = med(startOn: '2026-12-29');
      expect(future.isActiveOn(today), isFalse);
      expect(future.scheduledOn(today), isFalse);
      expect(future.adherence(today), (scheduled: 0, taken: 0));

      expect(alt.setTaken(DateTime.utc(2026, 12, 30), true), isTrue);
      expect(alt.setTaken(DateTime.utc(2026, 12, 30), true), isFalse);
      expect(alt.takenOn(DateTime.utc(2026, 12, 30)), isTrue);
      expect(alt.setTaken(DateTime.utc(2026, 12, 30), false), isTrue);
      expect(alt.takenOn(DateTime.utc(2026, 12, 30)), isFalse);
    });

    test('accepts boundary lengths and enforces the mark cap', () {
      final taken = [
        for (var i = 0; i < 1000; i++)
          iso(DateTime.utc(2020, 1, 1).add(Duration(days: i))),
      ];
      final m = med(
        name: 'N' * 64,
        dose: 'D' * 48,
        note: 'x' * 160,
        taken: taken,
      );
      expect(m.name.length, 64);
      expect(m.dose.length, 48);
      expect(m.note.length, 160);
      expect(m.taken.length, 1000);
      expect(
        () => m.setTaken(DateTime.utc(2030, 1, 1), true),
        throwsFormatException,
      );
      expect(m.setTaken(DateTime.utc(2020, 1, 1), false), isTrue);
      expect(m.setTaken(DateTime.utc(2030, 1, 1), true), isTrue);
      expect(m.taken.length, 1000);

      final data = MedData()..add(med(taken: taken));
      expect(
        () => data.setTaken('m1', DateTime.utc(2030, 1, 1), true),
        throwsFormatException,
      );
      expect(
        () => data.toggleTaken('m1', DateTime.utc(2030, 1, 1)),
        throwsFormatException,
      );
      expect(data.setTaken('m1', DateTime.utc(2020, 1, 1), false), isTrue);
      expect(data.toggleTaken('m1', DateTime.utc(2030, 1, 1)), isTrue);
      expect(data.byId('m1')!.taken.length, 1000);
    });

    test('treats local date-times as civil days', () {
      final m = med(startOn: '2026-12-28', taken: ['2026-12-28']);
      final lateLocal = DateTime(2026, 12, 28, 23, 30);
      expect(m.isActiveOn(lateLocal), isTrue);
      expect(m.scheduledOn(lateLocal), isTrue);
      expect(m.takenOn(lateLocal), isTrue);
      expect(m.isFinishedOn(lateLocal), isFalse);
      expect(() => m.adherence(today, days: -3), throwsArgumentError);
    });

    test('serializes and parses JSON strictly', () {
      final m = med(
        id: 'm1',
        name: 'Iron',
        dose: '50 mg',
        time: '08:30',
        alternate: true,
        startOn: '2026-12-01',
        endOn: '2027-01-31',
        note: 'Line one\nLine two',
        taken: ['2026-12-03', '2026-12-01'],
      );
      final json = m.toJson();
      expect(json['taken'], ['2026-12-01', '2026-12-03']);
      final restored = Med.fromJson(json);
      expect(restored.toJson(), json);

      Map<String, dynamic> copy() => Map<String, dynamic>.from(json);
      expect(() => Med.fromJson(null), throwsFormatException);
      expect(() => Med.fromJson('x'), throwsFormatException);
      expect(() => Med.fromJson(copy()..remove('name')), throwsFormatException);
      expect(() => Med.fromJson(copy()..['extra'] = 1), throwsFormatException);
      expect(() => Med.fromJson(copy()..['id'] = 1), throwsFormatException);
      expect(
        () => Med.fromJson(copy()..['alternate'] = 'yes'),
        throwsFormatException,
      );
      expect(() => Med.fromJson(copy()..['endOn'] = 5), throwsFormatException);
      expect(
        () => Med.fromJson(copy()..['taken'] = '2026-12-01'),
        throwsFormatException,
      );
      expect(
        () => Med.fromJson(copy()..['taken'] = [1]),
        throwsFormatException,
      );
      expect(
        () => Med.fromJson(copy()..['time'] = '25:00'),
        throwsFormatException,
      );
      expect(
        () => Med.fromJson(copy()..['endOn'] = '2026-11-01'),
        throwsFormatException,
      );
      expect(
        () => Med.fromJson(copy()..['taken'] = ['2026-12-01', '2026-12-01']),
        returnsNormally,
      );
      expect(
        Med.fromJson(copy()..['taken'] = ['2026-12-01', '2026-12-01']).taken,
        ['2026-12-01'],
      );
      for (final key in ['name', 'dose', 'time', 'startOn', 'note']) {
        expect(() => Med.fromJson(copy()..[key] = 1), throwsFormatException);
      }
      final optional = Med.fromJson(
        copy()
          ..['endOn'] = null
          ..['taken'] = [],
      );
      expect(optional.endOn, isNull);
      expect(optional.taken, isEmpty);
    });
  });

  group('MedData', () {
    test('adds, updates, removes and restores courses', () {
      final data = MedData();
      for (var i = 0; i < maxMeds; i++) {
        expect(data.add(med(id: 'm$i', name: 'Med $i', time: '08:00')), isTrue);
      }
      expect(data.add(med(id: 'overflow', name: 'Overflow')), isFalse);
      final limited = MedData()..add(med(id: 'a', name: 'Iron'));
      expect(limited.add(med(id: 'a', name: 'Other')), isFalse);
      expect(limited.add(med(id: 'b', name: ' iron ')), isFalse);
      expect(limited.add(med(id: 'b', name: 'Magnesium')), isTrue);

      expect(limited.update(med(id: 'missing', name: 'X')), isFalse);
      expect(limited.update(med(id: 'b', name: 'IRON')), isFalse);
      expect(
        limited.update(med(id: 'b', name: 'Magnesium', dose: '200 mg')),
        isTrue,
      );
      expect(limited.byId('b')!.dose, '200 mg');

      final removed = limited.remove('a');
      expect(removed, isNotNull);
      expect(removed!.index, 0);
      expect(removed.med.name, 'Iron');
      expect(limited.remove('a'), isNull);
      expect(limited.restoreMed(med(id: 'b', name: 'Other')), isFalse);
      expect(limited.restoreMed(med(id: 'c', name: 'magnesium')), isFalse);
      expect(limited.restoreMed(removed.med, index: 99), isTrue);
      expect(limited.meds.map((m) => m.id), ['b', 'a']);
      expect(limited.restoreMed(removed.med), isFalse);

      final clamp = MedData()..add(med(id: 'b', name: 'B'));
      expect(clamp.restoreMed(med(id: 'a', name: 'A'), index: -3), isTrue);
      expect(clamp.meds.map((m) => m.id), ['a', 'b']);

      expect(data.restoreMed(med(id: 'extra', name: 'Extra')), isFalse);
      limited.clear();
      expect(limited.meds, isEmpty);
      expect(limited.setTaken('a', today, true), isFalse);
      expect(limited.toggleTaken('a', today), isFalse);
    });

    test('tracks marks and sorts scheduled and active courses', () {
      final data = MedData()
        ..add(med(id: 'late', name: 'Zinc', time: '21:00'))
        ..add(med(id: 'early', name: 'Iron', time: '08:00'))
        ..add(
          med(
            id: 'alt',
            name: 'Magnesium',
            time: '09:00',
            alternate: true,
            startOn: '2026-12-27',
          ),
        )
        ..add(
          med(
            id: 'future',
            name: 'Future',
            time: '07:00',
            startOn: '2026-12-29',
          ),
        )
        ..add(
          med(
            id: 'old',
            name: 'Old',
            time: '06:00',
            startOn: '2026-11-01',
            endOn: '2026-11-10',
          ),
        )
        ..add(med(id: 'aspirin', name: 'Aspirin', time: '21:00'));
      expect(data.scheduledOn(today).map((m) => m.id), [
        'early',
        'aspirin',
        'late',
      ]);
      expect(data.activeOn(today).map((m) => m.id), [
        'early',
        'alt',
        'aspirin',
        'late',
      ]);
      expect(data.scheduledOn(DateTime.utc(2026, 12, 27)).map((m) => m.id), [
        'early',
        'alt',
        'aspirin',
        'late',
      ]);
      expect(data.toggleTaken('early', today), isTrue);
      expect(data.byId('early')!.takenOn(today), isTrue);
      expect(data.setTaken('early', today, false), isTrue);
      expect(data.byId('early')!.takenOn(today), isFalse);
    });

    test('restores JSON strictly and keeps existing state on error', () {
      final data = MedData()
        ..add(med(id: 'a', name: 'Iron'))
        ..add(med(id: 'b', name: 'B12', taken: ['2026-12-01']));
      final encoded = data.json();
      expect(encoded.keys, ['meds']);
      final copy = MedData()..restore(jsonDecode(jsonEncode(encoded)));
      expect(copy.meds.length, 2);
      expect(copy.byId('b')!.taken, ['2026-12-01']);

      copy.restore(null);
      expect(copy.meds.length, 2);

      expect(() => copy.restore('x'), throwsFormatException);
      expect(() => copy.restore({'other': []}), throwsFormatException);
      expect(() => copy.restore({'meds': 'x'}), throwsFormatException);
      expect(
        () => copy.restore({
          'meds': [
            for (var i = 0; i < maxMeds + 1; i++)
              med(id: 'm$i', name: 'Med $i').toJson(),
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => copy.restore({
          'meds': [
            med(id: 'a', name: 'Iron').toJson(),
            med(id: 'a', name: 'Other').toJson(),
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => copy.restore({
          'meds': [
            med(id: 'a', name: 'Iron').toJson(),
            med(id: 'b', name: ' iron ').toJson(),
          ],
        }),
        throwsFormatException,
      );
      expect(
        () => copy.restore({
          'meds': [
            {'id': 'a', 'name': 'Iron'},
          ],
        }),
        throwsFormatException,
      );
      expect(copy.meds.length, 2);

      copy.restore({'meds': []});
      expect(copy.meds, isEmpty);
      copy.restore(null);
      expect(copy.meds, isEmpty);
    });
  });

  group('Journal, backup and data centre', () {
    test('journal round-trips medications and tolerates broken data', () {
      final j = sampleJournal()
        ..entries['2026-12-28'] = {'mood': 4}
        ..meds.add(
          med(
            id: 'm2',
            name: 'Magnesium',
            alternate: true,
            endOn: '2027-01-31',
            note: 'Evening',
            taken: ['2026-12-26', '2026-12-28'],
          ),
        );
      final encoded = jsonEncode(j.json());
      final restored = Journal.read(encoded);
      expect(restored.meds.meds.length, 2);
      expect(restored.meds.byId('m1')!.taken, ['2026-12-27']);
      expect(restored.meds.byId('m2')!.alternate, isTrue);
      expect(restored.meds.byId('m2')!.endOn, '2027-01-31');
      expect(restored.entries['2026-12-28']?['mood'], 4);

      final raw = jsonDecode(encoded) as Map<String, dynamic>;
      (raw['meds'] as Map<String, dynamic>)['meds'] = [
        {'id': 'm1', 'name': 'Iron'},
      ];
      expect(() => Journal.read(jsonEncode(raw)), throwsFormatException);
      (raw['meds'] as Map<String, dynamic>)['meds'] = [
        med(id: 'm1', name: 'Iron').toJson(),
        {'id': 'm2', 'name': 'Broken'},
      ];
      final partial = Journal.read(jsonEncode(raw), lenient: true);
      expect(partial.meds.meds, isEmpty);
      expect(partial.entries['2026-12-28']?['mood'], 4);
      raw['meds'] = 'broken';
      expect(() => Journal.read(jsonEncode(raw)), throwsFormatException);
      final lenient = Journal.read(jsonEncode(raw), lenient: true);
      expect(lenient.meds.meds, isEmpty);
      expect(lenient.entries['2026-12-28']?['mood'], 4);

      final old = jsonDecode(encoded) as Map<String, dynamic>..remove('meds');
      final fromOld = Journal.read(jsonEncode(old));
      expect(fromOld.meds.meds, isEmpty);
    });

    test('backup carries medications and restores marks', () async {
      final j = sampleJournal()
        ..meds.add(
          med(
            id: 'm2',
            name: 'Magnesium',
            alternate: true,
            taken: ['2026-12-26'],
          ),
        );
      final code = await backupCode();
      final sealed = await sealJournal(j, code);
      expect(jsonEncode(j.json()), contains('"meds"'));
      final restored = await unsealJournal(sealed, code);
      expect(restored.meds.meds.length, 2);
      expect(restored.meds.byId('m1')!.taken, ['2026-12-27']);
      expect(restored.meds.byId('m2')!.alternate, isTrue);
    });

    test('data centre counts, deletes and undoes medication data', () {
      final j = Journal()
        ..partner = false
        ..meds.add(
          med(
            id: 'dec',
            name: 'Iron',
            startOn: '2026-12-05',
            taken: ['2026-11-15', '2026-11-30', '2026-12-05', '2026-12-20'],
          ),
        )
        ..meds.add(
          med(
            id: 'nov',
            name: 'Magnesium',
            startOn: '2026-11-10',
            taken: ['2026-11-11', '2026-12-02'],
          ),
        );
      final december = DataPeriod(
        from: DateTime.utc(2026, 12, 1),
        to: DateTime.utc(2026, 12, 31),
      );
      expect(dataKindLabels[DataKind.meds], 'Лекарства и добавки');
      expect(dataKindHints[DataKind.meds], 'Курсы, схема приёма и отметки');
      expect(dataKindCount(j, DataKind.meds, const DataPeriod()), 8);
      expect(dataKindCount(j, DataKind.meds, december), 6);
      expect(previewData(j, {DataKind.meds}, december).total, 6);

      final undo = DataUndo.capture(j, {DataKind.meds});
      final removed = deleteData(j, {DataKind.meds}, december);
      expect(removed, 6);
      expect(j.meds.meds.map((m) => m.id), ['nov']);
      expect(j.meds.byId('nov')!.taken, ['2026-11-11']);

      undo.restore(j);
      expect(j.meds.meds.map((m) => m.id), ['dec', 'nov']);
      expect(j.meds.byId('dec')!.taken.length, 4);
      expect(j.meds.byId('nov')!.taken.length, 2);

      final allCount = dataKindCount(j, DataKind.meds, const DataPeriod());
      expect(deleteData(j, {DataKind.meds}, const DataPeriod()), allCount);
      expect(j.meds.meds, isEmpty);
    });
  });

  group('Visit preparation', () {
    test('adds active medications observation and doctor question', () {
      final j = Journal()
        ..partner = false
        ..meds.add(
          med(
            id: 'late',
            name: 'Magnesium',
            dose: '200 mg',
            time: '21:00',
            alternate: true,
            startOn: '2026-12-27',
          ),
        )
        ..meds.add(
          med(
            id: 'early',
            name: 'Iron',
            dose: '50 mg',
            time: '08:00',
            startOn: '2026-12-01',
          ),
        )
        ..meds.add(med(id: 'future', name: 'Future', startOn: '2026-12-29'))
        ..meds.add(
          med(
            id: 'old',
            name: 'Old',
            startOn: '2026-11-01',
            endOn: '2026-11-10',
          ),
        );
      final brief = VisitBrief(j, today);
      final obs = brief.observations.firstWhere((o) => o.id == 'meds');
      expect(obs.title, 'Лекарства и добавки');
      expect(obs.lines, [
        'Iron, 50 mg, 08:00, каждый день',
        'Magnesium, 200 mg, 21:00, через день',
      ]);
      final question = brief.suggestions
          .firstWhere((s) => s.id == 'meds-review')
          .question;
      expect(
        question,
        'Принимаю лекарства и добавки. Всё ли сочетается и нужно ли что-то изменить?',
      );

      final none = VisitBrief(Journal()..partner = false, today);
      expect(none.observations.where((o) => o.id == 'meds'), isEmpty);
      expect(none.suggestions.where((s) => s.id == 'meds-review'), isEmpty);
    });

    test('English summary translates medication lines and question', () {
      english = true;
      final j = Journal()
        ..partner = false
        ..meds.add(med(id: 'm1', name: 'Iron', dose: '50 mg', time: '08:00'));
      final brief = VisitBrief(j, today);
      final summary = buildVisitSummary(brief, j.visitPrep, tr);
      expect(summary, contains('Medications and supplements'));
      expect(summary, contains('Iron, 50 mg, 08:00, every day'));
      final question = tr(
        brief.suggestions.firstWhere((s) => s.id == 'meds-review').question,
      );
      expect(question, isNot(contains(RegExp('[А-Яа-яЁё]'))));
      expect(question, contains('medications and supplements'));
    });

    test('omits an empty dose in medication lines', () {
      english = true;
      final j = Journal()
        ..partner = false
        ..meds.add(med(id: 'm1', name: 'Vitamin D', dose: '', time: '08:00'));
      final brief = VisitBrief(j, today);
      final obs = brief.observations.firstWhere((o) => o.id == 'meds');
      expect(obs.lines, ['Vitamin D, 08:00, каждый день']);
      expect(tr(obs.lines.single), 'Vitamin D, 08:00, every day');
    });
  });

  group('Meds screen', () {
    testWidgets('empty state opens form and validates input', (t) async {
      final j = Journal()..partner = false;
      await pumpMeds(t, j);
      expect(find.text('Лекарства и добавки'), findsOneWidget);
      expect(find.text('Пока нет лекарств и добавок'), findsOneWidget);
      expect(
        t.getSize(find.byKey(const ValueKey('meds-add'))).height,
        greaterThanOrEqualTo(48),
      );

      await tapVisible(t, find.byKey(const ValueKey('meds-add')));
      expect(find.text('Новый препарат'), findsOneWidget);
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('meds-time')))
            .controller!
            .text,
        '09:00',
      );
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('meds-start')))
            .controller!
            .text,
        '2026-12-28',
      );

      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Введите название препарата.'), findsOneWidget);
      expect(j.meds.meds, isEmpty);

      await t.enterText(find.byKey(const ValueKey('meds-name')), 'Iron');
      await t.enterText(find.byKey(const ValueKey('meds-time')), '25:00');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(
        find.text('Время в формате ЧЧ:ММ, например 09:00.'),
        findsOneWidget,
      );

      await t.enterText(find.byKey(const ValueKey('meds-time')), '08:30');
      await t.enterText(find.byKey(const ValueKey('meds-start')), '2026-02-30');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Дата начала в формате ГГГГ-ММ-ДД.'), findsOneWidget);

      await t.enterText(find.byKey(const ValueKey('meds-start')), '2026-12-10');
      await t.enterText(find.byKey(const ValueKey('meds-end')), '2026-12-01');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(
        find.text('Окончание курса не может быть раньше начала.'),
        findsOneWidget,
      );

      await t.enterText(find.byKey(const ValueKey('meds-end')), '2027-13-01');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(
        find.text('Дата окончания в формате ГГГГ-ММ-ДД или пустое поле.'),
        findsOneWidget,
      );
      expect(j.meds.meds, isEmpty);

      await tapVisible(t, find.byKey(const ValueKey('meds-start-today')));
      await t.enterText(find.byKey(const ValueKey('meds-end')), '');
      await tapVisible(t, find.byKey(const ValueKey('meds-cancel')));
      expect(find.text('Новый препарат'), findsNothing);
      expect(find.text('Пока нет лекарств и добавок'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('adds a medication and shows saved notice', (t) async {
      final j = Journal()..partner = false;
      await pumpMeds(t, j);
      await tapVisible(t, find.byKey(const ValueKey('meds-add')));
      await t.enterText(find.byKey(const ValueKey('meds-name')), '  Iron ');
      await t.enterText(find.byKey(const ValueKey('meds-dose')), '50 mg');
      await t.enterText(find.byKey(const ValueKey('meds-time')), '08:30');
      await tapVisible(t, find.byKey(const ValueKey('meds-start-today')));
      await t.enterText(find.byKey(const ValueKey('meds-note')), 'With food');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));

      expect(find.text('Новый препарат'), findsNothing);
      expect(j.meds.meds.length, 1);
      final m = j.meds.meds.single;
      expect(m.name, 'Iron');
      expect(m.dose, '50 mg');
      expect(m.time, '08:30');
      expect(m.startOn, '2026-12-28');
      expect(m.endOn, isNull);
      expect(m.note, 'With food');
      expect(m.alternate, isFalse);
      expect(find.text('Препарат добавлен'), findsOneWidget);
      expect(find.byKey(const ValueKey('meds-notice')), findsOneWidget);
      expect(
        t
            .widgetList<Semantics>(
              find.ancestor(
                of: find.byKey(const ValueKey('meds-notice')),
                matching: find.byType(Semantics),
              ),
            )
            .any((s) => s.properties.liveRegion == true),
        isTrue,
      );
      expect(find.text('Принято 0 из 1'), findsOneWidget);
      final tile = find.byKey(ValueKey('med-${m.id}'));
      await reveal(t, tile);
      expect(find.textContaining('50 mg'), findsWidgets);
      expect(find.textContaining('Каждый день'), findsWidgets);
      await tapVisible(t, find.byKey(const ValueKey('meds-add')));
      expect(find.text('Новый препарат'), findsOneWidget);
      await tapVisible(t, find.byKey(const ValueKey('meds-cancel')));
      expect(find.byKey(const ValueKey('meds-notice')), findsNothing);
      expect(find.text('Препарат добавлен'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('today checklist toggles and updates adherence', (t) async {
      final j = Journal()
        ..partner = false
        ..meds.add(med(id: 'm1', name: 'Iron', startOn: '2026-12-01'))
        ..meds.add(
          med(
            id: 'alt',
            name: 'Magnesium',
            time: '21:00',
            alternate: true,
            startOn: '2026-12-27',
          ),
        )
        ..meds.add(
          med(
            id: 'future',
            name: 'Future',
            time: '07:00',
            startOn: '2026-12-29',
          ),
        );
      await pumpMeds(t, j);
      expect(find.text('Принято 0 из 1'), findsOneWidget);
      expect(find.byKey(const ValueKey('med-today-m1')), findsOneWidget);
      expect(find.byKey(const ValueKey('med-today-alt')), findsNothing);
      expect(find.byKey(const ValueKey('med-today-future')), findsNothing);

      final checkbox = find.byKey(const ValueKey('med-today-m1'));
      await t.tap(checkbox);
      await t.pumpAndSettle();
      expect(find.text('Принято 1 из 1'), findsOneWidget);
      expect(find.text('Приём отмечен'), findsOneWidget);
      expect(j.meds.byId('m1')!.takenOn(today), isTrue);

      await t.tap(checkbox);
      await t.pumpAndSettle();
      expect(find.text('Принято 0 из 1'), findsOneWidget);
      expect(find.text('Отметка снята'), findsOneWidget);
      expect(j.meds.byId('m1')!.takenOn(today), isFalse);

      final tile = find.byKey(const ValueKey('med-m1'));
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.text('За 30 дней: 0 из 28'), findsOneWidget);
      expect(find.text('Отметок о приёме пока нет.'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('shows empty-today states for off-day and inactive courses', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..meds.add(
          med(
            id: 'alt',
            name: 'Magnesium',
            alternate: true,
            startOn: '2026-12-27',
          ),
        );
      await pumpMeds(t, j, key: const ValueKey('alt-only'));
      expect(find.text('На сегодня приёмов нет.'), findsOneWidget);
      expect(
        find.text('Сегодня день без приёма по схеме «через день».'),
        findsOneWidget,
      );

      final finished = Journal()
        ..partner = false
        ..meds.add(
          med(
            id: 'old',
            name: 'Old',
            startOn: '2026-11-01',
            endOn: '2026-11-10',
          ),
        );
      await pumpMeds(t, finished, key: const ValueKey('finished-only'));
      expect(find.text('На сегодня приёмов нет.'), findsOneWidget);
      expect(
        find.text(
          'Активных курсов на эту дату нет. Отметки и история доступны в списке ниже.',
        ),
        findsOneWidget,
      );
      await reveal(t, find.byKey(const ValueKey('med-old')));
      expect(find.textContaining('Курс завершён'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('edits, deletes and restores a medication with marks', (
      t,
    ) async {
      final j = sampleJournal()
        ..meds.add(
          med(id: 'm2', name: 'Magnesium', time: '21:00', note: 'Evening dose'),
        );
      // Rebuild the first course with a note for the tile details.
      j.meds.update(
        med(
          id: 'm1',
          name: 'Iron',
          dose: '50 mg',
          time: '09:00',
          startOn: '2026-12-01',
          note: 'With food',
          taken: ['2026-12-27'],
        ),
      );
      await pumpMeds(t, j);
      final first = find.byKey(const ValueKey('med-m1'));
      await reveal(t, first);
      await t.tap(first);
      await t.pumpAndSettle();
      expect(find.text('За 30 дней: 1 из 28'), findsOneWidget);
      expect(
        find.text('Отмечено дней: 1. Последние: 27.12.2026'),
        findsOneWidget,
      );
      expect(find.text('With food'), findsOneWidget);
      final editButton = find.byKey(const ValueKey('med-edit-m1'));
      await tapVisible(t, editButton);
      expect(find.text('Изменить препарат'), findsOneWidget);
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('meds-name')))
            .controller!
            .text,
        'Iron',
      );
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('meds-note')))
            .controller!
            .text,
        'With food',
      );

      await t.enterText(find.byKey(const ValueKey('meds-name')), 'Iron Plus');
      await t.enterText(find.byKey(const ValueKey('meds-time')), '10:00');
      await tapVisible(t, find.byKey(const ValueKey('meds-alternate')));
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Препарат сохранён'), findsOneWidget);
      final updated = j.meds.byId('m1')!;
      expect(updated.name, 'Iron Plus');
      expect(updated.time, '10:00');
      expect(updated.alternate, isTrue);
      expect(updated.taken, ['2026-12-27']);
      expect(updated.note, 'With food');

      final editedTile = find.byKey(const ValueKey('med-m1'));
      await reveal(t, editedTile);
      if (find.byKey(const ValueKey('med-delete-m1')).evaluate().isEmpty) {
        await t.tap(editedTile);
        await t.pumpAndSettle();
      }
      await tapVisible(t, find.byKey(const ValueKey('med-delete-m1')));
      expect(j.meds.byId('m1'), isNull);
      expect(j.meds.meds.length, 1);
      expect(find.text('Препарат удалён'), findsOneWidget);
      await t.tap(find.text('Вернуть'));
      await t.pumpAndSettle();
      expect(j.meds.meds.length, 2);
      expect(j.meds.meds.first.id, 'm1');
      expect(j.meds.byId('m1')!.name, 'Iron Plus');
      expect(j.meds.byId('m1')!.taken, ['2026-12-27']);
      expect(t.takeException(), isNull);
    });

    testWidgets('rejects duplicate name and respects the 30-medication limit', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..meds.add(med(id: 'm1', name: 'Iron'));
      await pumpMeds(t, j, key: const ValueKey('dup'));
      await tapVisible(t, find.byKey(const ValueKey('meds-add')));
      await t.enterText(find.byKey(const ValueKey('meds-name')), ' iron ');
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(
        find.text('Препарат с таким названием уже есть в списке.'),
        findsOneWidget,
      );
      expect(j.meds.meds.length, 1);
      await tapVisible(t, find.byKey(const ValueKey('meds-cancel')));

      final full = Journal()..partner = false;
      for (var i = 0; i < maxMeds; i++) {
        full.meds.add(med(id: 'x$i', name: 'Med $i', time: '08:00'));
      }
      await pumpMeds(t, full, key: const ValueKey('full'));
      await reveal(t, find.byKey(const ValueKey('meds-add')));
      await t.tap(find.byKey(const ValueKey('meds-add')));
      await t.pumpAndSettle();
      expect(
        find.text(
          'В списке уже 30 препаратов. Удалите ненужный, чтобы добавить новый.',
        ),
        findsOneWidget,
      );
      expect(find.text('Новый препарат'), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('English mode translates screen, form and errors', (t) async {
      english = true;
      final empty = Journal()..partner = false;
      await pumpMeds(t, empty, key: const ValueKey('en-empty'));
      expect(find.text('Medications and supplements'), findsOneWidget);
      expect(find.text('No medications or supplements yet'), findsOneWidget);
      expectNoCyrillic(t);

      await tapVisible(t, find.byKey(const ValueKey('meds-add')));
      expect(find.text('New medication'), findsOneWidget);
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Enter the medication name.'), findsOneWidget);
      expectNoCyrillic(t);
      await t.enterText(find.byKey(const ValueKey('meds-name')), 'Bad\x7f');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Check the medication fields.'), findsOneWidget);
      expectNoCyrillic(t);
      await tapVisible(t, find.byKey(const ValueKey('meds-cancel')));

      final enJournal = sampleJournal();
      await pumpMeds(t, enJournal, key: const ValueKey('en-filled'));
      await tapVisible(t, find.byKey(const ValueKey('meds-add')));
      expectNoCyrillic(t);
      await tapVisible(t, find.byKey(const ValueKey('meds-cancel')));
      expect(find.text('Taken 0 of 1'), findsOneWidget);
      final checkbox = find.byKey(const ValueKey('med-today-m1'));
      await t.tap(checkbox);
      await t.pumpAndSettle();
      expect(find.text('Intake marked'), findsOneWidget);
      await t.tap(checkbox);
      await t.pumpAndSettle();
      expect(find.text('Mark removed'), findsOneWidget);
      final tile = find.byKey(const ValueKey('med-m1'));
      await reveal(t, tile);
      expect(find.textContaining('Every day'), findsWidgets);
      expect(find.textContaining('Course ongoing'), findsOneWidget);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.text('Last 30 days: 1 of 28'), findsOneWidget);
      expect(find.text('Days marked: 1. Recent: 27 Dec 2026'), findsOneWidget);
      expect(find.byTooltip('Remove medication'), findsOneWidget);
      expectNoCyrillic(t);
      await tapVisible(t, find.byKey(const ValueKey('med-delete-m1')));
      expect(find.text('Medication removed'), findsOneWidget);
      await tapVisible(t, find.text('Restore'));
      expect(enJournal.meds.byId('m1'), isNotNull);
      expect(find.text('Medication restored'), findsOneWidget);
      expectNoCyrillic(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('orders courses and shows status lines', (t) async {
      t.view.physicalSize = const Size(800, 2600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final j = Journal()..partner = false;
      j.meds.add(
        med(
          id: 'fin',
          name: 'Finished',
          startOn: '2026-11-01',
          endOn: '2026-11-10',
        ),
      );
      j.meds.add(
        med(id: 'fut', name: 'Future', time: '07:00', startOn: '2026-12-29'),
      );
      j.meds.add(
        med(
          id: 'zinc',
          name: 'Zinc',
          time: '09:00',
          startOn: '2026-12-01',
          dose: '',
        ),
      );
      j.meds.add(
        med(id: 'iron', name: 'iron', time: '09:00', startOn: '2026-12-01'),
      );
      j.meds.add(
        med(id: 'early', name: 'Early', time: '08:00', startOn: '2026-12-01'),
      );
      j.meds.add(
        med(
          id: 'lim',
          name: 'Limited',
          time: '10:00',
          startOn: '2026-12-01',
          endOn: '2027-01-31',
          alternate: true,
        ),
      );
      await pumpMeds(t, j);
      final order = t
          .widgetList<ExpansionTile>(find.byType(ExpansionTile))
          .map((w) => w.key)
          .toList();
      expect(order, [
        const ValueKey('med-early'),
        const ValueKey('med-iron'),
        const ValueKey('med-zinc'),
        const ValueKey('med-lim'),
        const ValueKey('med-fut'),
        const ValueKey('med-fin'),
      ]);
      expect(find.text('Принято 0 из 3'), findsOneWidget);
      expect(find.text('09:00 · Каждый день'), findsOneWidget);
      expect(find.textContaining('10:00 · Через день'), findsOneWidget);
      expect(find.textContaining('Курс продолжается'), findsWidgets);
      expect(find.textContaining('Курс до 31.01.2027'), findsOneWidget);
      expect(find.textContaining('Курс начнётся 29.12.2026'), findsOneWidget);
      expect(find.textContaining('Курс завершён'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('shows adherence history and zero-schedule state', (t) async {
      t.view.physicalSize = const Size(800, 2200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final j = Journal()..partner = false;
      j.meds.add(
        med(
          id: 'm1',
          name: 'Iron',
          startOn: '2026-12-01',
          taken: [for (var d = 1; d <= 9; d++) '2026-12-0$d'],
        ),
      );
      j.meds.add(
        med(id: 'fut', name: 'Future', time: '07:00', startOn: '2027-01-05'),
      );
      await pumpMeds(t, j);
      final active = find.byKey(const ValueKey('med-m1'));
      await reveal(t, active);
      await t.tap(active);
      await t.pumpAndSettle();
      expect(find.text('За 30 дней: 9 из 28'), findsOneWidget);
      expect(
        find.text(
          'Отмечено дней: 9. Последние: 09.12.2026, 08.12.2026, '
          '07.12.2026, 06.12.2026, 05.12.2026, 04.12.2026, 03.12.2026',
        ),
        findsOneWidget,
      );
      final future = find.byKey(const ValueKey('med-fut'));
      await reveal(t, future);
      await t.tap(future);
      await t.pumpAndSettle();
      expect(
        find.text('В последние 30 дней приёмов по схеме не было.'),
        findsOneWidget,
      );
      expect(find.text('Отметок о приёме пока нет.'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('form rejects control characters and clears error on edit', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await pumpMeds(t, j);
      await tapVisible(t, find.byKey(const ValueKey('meds-add')));
      await t.enterText(find.byKey(const ValueKey('meds-name')), 'Iron\x7f');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Проверьте поля препарата.'), findsOneWidget);
      expect(find.text('Новый препарат'), findsOneWidget);
      expect(j.meds.meds, isEmpty);
      await t.enterText(find.byKey(const ValueKey('meds-name')), 'Iron');
      await t.pump();
      expect(find.text('Проверьте поля препарата.'), findsNothing);
      await t.enterText(
        find.byKey(const ValueKey('meds-note')),
        'Line\x7fBreak',
      );
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Проверьте поля препарата.'), findsOneWidget);
      expect(j.meds.meds, isEmpty);
      await t.enterText(
        find.byKey(const ValueKey('meds-note')),
        'Line one\nLine two',
      );
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(j.meds.meds.length, 1);
      expect(j.meds.meds.single.note, 'Line one\nLine two');
      expect(t.takeException(), isNull);
    });

    testWidgets('reports save failures and still allows editing at the limit', (
      t,
    ) async {
      t.view.physicalSize = const Size(800, 5000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final j = Journal()..partner = false;
      for (var i = 0; i < maxMeds - 1; i++) {
        j.meds.add(
          med(
            id: 'x$i',
            name: 'Med $i',
            time: '08:00',
            alternate: true,
            startOn: '2026-12-27',
          ),
        );
      }
      await pumpMeds(t, j, key: const ValueKey('limit-add'));
      await tapVisible(t, find.byKey(const ValueKey('meds-add')));
      j.meds.add(
        med(
          id: 'ext',
          name: 'External',
          time: '22:00',
          alternate: true,
          startOn: '2026-12-27',
        ),
      );
      expect(j.meds.meds.length, maxMeds);
      await t.enterText(find.byKey(const ValueKey('meds-name')), 'New');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Не удалось сохранить препарат.'), findsOneWidget);
      expect(j.meds.meds.length, maxMeds);
      expect(j.meds.byId('ext'), isNotNull);
      expect(find.text('Препарат добавлен'), findsNothing);

      final tile = find.byKey(const ValueKey('med-ext'));
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const ValueKey('med-edit-ext')));
      expect(find.text('Изменить препарат'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('meds-dose')), '200 mg');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Препарат сохранён'), findsOneWidget);
      expect(j.meds.meds.length, maxMeds);
      expect(j.meds.byId('ext')!.dose, '200 mg');
      expect(t.takeException(), isNull);
    });

    testWidgets('reports save failure when the edited course disappeared', (
      t,
    ) async {
      final j = sampleJournal();
      await pumpMeds(t, j, key: const ValueKey('edit-gone'));
      final tile = find.byKey(const ValueKey('med-m1'));
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const ValueKey('med-edit-m1')));
      await t.enterText(find.byKey(const ValueKey('meds-name')), 'Iron 2');
      j.meds.remove('m1');
      await tapVisible(t, find.byKey(const ValueKey('meds-save')));
      expect(find.text('Не удалось сохранить препарат.'), findsOneWidget);
      expect(j.meds.byId('m1'), isNull);
      expect(j.meds.meds, isEmpty);
      expect(find.text('Пока нет лекарств и добавок'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('failed undo reports an error instead of a restored notice', (
      t,
    ) async {
      final j = sampleJournal();
      await pumpMeds(t, j, key: const ValueKey('undo-fail'));
      final tile = find.byKey(const ValueKey('med-m1'));
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      await tapVisible(t, find.byKey(const ValueKey('med-delete-m1')));
      expect(j.meds.byId('m1'), isNull);
      expect(find.text('Препарат удалён'), findsOneWidget);
      j.meds.add(med(id: 'dup', name: 'IRON', time: '10:00'));
      await t.pump();
      await tapVisible(t, find.text('Вернуть'));
      expect(j.meds.byId('m1'), isNull);
      expect(j.meds.meds.map((m) => m.id), ['dup']);
      expect(find.text('Препарат восстановлен'), findsNothing);
      expect(find.text('Не удалось вернуть препарат.'), findsOneWidget);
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
      final j = sampleJournal()
        ..meds.add(
          med(
            id: 'm2',
            name: 'Magnesium',
            dose: '200 mg',
            time: '21:00',
            alternate: true,
            startOn: '2026-12-27',
            note: 'Take with dinner and plenty of water',
          ),
        );
      await pumpMeds(t, j);
      expect(t.takeException(), isNull);
      expect(
        t.getSize(find.byKey(const ValueKey('meds-add'))).height,
        greaterThanOrEqualTo(48),
      );
      expect(
        t.getSize(find.byKey(const ValueKey('med-today-m1'))).height,
        greaterThanOrEqualTo(48),
      );
      final scroll = find.byKey(const ValueKey('meds-scroll'));
      for (var i = 0; i < 6; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'drag $i');
      }
      await pumpMeds(t, j, key: const ValueKey('compact-two'));
      final tile = find.byKey(const ValueKey('med-m2'));
      await reveal(t, tile);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final edit = find.byKey(const ValueKey('med-edit-m2'));
      await reveal(t, edit);
      expect(t.getSize(edit).height, greaterThanOrEqualTo(48));
      expect(t.getSize(edit).width, greaterThanOrEqualTo(48));
      await t.tap(edit);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final save = find.byKey(const ValueKey('meds-save'));
      await t.ensureVisible(save);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getSize(save).height, greaterThanOrEqualTo(48));
      final cancel = find.byKey(const ValueKey('meds-cancel'));
      await t.ensureVisible(cancel);
      await t.pumpAndSettle();
      expect(t.getSize(cancel).height, greaterThanOrEqualTo(48));
      await t.tap(cancel);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });

    testWidgets('analysis tab opens the medications tile', (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      await t.tap(find.text('Анализ').last);
      await t.pumpAndSettle();
      final list = find.byKey(const ValueKey((false, 2)));
      expect(list, findsOneWidget);
      final tile = find.byKey(const ValueKey('open-meds'));
      await t.dragUntilVisible(tile, list, const Offset(0, -260));
      await t.pumpAndSettle();
      expect(find.text('Курсы, приём и история'), findsOneWidget);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('meds-scroll')), findsOneWidget);
      expect(find.text('Лекарства и добавки'), findsOneWidget);
      expect(find.text('Пока нет лекарств и добавок'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });
}
