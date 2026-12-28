import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/backup.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/ferritin.dart';
import 'package:nearher/ferritin_ui.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;

FerritinReading reading(String day, double value, {double? hb, double? crp}) =>
    FerritinReading(date: day, value: value, hemoglobin: hb, crp: crp);

FerritinSupplement supplement({
  String id = 's1',
  String startedOn = '2026-01-01',
  String schedule = 'daily',
}) => FerritinSupplement(
  id: id,
  drug: 'Iron 50',
  doseMg: 50,
  schedule: schedule,
  time: '08:00',
  reminder: true,
  startedOn: startedOn,
);

FerritinData sample() {
  final d = FerritinData();
  d.addReading(
    const FerritinReading(
      date: '2026-11-01',
      value: 16,
      hemoglobin: 125,
      crp: 2,
      lab: 'Lab A',
      note: 'first',
    ),
  );
  d.addReading(reading('2026-12-01', 11, hb: 112, crp: 8));
  d.addSupplement(supplement(startedOn: '2026-12-01'));
  d.setCheck(
    '2026-12-20',
    const SymptomCheck(scores: {'fatigue': 2, 'hairLoss': 3}, fainting: true),
  );
  d.modes.addAll({'pregnancy', 'vegetarian'});
  d.clots = true;
  d.frequentChange = true;
  d.partnerShare = true;
  d.readCards.add('storage');
  d.usefulCards.add('vitamin-c');
  d.followUpWeeks = 12;
  return d;
}

Map<String, dynamic> supplementRaw() => {
  'id': 's1',
  'drug': 'Iron 50',
  'doseMg': 50,
  'schedule': 'daily',
  'time': '08:00',
  'reminder': true,
  'startedOn': '2026-01-01',
};

Map<String, dynamic> emptyFerritinJson() => {
  'readings': <Object>[],
  'supplements': <Object>[],
  'checks': <String, Object>{},
  'modes': <Object>[],
};

Future<void> reveal(
  WidgetTester t,
  Finder finder, {
  double delta = 260,
  int maxScrolls = 60,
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

void main() {
  tearDown(() => english = false);

  test('Ferritin zones use exact boundaries', () {
    expect(ferritinZone(0), FerritinZone.veryLow);
    expect(ferritinZone(14.9), FerritinZone.veryLow);
    expect(ferritinZone(15), FerritinZone.low);
    expect(ferritinZone(29.9), FerritinZone.low);
    expect(ferritinZone(30), FerritinZone.borderline);
    expect(ferritinZone(49.9), FerritinZone.borderline);
    expect(ferritinZone(50), FerritinZone.comfortable);
    expect(ferritinZone(150), FerritinZone.comfortable);
    expect(ferritinZone(150.1), FerritinZone.high);
    expect(ferritinZone(5000), FerritinZone.high);
    expect(ferritinZoneLabels.keys.toSet(), FerritinZone.values.toSet());
  });

  test('Red flags trigger only on matching data', () {
    final d = FerritinData();
    expect(d.redFlags(), isEmpty);
    d.addReading(reading('2026-12-01', 15));
    d.setCheck('2026-12-01', const SymptomCheck(scores: {'fatigue': 1}));
    expect(d.redFlags(), isEmpty);

    d.addReading(reading('2026-12-02', 14.9, hb: 120));
    expect(d.redFlags(), [FerritinFlag.lowWithSymptoms]);

    d.addReading(reading('2026-12-03', 20, hb: 119));
    expect(d.redFlags(), contains(FerritinFlag.lowHemoglobin));
    expect(d.latestHemoglobinReading?.date, '2026-12-03');

    d.setCheck(
      '2026-12-04',
      const SymptomCheck(
        scores: {'fatigue': 1},
        fainting: true,
        palpitations: true,
        blackStool: true,
      ),
    );
    expect(
      d.redFlags(),
      containsAll([
        FerritinFlag.fainting,
        FerritinFlag.palpitations,
        FerritinFlag.blackStool,
      ]),
    );
    expect(d.redFlags(), isNot(contains(FerritinFlag.lowWithSymptoms)));
    expect(d.redFlags(), isNot(contains(FerritinFlag.pregnancy)));

    d.modes.add('pregnancy');
    expect(d.redFlags(), contains(FerritinFlag.pregnancy));
  });

  test('Far past low ferritin still pairs with the latest symptom check', () {
    final d = FerritinData();
    d.addReading(reading('2026-12-10', 10));
    d.setCheck('2026-12-05', const SymptomCheck(scores: {'fatigue': 2}));
    expect(d.redFlags(), [FerritinFlag.lowWithSymptoms]);
    d.setCheck('2026-12-05', const SymptomCheck());
    expect(d.checks, isEmpty);
    expect(d.redFlags(), isEmpty);
  });

  test('Control date follows the supplement start and follow-up weeks', () {
    final d = FerritinData();
    expect(d.controlDate(), isNull);
    expect(d.daysToControl(DateTime.utc(2026, 1, 1)), isNull);

    d.addSupplement(supplement(startedOn: '2026-01-01'));
    expect(d.controlDate(), date('2026-03-12'));
    expect(d.followUpWeeks, 10);
    expect(d.daysToControl(DateTime.utc(2026, 3, 2)), 10);
    expect(d.daysToControl(DateTime.utc(2026, 3, 12)), 0);
    expect(d.daysToControl(DateTime.utc(2026, 3, 15)), -3);

    d.followUpWeeks = 8;
    expect(d.controlDate(), date('2026-02-26'));
    d.followUpWeeks = 12;
    expect(d.controlDate(), date('2026-03-26'));

    d.followUpWeeks = 10;
    d.addReading(reading('2026-03-01', 22));
    expect(d.controlDate(), date('2026-03-12'));

    d.addReading(reading('2026-03-12', 25));
    expect(d.controlDate(), date('2026-05-21'));
    expect(d.daysToControl(DateTime.utc(2026, 3, 12)), 70);
  });

  test('Earliest supplement start wins the control date', () {
    final d = FerritinData();
    d.addSupplement(supplement(id: 'late', startedOn: '2026-02-01'));
    d.addSupplement(supplement(id: 'early', startedOn: '2026-01-10'));
    expect(d.controlDate(), date('2026-01-10').add(const Duration(days: 70)));
    d.removeSupplement('early');
    expect(d.controlDate(), date('2026-02-01').add(const Duration(days: 70)));
  });

  test('Partner info exposes only the zone and reminder state', () {
    final d = FerritinData();
    final today = DateTime.utc(2026, 12, 27);
    final empty = d.partnerInfo(today);
    expect(empty.zone, isNull);
    expect(empty.reminder, 'none');

    d.addReading(reading('2026-12-20', 22));
    d.addSupplement(supplement(startedOn: '2026-12-20'));
    // Default 10 weeks -> 2027-02-28.
    expect(d.partnerInfo(today).zone, FerritinZone.low);
    expect(d.partnerInfo(today).reminder, 'planned');
    expect(d.partnerInfo(DateTime.utc(2027, 2, 14)).reminder, 'soon');
    expect(d.partnerInfo(DateTime.utc(2027, 2, 28)).reminder, 'due');
    expect(d.partnerInfo(DateTime.utc(2027, 3, 2)).reminder, 'due');

    final labels = [
      ...ferritinZoneLabels.values,
      'Напоминание: пора сдавать контрольный анализ.',
      'Напоминание: скоро контрольный анализ.',
      'Напоминание: контрольный анализ запланирован.',
      'Напоминание: контрольный анализ пока не запланирован.',
      'Зона ферритина пока не указана.',
    ];
    english = true;
    for (final label in labels) {
      expect(
        RegExp(r'\d').hasMatch(tr(label)),
        isFalse,
        reason: 'Partner text must not contain digits: $label',
      );
    }
    for (final label in ferritinZoneLabels.values) {
      expect(RegExp(r'\d').hasMatch(label), isFalse);
    }
  });

  test('Bleeding signals list each reason once', () {
    const none = BleedingSignals();
    expect(none.risk, isFalse);
    expect(none.reasons, isEmpty);

    const all = BleedingSignals(
      longPeriods: 1,
      heavyFlowDays: 2,
      clots: true,
      frequentChange: true,
    );
    expect(all.risk, isTrue);
    expect(all.reasons, hasLength(4));
    expect(all.reasons.toSet(), hasLength(4));
    expect(const BleedingSignals(heavyFlowDays: 1).reasons, [
      'Отмечены обильные дни менструации',
    ]);
  });

  test('Reading insertion keeps newest first and replaces the same date', () {
    final d = FerritinData();
    d.addReading(reading('2026-11-01', 16));
    d.addReading(reading('2026-12-01', 12));
    d.addReading(reading('2026-12-01', 13, hb: 118));
    expect(d.readings, hasLength(2));
    expect(d.latestReading?.date, '2026-12-01');
    expect(d.latestReading?.value, 13);
    expect(d.ascending.map((r) => r.date), ['2026-11-01', '2026-12-01']);
    expect(d.trend, -3);
    expect(d.latestHemoglobinReading?.value, 13);
    expect(d.crpElevated, isFalse);
    d.addReading(reading('2026-12-02', 20, crp: 5.1));
    expect(d.trend, 7);
    expect(d.crpElevated, isTrue);
    expect(ferritinNumber(11.5), '11,5');
  });

  test('JSON roundtrip preserves all ferritin fields and card marks', () {
    final original = sample();
    final json = original.json();
    final restored = FerritinData()..restore(json);
    expect(restored.json(), json);
    expect(restored.modes, {'pregnancy', 'vegetarian'});
    expect(restored.readCards, {'storage'});
    expect(restored.usefulCards, {'vitamin-c'});
    expect(restored.followUpWeeks, 12);
    expect(restored.latestCheck?.total, 5);
    expect(restored.latestCheck?.fainting, isTrue);
    expect(restored.clots, isTrue);
    expect(restored.frequentChange, isTrue);
    expect(restored.partnerShare, isTrue);
    expect(restored.supplements.single.drug, 'Iron 50');

    final j = Journal()..partner = false;
    j.ferritin.restore(json);
    final fromJournal = Journal.read(jsonEncode(j.json()));
    expect(fromJournal.ferritin.json(), json);
  });

  test('Strict restore rejects malformed ferritin data', () {
    Map<String, dynamic> base() => sample().json();

    void bad(String reason, void Function(Map<String, dynamic> m) mutate) {
      final m = base();
      mutate(m);
      expect(
        () => FerritinData().restore(m),
        throwsFormatException,
        reason: reason,
      );
    }

    bad('readings not a list', (m) => m['readings'] = {});
    bad('bad date', (m) => (m['readings'] as List)[0]['date'] = '2026-02-30');
    bad('value too low', (m) => (m['readings'] as List)[0]['value'] = -1);
    bad('value too high', (m) => (m['readings'] as List)[0]['value'] = 5001);
    bad('value not numeric', (m) => (m['readings'] as List)[0]['value'] = '11');
    bad(
      'hemoglobin out of range',
      (m) => (m['readings'] as List)[0]['hemoglobin'] = 20,
    );
    bad('crp out of range', (m) => (m['readings'] as List)[0]['crp'] = 501);
    bad('duplicate reading date', (m) {
      final list = m['readings'] as List;
      list[1]['date'] = list[0]['date'];
    });
    bad('supplement dose too high', (m) {
      (m['supplements'] as List)[0]['doseMg'] = 401;
    });
    bad('supplement schedule unknown', (m) {
      (m['supplements'] as List)[0]['schedule'] = 'weekly';
    });
    bad('supplement time invalid', (m) {
      (m['supplements'] as List)[0]['time'] = '8:00';
    });
    bad('supplement start invalid', (m) {
      (m['supplements'] as List)[0]['startedOn'] = '2026-13-01';
    });
    bad('unknown symptom', (m) {
      (m['checks'] as Map)['2026-12-20']['scores']['unknown'] = 1;
    });
    bad('symptom score too high', (m) {
      (m['checks'] as Map)['2026-12-20']['scores']['fatigue'] = 4;
    });
    bad('symptom score not int', (m) {
      (m['checks'] as Map)['2026-12-20']['scores'] = {'fatigue': '2'};
    });
    bad('unknown mode', (m) => (m['modes'] as List).add('unknown'));
    bad('unknown read card', (m) => (m['readCards'] as List).add('unknown'));
    bad(
      'unknown useful card',
      (m) => (m['usefulCards'] as List).add('unknown'),
    );
    bad('follow-up weeks too small', (m) => m['followUpWeeks'] = 7);
    bad('follow-up weeks too large', (m) => m['followUpWeeks'] = 13);
    bad('flag not bool', (m) => m['clots'] = 'yes');
  });

  test('Journal lenient read drops bad ferritin but keeps the rest', () {
    final map = Journal().json();
    map['ferritin'] = {
      'readings': [
        {'date': 'bad', 'value': 10},
      ],
      'supplements': <Object>[],
      'checks': <String, Object>{},
      'modes': <Object>[],
      'clots': false,
      'frequentChange': false,
      'readCards': <Object>[],
      'usefulCards': <Object>[],
      'partnerShare': false,
      'followUpWeeks': 10,
    };
    map['notes'] = ['keep me'];
    final j = Journal.read(jsonEncode(map), lenient: true);
    expect(j.notes, ['keep me']);
    expect(j.ferritin.readings, isEmpty);
    expect(j.ferritin.followUpWeeks, FerritinData.defaultFollowUpWeeks);
  });

  test('Backup envelope preserves ferritin data', () async {
    final j = Journal()..partner = false;
    j.ferritin.restore(sample().json());
    final before = j.ferritin.json();
    final code = await backupCode();
    final sealed = await sealJournal(j, code);
    final restored = await unsealJournal(sealed, code);
    expect(restored.ferritin.json(), before);
  });

  test('Advice cards are complete, unique and well formed', () {
    expect(ferritinCards.length, greaterThanOrEqualTo(20));
    expect(ferritinCards.length, 22);
    expect(ferritinCards.map((c) => c.id).toSet().length, ferritinCards.length);
    expect(
      ferritinCards.map((c) => c.title).toSet().length,
      ferritinCards.length,
    );
    for (final c in ferritinCards) {
      expect(c.id, isNotEmpty);
      expect(c.title.trim(), isNotEmpty);
      expect(c.text.trim(), isNotEmpty);
      expect(c.action.trim(), isNotEmpty);
      expect(ferritinCardCategories.containsKey(c.category), isTrue);
      expect(ferritinEvidenceLabels.containsKey(c.evidence), isTrue);
      expect(
        c.modes.every(ferritinModeLabels.containsKey),
        isTrue,
        reason: c.id,
      );
      expect(c.zones.difference(FerritinZone.values.toSet()), isEmpty);
      expect(c.text.length, greaterThan(40), reason: c.id);
    }
    expect(
      ferritinCardCategories.keys.toSet(),
      ferritinCards.map((c) => c.category).toSet(),
    );
    expect(
      ferritinEvidenceLabels.keys.toSet(),
      ferritinCards.map((c) => c.evidence).toSet(),
    );
  });

  test('Card ordering and personalization follow zone and modes', () {
    final plain = orderedFerritinCards(null, {});
    expect(plain.map((c) => c.id), ferritinCards.map((c) => c.id));

    final modes = {'vegetarian', 'pregnancy'};
    final ordered = orderedFerritinCards(FerritinZone.low, modes);
    final hotCount = ferritinCards
        .where((c) => ferritinCardRelevant(c, FerritinZone.low, modes))
        .length;
    expect(
      ordered
          .take(hotCount)
          .every((c) => ferritinCardRelevant(c, FerritinZone.low, modes)),
      isTrue,
    );
    expect(
      ordered
          .skip(hotCount)
          .every((c) => !ferritinCardRelevant(c, FerritinZone.low, modes)),
      isTrue,
    );
    expect(ordered.first.id, isNot(ferritinCards.first.id));

    final food = orderedFerritinCards(
      FerritinZone.low,
      modes,
      category: 'food',
    );
    expect(food, isNotEmpty);
    expect(food.every((c) => c.category == 'food'), isTrue);
    expect(ferritinCardRelevant(food.first, FerritinZone.low, modes), isTrue);

    final veryLow = personalizedFerritinAdvice(FerritinZone.veryLow, {
      'pregnancy',
    }, crpElevated: true);
    expect(veryLow, hasLength(3));
    expect(veryLow.toSet(), hasLength(3));
    expect(veryLow.first, contains('сильно снижен'));
    expect(veryLow[1], contains('СРБ'));
    expect(veryLow[2], contains('Беременность'));

    for (final zone in FerritinZone.values) {
      expect(
        personalizedFerritinAdvice(zone, const {}),
        hasLength(1),
        reason: zone.name,
      );
    }
    expect(
      personalizedFerritinAdvice(null, {'vegetarian', 'donor', 'sport'}),
      hasLength(3),
    );
    expect(personalizedFerritinAdvice(null, const {}), isEmpty);

    english = true;
    for (final c in ferritinCards) {
      expect(tr(c.title), isNot(c.title));
      expect(tr(c.text), isNot(c.text));
      expect(tr(c.action), isNot(c.action));
    }
    for (final zone in FerritinZone.values) {
      final advice = personalizedFerritinAdvice(zone, const {});
      expect(tr(advice.single), isNot(advice.single));
    }
  });

  test('Reading and supplement parsing validates fields and trims text', () {
    final low = FerritinReading.parse({
      'date': '2026-12-31',
      'value': 0,
      'hemoglobin': 30,
      'crp': 0,
      'note': '  kept  ',
      'lab': '   ',
    });
    expect(low.value, 0);
    expect(low.hemoglobin, 30);
    expect(low.crp, 0);
    expect(low.note, 'kept');
    expect(low.lab, isNull);
    final high = FerritinReading.parse({
      'date': '2026-12-31',
      'value': 5000,
      'hemoglobin': 250,
      'crp': 500,
    });
    expect(high.value, 5000);
    expect(high.zone, FerritinZone.high);
    expect(high.note, isNull);
    expect(high.lab, isNull);

    void badReading(String reason, Object? raw) {
      expect(
        () => FerritinReading.parse(raw),
        throwsFormatException,
        reason: reason,
      );
    }

    badReading('not a map', 42);
    badReading('date not a string', {'date': 20261231, 'value': 10});
    badReading('missing value', {'date': '2026-12-31'});
    badReading('non-finite value', {'date': '2026-12-31', 'value': double.nan});
    badReading('non-finite value', {
      'date': '2026-12-31',
      'value': double.infinity,
    });
    badReading('hemoglobin non-numeric', {
      'date': '2026-12-31',
      'value': 10,
      'hemoglobin': '120',
    });
    badReading('crp non-numeric', {
      'date': '2026-12-31',
      'value': 10,
      'crp': true,
    });
    badReading('note too long', {
      'date': '2026-12-31',
      'value': 10,
      'note': 'x' * 301,
    });
    badReading('note not a string', {
      'date': '2026-12-31',
      'value': 10,
      'note': 5,
    });
    badReading('lab too long', {
      'date': '2026-12-31',
      'value': 10,
      'lab': 'x' * 81,
    });

    final everyOther = FerritinSupplement.parse({
      ...supplementRaw(),
      'schedule': 'every_other_day',
      'time': '23:59',
      'doseMg': 1,
      'reminder': false,
    });
    expect(everyOther.schedule, 'every_other_day');
    expect(everyOther.time, '23:59');
    expect(everyOther.doseMg, 1);
    expect(everyOther.reminder, isFalse);
    final max = FerritinSupplement.parse({
      ...supplementRaw(),
      'time': '00:00',
      'doseMg': 400,
    });
    expect(max.doseMg, 400);

    expect(() => FerritinSupplement.parse('s1'), throwsFormatException);
    void badSupplement(
      String reason,
      void Function(Map<String, dynamic>) mutate,
    ) {
      final raw = supplementRaw();
      mutate(raw);
      expect(
        () => FerritinSupplement.parse(raw),
        throwsFormatException,
        reason: reason,
      );
    }

    badSupplement('empty id', (m) => m['id'] = '');
    badSupplement('long id', (m) => m['id'] = 'x' * 41);
    badSupplement('blank drug', (m) => m['drug'] = '   ');
    badSupplement('untrimmed drug', (m) => m['drug'] = ' Iron ');
    badSupplement('long drug', (m) => m['drug'] = 'x' * 61);
    badSupplement('drug not a string', (m) => m['drug'] = 50);
    badSupplement('dose below 1', (m) => m['doseMg'] = 0.5);
    badSupplement('reminder not bool', (m) => m['reminder'] = 'yes');
    badSupplement('start not string', (m) => m['startedOn'] = 20260101);
    badSupplement('time out of range', (m) => m['time'] = '24:00');
  });

  test('SymptomCheck tracks emptiness, totals and strict flags', () {
    const empty = SymptomCheck();
    expect(empty.isEmpty, isTrue);
    expect(empty.hasSymptoms, isFalse);
    expect(empty.hasSymptomScores, isFalse);
    expect(empty.total, 0);
    expect(empty.json(), {
      'scores': {},
      'fainting': false,
      'palpitations': false,
      'blackStool': false,
    });

    const zero = SymptomCheck(scores: {'fatigue': 0, 'hairLoss': 2});
    expect(zero.isEmpty, isFalse);
    expect(zero.hasSymptoms, isTrue);
    expect(zero.hasSymptomScores, isTrue);
    expect(zero.total, 2);
    expect(zero.json()['scores'], {'hairLoss': 2});

    const flagOnly = SymptomCheck(fainting: true);
    expect(flagOnly.hasSymptomScores, isFalse);
    expect(flagOnly.isEmpty, isFalse);
    expect(flagOnly.hasSymptoms, isTrue);

    final parsed = SymptomCheck.parse({
      'scores': {'fatigue': 3, 'pallor': 0},
    });
    expect(parsed.scores, {'fatigue': 3});
    expect(parsed.fainting, isFalse);

    final defaults = SymptomCheck.parse({});
    expect(defaults.scores, isEmpty);
    expect(defaults.isEmpty, isTrue);

    expect(() => SymptomCheck.parse('x'), throwsFormatException);
    expect(() => SymptomCheck.parse({'scores': []}), throwsFormatException);
    expect(
      () => SymptomCheck.parse({
        'scores': {'fatigue': -1},
      }),
      throwsFormatException,
    );
    expect(
      () => SymptomCheck.parse({
        'scores': {'fatigue': 4},
      }),
      throwsFormatException,
    );
    expect(
      () => SymptomCheck.parse({'fainting': 'yes'}),
      throwsFormatException,
    );
    expect(
      () => SymptomCheck.parse({'palpitations': 1}),
      throwsFormatException,
    );
    expect(() => SymptomCheck.parse({'blackStool': 0}), throwsFormatException);
  });

  test('Supplements enforce unique ids and capacity', () {
    final d = FerritinData();
    expect(d.addSupplement(supplement(id: 's1')), isTrue);
    expect(d.addSupplement(supplement(id: 's1')), isFalse);
    expect(d.supplements, hasLength(1));
    for (var i = 2; i <= 20; i++) {
      expect(d.addSupplement(supplement(id: 's$i')), isTrue);
    }
    expect(d.supplements, hasLength(20));
    expect(d.addSupplement(supplement(id: 's21')), isFalse);
    expect(d.supplements, hasLength(20));
    d.removeSupplement('missing');
    expect(d.supplements, hasLength(20));
    d.removeSupplement('s1');
    expect(d.supplements, hasLength(19));
    expect(d.addSupplement(supplement(id: 's21')), isTrue);
  });

  test(
    'Control date clamps weeks, ignores early readings and uses civil days',
    () {
      final d = FerritinData();
      d.addSupplement(supplement(startedOn: '2026-01-01'));
      d.followUpWeeks = 1;
      expect(d.controlDate(), date('2026-02-26'));
      d.followUpWeeks = 99;
      expect(d.controlDate(), date('2026-03-26'));

      d.followUpWeeks = 10; // 2026-03-12
      d.addReading(reading('2025-12-15', 9));
      expect(d.controlDate(), date('2026-03-12'));
      d.addReading(reading('2026-04-15', 40));
      expect(d.controlDate(), date('2026-06-24'));
      expect(d.daysToControl(DateTime(2026, 6, 24, 23, 30)), 0);
      expect(d.daysToControl(DateTime.utc(2026, 6, 25)), -1);
    },
  );

  test('Partner reminder boundaries include the 14-day soon window', () {
    final d = FerritinData();
    d.addSupplement(supplement(startedOn: '2026-01-01')); // 2026-03-12
    expect(d.partnerInfo(DateTime.utc(2026, 2, 25)).reminder, 'planned');
    expect(d.partnerInfo(DateTime.utc(2026, 2, 26)).reminder, 'soon');
    expect(d.partnerInfo(DateTime.utc(2026, 3, 11)).reminder, 'soon');
    expect(d.partnerInfo(DateTime.utc(2026, 3, 12)).reminder, 'due');
    expect(d.partnerInfo(DateTime.utc(2026, 3, 13)).reminder, 'due');
    expect(d.partnerInfo(DateTime.utc(2026, 3, 12)).zone, isNull);

    d.addReading(reading('2026-03-10', 151));
    expect(d.controlDate(), date('2026-03-12'));
    expect(d.partnerInfo(DateTime.utc(2026, 3, 12)).zone, FerritinZone.high);
    d.addReading(reading('2026-03-12', 200.4));
    expect(d.controlDate(), date('2026-05-21'));
    expect(d.partnerInfo(DateTime.utc(2026, 5, 21)).reminder, 'due');
    expect(d.partnerInfo(DateTime.utc(2026, 5, 20)).reminder, 'soon');
  });

  test('Trend and CRP follow the latest readings only', () {
    final d = FerritinData();
    expect(d.trend, isNull);
    d.addReading(reading('2026-11-01', 20));
    expect(d.trend, isNull);
    expect(d.crpElevated, isFalse);
    d.addReading(reading('2026-12-01', 20, crp: 5));
    expect(d.trend, 0);
    expect(d.crpElevated, isFalse);
    d.addReading(reading('2026-12-02', 25, crp: 5.1));
    expect(d.trend, 5);
    expect(d.crpElevated, isTrue);
    d.addReading(reading('2026-12-03', 26));
    expect(d.trend, 1);
    expect(d.crpElevated, isFalse);
  });

  test('Restore rejects bad containers and accepts minimal defaults', () {
    final kept = FerritinData()..addReading(reading('2026-12-01', 15));
    kept.restore(null);
    expect(kept.readings, hasLength(1));
    expect(() => FerritinData().restore('ferritin'), throwsFormatException);

    void bad(String reason, void Function(Map<String, dynamic>) mutate) {
      final m = emptyFerritinJson();
      mutate(m);
      expect(
        () => FerritinData().restore(m),
        throwsFormatException,
        reason: reason,
      );
    }

    bad('readings too many', (m) {
      m['readings'] = List.filled(501, {'date': '2026-01-01', 'value': 10});
    });
    bad('supplements not a list', (m) => m['supplements'] = {});
    bad('supplements too many', (m) {
      m['supplements'] = List.filled(21, supplement().json());
    });
    bad('duplicate supplement ids', (m) {
      m['supplements'] = [
        supplement(id: 'dup').json(),
        supplement(id: 'dup').json(),
      ];
    });
    bad('checks not a map', (m) => m['checks'] = <Object>[]);
    bad('too many checks', (m) {
      m['checks'] = {for (var i = 0; i < 2001; i++) 'k$i': <String, Object>{}};
    });
    bad('check day invalid', (m) {
      (m['checks'] as Map)['2026-02-30'] = <String, Object>{};
    });
    bad('check value not a map', (m) {
      (m['checks'] as Map)['2026-01-01'] = 'x';
    });
    bad('modes not a list', (m) => m['modes'] = {});
    bad('mode not a string', (m) => (m['modes'] as List).add(7));
    bad('read cards not a list', (m) => m['readCards'] = 'storage');
    bad('read card not a string', (m) => m['readCards'] = [1]);
    bad('useful card not a string', (m) => m['usefulCards'] = [1]);
    bad('useful card unknown', (m) => m['usefulCards'] = ['nope']);
    bad('partner flag not bool', (m) => m['partnerShare'] = 1);
    bad('frequent change flag not bool', (m) => m['frequentChange'] = 'no');
    bad('weeks not an int', (m) => m['followUpWeeks'] = 10.5);
    bad('weeks as string', (m) => m['followUpWeeks'] = '10');

    final minimal = FerritinData()..restore(emptyFerritinJson());
    expect(minimal.followUpWeeks, FerritinData.defaultFollowUpWeeks);
    expect(minimal.clots, isFalse);
    expect(minimal.frequentChange, isFalse);
    expect(minimal.partnerShare, isFalse);
    expect(minimal.readCards, isEmpty);
    expect(minimal.usefulCards, isEmpty);
    expect(minimal.json()['readCards'], isEmpty);
  });

  test('Number helpers and control phrases cover every state', () {
    expect(parseFerritinNumber(' 12,5 '), 12.5);
    expect(parseFerritinNumber('12.5'), 12.5);
    expect(parseFerritinNumber(''), isNull);
    expect(parseFerritinNumber('abc'), isNull);
    expect(ferritinNumber(50), '50');
    expect(ferritinNumber(0), '0');
    expect(ferritinNumber(11.5), '11,5');
    expect(ferritinNumber(12.34), '12,3');
    expect(controlPhrase(null), 'Дата контроля пока не рассчитана');
    expect(controlPhrase(5), 'Через 5 дн.');
    expect(controlPhrase(1), 'Через 1 дн.');
    expect(controlPhrase(0), 'Сегодня');
    expect(controlPhrase(-1), 'Просрочен на 1 дн.');
    expect(controlPhrase(-12), 'Просрочен на 12 дн.');
  });

  test('Card relevance and category filters keep author order', () {
    final storage = ferritinCards.firstWhere((c) => c.id == 'storage');
    expect(ferritinCardRelevant(storage, null, const {}), isFalse);
    expect(ferritinCardRelevant(storage, FerritinZone.low, const {}), isFalse);
    expect(ferritinCardRelevant(storage, FerritinZone.high, const {}), isFalse);
    final noGuess = ferritinCards.firstWhere((c) => c.id == 'no-guess');
    expect(ferritinCardRelevant(noGuess, FerritinZone.high, const {}), isTrue);
    expect(ferritinCardRelevant(noGuess, FerritinZone.low, const {}), isFalse);
    final plant = ferritinCards.firstWhere((c) => c.id == 'plant');
    expect(ferritinCardRelevant(plant, null, const {'vegetarian'}), isTrue);
    expect(ferritinCardRelevant(plant, null, const {}), isFalse);

    final vegetarianFood = orderedFerritinCards(null, const {
      'vegetarian',
    }, category: 'food');
    expect(vegetarianFood.map((c) => c.id), [
      'plant',
      'plate',
      'vitamin-c',
      'heme',
      'cast-iron',
    ]);
    expect(orderedFerritinCards(null, const {}, category: 'unknown'), isEmpty);
    expect(orderedFerritinCards(null, const {}).length, ferritinCards.length);
  });

  test('Personalized advice covers every zone, mode and translation', () {
    final expected = {
      FerritinZone.veryLow: 'сильно снижен',
      FerritinZone.low: 'ниже комфортного',
      FerritinZone.borderline: 'пограничный',
      FerritinZone.comfortable: 'комфортном диапазоне',
      FerritinZone.high: 'высокий',
    };
    for (final e in expected.entries) {
      final advice = personalizedFerritinAdvice(e.key, const {});
      expect(advice, hasLength(1), reason: e.key.name);
      expect(
        advice.single.toLowerCase(),
        contains(e.value),
        reason: e.key.name,
      );
    }

    final all = personalizedFerritinAdvice(null, {
      'pregnancy',
      'vegetarian',
      'donor',
      'sport',
    }, crpElevated: true);
    expect(all, hasLength(5));
    expect(all[0], contains('СРБ'));
    expect(all[1], contains('Беременность'));
    expect(all[2], contains('Вегетарианский'));
    expect(all[3], contains('Донорство'));
    expect(all[4], contains('Интенсивный спорт'));
    expect(all.toSet(), hasLength(5));
    expect(
      personalizedFerritinAdvice(null, const {}, crpElevated: true),
      hasLength(1),
    );
    expect(
      personalizedFerritinAdvice(FerritinZone.low, const {}, crpElevated: true),
      hasLength(2),
    );

    final source = <String>[
      for (final zone in FerritinZone.values)
        ...personalizedFerritinAdvice(zone, const {}),
      ...all,
    ];
    english = true;
    for (final line in source) {
      final translated = tr(line);
      expect(translated, isNot(line), reason: line);
      expect(
        RegExp('[А-Яа-яЁё]').hasMatch(translated),
        isFalse,
        reason: translated,
      );
    }
  });

  testWidgets('Adds a reading through the form and validates bad input', (
    t,
  ) async {
    final j = Journal();
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('ferritin-add-reading')), findsOneWidget);
    expect(find.byKey(const ValueKey('ferritin-zone-badge')), findsNothing);
    expect(find.byKey(const ValueKey('ferritin-control')), findsNothing);

    await t.tap(find.byKey(const ValueKey('ferritin-add-reading')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('reading-date')), '2026-12-20');
    await t.enterText(find.byKey(const ValueKey('reading-value')), 'abc');
    await t.ensureVisible(find.byKey(const ValueKey('reading-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('reading-save')));
    await t.pumpAndSettle();
    expect(j.ferritin.readings, isEmpty);
    expect(
      find.textContaining('Проверьте поля: дата в формате'),
      findsOneWidget,
    );

    await t.enterText(find.byKey(const ValueKey('reading-value')), '12');
    await t.enterText(find.byKey(const ValueKey('reading-hemoglobin')), '118');
    await t.enterText(find.byKey(const ValueKey('reading-lab')), 'Lab A');
    await t.enterText(
      find.byKey(const ValueKey('reading-note')),
      'Morning, fasting',
    );
    await t.ensureVisible(find.byKey(const ValueKey('reading-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('reading-save')));
    await t.pumpAndSettle();
    expect(j.ferritin.readings, hasLength(1));
    final saved = j.ferritin.readings.single;
    expect(saved.date, '2026-12-20');
    expect(saved.value, 12);
    expect(saved.hemoglobin, 118);
    expect(saved.lab, 'Lab A');
    expect(saved.note, 'Morning, fasting');
    expect(find.byKey(const ValueKey('ferritin-zone-badge')), findsOneWidget);
  });

  testWidgets('Adds an iron supplement and unlocks the control date', (
    t,
  ) async {
    final j = Journal();
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    final add = find.byKey(const ValueKey('ferritin-add-supplement'));
    await t.scrollUntilVisible(add, 300);
    await t.pumpAndSettle();
    await t.tap(add);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('supplement-drug')), 'Iron 50');
    await t.enterText(find.byKey(const ValueKey('supplement-dose')), '50');
    await t.enterText(find.byKey(const ValueKey('supplement-time')), '08:00');
    await t.enterText(
      find.byKey(const ValueKey('supplement-start')),
      '2026-12-27',
    );
    await t.ensureVisible(find.byKey(const ValueKey('supplement-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('supplement-save')));
    await t.pumpAndSettle();
    expect(j.ferritin.supplements, hasLength(1));
    final saved = j.ferritin.supplements.single;
    expect(saved.drug, 'Iron 50');
    expect(saved.doseMg, 50);
    expect(saved.schedule, 'daily');
    expect(saved.time, '08:00');
    expect(saved.startedOn, '2026-12-27');
    expect(j.ferritin.controlDate(), date('2027-03-07'));
    expect(find.textContaining('Начало приёма:'), findsOneWidget);
  });

  testWidgets('Shows red flags and a digit-free partner preview', (t) async {
    final j = Journal();
    j.ferritin.restore(sample().json());
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    final flags = find.byKey(const ValueKey('ferritin-red-flags'));
    await t.scrollUntilVisible(flags, 300);
    await t.pumpAndSettle();
    expect(flags, findsOneWidget);
    expect(find.textContaining('Обратитесь к врачу'), findsOneWidget);

    final preview = find.byKey(const ValueKey('ferritin-partner-preview'));
    await t.scrollUntilVisible(preview, 300);
    await t.pumpAndSettle();
    final texts = t
        .widgetList<RichText>(
          find.descendant(of: preview, matching: find.byType(RichText)),
        )
        .map((w) => w.text.toPlainText())
        .toList();
    expect(texts, isNotEmpty);
    for (final line in texts) {
      expect(
        RegExp(r'\d').hasMatch(line),
        isFalse,
        reason: 'Partner preview must stay digit-free: $line',
      );
      expect(line, isNot(contains('11')));
      expect(line, isNot(contains('112')));
    }
    final send = find.byKey(const ValueKey('ferritin-partner-send'));
    await t.scrollUntilVisible(send, 300);
    await t.pumpAndSettle();
    expect(send, findsOneWidget);
  });

  testWidgets('Compact screen with 200% text has no layout exceptions', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final j = Journal();
    j.ferritin.restore(sample().json());
    j.ferritin.modes.addAll({'donor', 'sport'});
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    final scroll = find.byKey(const ValueKey('ferritin-scroll'));
    for (var i = 0; i < 18; i++) {
      await t.drag(scroll, const Offset(0, -420));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'after drag $i');
    }
    expect(t.takeException(), isNull);

    // The forms must also fit on a narrow screen with large text.
    final addReading = find.byKey(const ValueKey('ferritin-add-reading'));
    for (var i = 0; i < 30 && addReading.evaluate().isEmpty; i++) {
      await t.drag(scroll, const Offset(0, 500));
      await t.pumpAndSettle();
    }
    await t.ensureVisible(addReading);
    await t.pumpAndSettle();
    await t.tap(addReading);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.enterText(find.byKey(const ValueKey('reading-value')), '11');
    final sheet = find.byType(SingleChildScrollView);
    for (var i = 0; i < 4; i++) {
      await t.drag(sheet, const Offset(0, -300));
      await t.pumpAndSettle();
    }
    await t.tap(find.byKey(const ValueKey('reading-save')));
    await t.pumpAndSettle();
    expect(j.ferritin.readings.length, 3);
    expect(t.takeException(), isNull);
  });

  testWidgets('English mode leaves no Russian UI text on screen', (t) async {
    english = true;
    final j = Journal();
    j.ferritin.restore(sample().json());
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    final cyrillic = RegExp('[А-Яа-яЁё]');
    void check() {
      for (final w in t.widgetList<RichText>(find.byType(RichText))) {
        final s = w.text.toPlainText();
        expect(cyrillic.hasMatch(s), isFalse, reason: 'Untranslated text: $s');
      }
      for (final w in t.widgetList<Tooltip>(find.byType(Tooltip))) {
        final s = w.message ?? '';
        expect(
          cyrillic.hasMatch(s),
          isFalse,
          reason: 'Untranslated tooltip: $s',
        );
      }
    }

    check();
    final scroll = find.byKey(const ValueKey('ferritin-scroll'));
    for (var i = 0; i < 16; i++) {
      await t.drag(scroll, const Offset(0, -400));
      await t.pumpAndSettle();
      check();
    }
    expect(find.textContaining('Read '), findsOneWidget);
  });

  testWidgets('Shows trend, CRP warning, chart summary and control countdown', (
    t,
  ) async {
    final j = Journal();
    j.ferritin.restore(sample().json());
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    expect(find.text('Снизился на 5 нг/мл'), findsOneWidget);
    expect(
      find.text(
        'СРБ повышен: ферритин может быть ложно нормальным на фоне воспаления.',
      ),
      findsOneWidget,
    );
    expect(find.text('23.02.2027 · Через 58 дн.'), findsOneWidget);
    expect(find.byKey(const ValueKey('ferritin-control')), findsOneWidget);
    final chart = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          (w.properties.label ?? '').startsWith('График ферритина'),
    );
    expect(chart, findsOneWidget);
    expect(
      t.widget<Semantics>(chart).properties.label,
      'График ферритина: 01.11.2026: 16, 01.12.2026: 11',
    );
  });

  testWidgets('Shows unchanged trend and today/overdue control phrases', (
    t,
  ) async {
    final j = Journal();
    j.ferritin.addReading(reading('2026-11-01', 20));
    j.ferritin.addReading(reading('2026-12-01', 20));
    j.ferritin.addSupplement(supplement(startedOn: '2026-12-01'));
    Future<void> pumpAt(DateTime today) async {
      await t.pumpWidget(
        MaterialApp(home: FerritinPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
    }

    await pumpAt(DateTime.utc(2027, 2, 9));
    expect(find.text('Без изменений с прошлого анализа'), findsOneWidget);
    expect(find.text('09.02.2027 · Сегодня'), findsOneWidget);

    await pumpAt(DateTime.utc(2027, 2, 12));
    expect(find.text('09.02.2027 · Просрочен на 3 дн.'), findsOneWidget);
  });

  testWidgets('Deletes a reading and restores it with undo', (t) async {
    final j = Journal();
    j.ferritin.restore(sample().json());
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    await reveal(
      t,
      find.byKey(const ValueKey('ferritin-add-reading-secondary')),
      delta: 300,
    );
    final deletes = find.byTooltip('Удалить анализ');
    expect(deletes, findsNWidgets(2));
    await t.ensureVisible(deletes.first);
    await t.pumpAndSettle();
    await t.tap(deletes.first);
    await t.pumpAndSettle();
    expect(j.ferritin.readings, hasLength(1));
    expect(j.ferritin.latestReading?.date, '2026-11-01');
    expect(find.text('Анализ удалён'), findsOneWidget);
    await t.tap(find.text('Вернуть'));
    await t.pumpAndSettle();
    expect(j.ferritin.readings, hasLength(2));
    expect(j.ferritin.latestReading?.date, '2026-12-01');
  });

  testWidgets('Follow-up week chips recalculate the control date', (t) async {
    final j = Journal();
    j.ferritin.addSupplement(supplement(startedOn: '2026-12-01'));
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    expect(find.textContaining('09.02.2027'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('ferritin-weeks-8')));
    await t.pumpAndSettle();
    expect(j.ferritin.followUpWeeks, 8);
    expect(j.ferritin.controlDate(), date('2027-01-26'));
    expect(find.textContaining('26.01.2027'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('ferritin-weeks-12')));
    await t.pumpAndSettle();
    expect(j.ferritin.followUpWeeks, 12);
    expect(j.ferritin.controlDate(), date('2027-02-23'));
    expect(find.textContaining('23.02.2027'), findsOneWidget);
  });

  testWidgets('Diary bleeding signals and cycle checkboxes show reasons', (
    t,
  ) async {
    final j = Journal();
    for (var d = 1; d <= 9; d++) {
      j.days.add('2026-12-${d.toString().padLeft(2, '0')}');
    }
    j.entries['2026-12-05'] = {'flow': 'heavy'};
    j.entries['2026-12-06'] = {'flow': 'heavy'};
    // Outside the 180-day window and in the future: both ignored.
    j.entries['2026-05-01'] = {'flow': 'heavy'};
    j.entries['2026-12-28'] = {'flow': 'heavy'};
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    final clots = find.byKey(const ValueKey('ferritin-clots'));
    await reveal(t, clots);
    expect(find.text('· Менструация длится дольше 7 дней'), findsOneWidget);
    expect(find.text('· Отмечены обильные дни менструации'), findsOneWidget);
    expect(
      find.text('Это повод обсудить с гинекологом, а не норма.'),
      findsOneWidget,
    );

    await t.tap(clots);
    await t.pumpAndSettle();
    expect(j.ferritin.clots, isTrue);
    expect(find.text('· Сгустки при менструации'), findsOneWidget);

    final change = find.byKey(const ValueKey('ferritin-frequent-change'));
    await t.ensureVisible(change);
    await t.pumpAndSettle();
    await t.tap(change);
    await t.pumpAndSettle();
    expect(j.ferritin.frequentChange, isTrue);
    expect(find.text('· Смена средства чаще чем раз в 2 часа'), findsOneWidget);
    await t.tap(change);
    await t.pumpAndSettle();
    expect(j.ferritin.frequentChange, isFalse);
    expect(find.text('· Смена средства чаще чем раз в 2 часа'), findsNothing);
  });

  testWidgets('Symptom check and modes save to the journal and raise flags', (
    t,
  ) async {
    final j = Journal();
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();

    final fatigue = find.byKey(const ValueKey('symptom-fatigue-2'));
    await reveal(t, fatigue);
    await t.tap(fatigue);
    await t.pumpAndSettle();
    expect(j.ferritin.checks['2026-12-27']?.scores, {'fatigue': 2});
    expect(find.text('Сумма симптомов: 2 из 27'), findsOneWidget);

    final none = find.byKey(const ValueKey('symptom-fatigue-0'));
    await t.ensureVisible(none);
    await t.pumpAndSettle();
    await t.tap(none);
    await t.pumpAndSettle();
    expect(j.ferritin.checks, isEmpty);
    expect(find.textContaining('Сумма симптомов'), findsNothing);

    final fainting = find.byKey(const ValueKey('symptom-fainting'));
    await reveal(t, fainting, delta: 120);
    await t.tap(fainting);
    await t.pumpAndSettle();
    expect(j.ferritin.checks['2026-12-27']?.fainting, isTrue);

    final list = find.byKey(const ValueKey('ferritin-scroll'));
    final banner = find.byKey(const ValueKey('ferritin-red-flags'));
    for (var i = 0; i < 20 && banner.evaluate().isEmpty; i++) {
      await t.drag(list, const Offset(0, 650));
      await t.pumpAndSettle();
    }
    expect(banner, findsOneWidget);
    expect(find.text('· Был обморок'), findsOneWidget);

    final pregnancy = find.byKey(const ValueKey('ferritin-mode-pregnancy'));
    await reveal(t, pregnancy, delta: 300);
    await t.tap(pregnancy);
    await t.pumpAndSettle();
    expect(j.ferritin.modes, {'pregnancy'});
    const pregnancyAdvice =
        'Беременность или планирование: потребность в железе выше';
    expect(find.textContaining(pregnancyAdvice), findsOneWidget);

    await t.tap(pregnancy);
    await t.pumpAndSettle();
    expect(j.ferritin.modes, isEmpty);
    expect(find.textContaining(pregnancyAdvice), findsNothing);
  });

  testWidgets('Advice category filter and card marks update the journal', (
    t,
  ) async {
    final j = Journal();
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    final food = find.byKey(const ValueKey('ferritin-category-food'));
    await reveal(t, food, delta: 300, maxScrolls: 80);
    await t.tap(food);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('advice-vitamin-c')), findsOneWidget);
    expect(find.byKey(const ValueKey('advice-storage')), findsNothing);

    final card = find.byKey(const ValueKey('advice-vitamin-c'));
    await reveal(t, card, delta: 200);
    await t.tap(card);
    await t.pumpAndSettle();

    final read = find.byKey(const ValueKey('advice-read-vitamin-c'));
    await t.ensureVisible(read);
    await t.pumpAndSettle();
    await t.tap(read);
    await t.pumpAndSettle();
    expect(j.ferritin.readCards, {'vitamin-c'});
    expect(find.text('Прочитано 1 из 22'), findsOneWidget);

    final useful = find.byKey(const ValueKey('advice-useful-vitamin-c'));
    await t.ensureVisible(useful);
    await t.pumpAndSettle();
    await t.tap(useful);
    await t.pumpAndSettle();
    expect(j.ferritin.usefulCards, {'vitamin-c'});
    await t.tap(useful);
    await t.pumpAndSettle();
    expect(j.ferritin.usefulCards, isEmpty);

    final all = find.byKey(const ValueKey('ferritin-category-all'));
    await t.ensureVisible(all);
    await t.pumpAndSettle();
    await t.tap(all);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('advice-storage')), findsOneWidget);
  });

  testWidgets(
    'Adds an every-other-day supplement without reminder and rejects bad input',
    (t) async {
      final j = Journal();
      final today = DateTime.utc(2026, 12, 27);
      await t.pumpWidget(
        MaterialApp(home: FerritinPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      final add = find.byKey(const ValueKey('ferritin-add-supplement'));
      await reveal(t, add, delta: 300);
      await t.tap(add);
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const ValueKey('supplement-dose')), '100');
      await t.ensureVisible(find.byKey(const ValueKey('supplement-save')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('supplement-save')));
      await t.pumpAndSettle();
      expect(j.ferritin.supplements, isEmpty);
      expect(
        find.textContaining('Проверьте поля: название препарата'),
        findsOneWidget,
      );

      await t.enterText(
        find.byKey(const ValueKey('supplement-drug')),
        'Maltofer',
      );
      final everyOther = find.byKey(
        const ValueKey('supplement-schedule-every_other_day'),
      );
      await t.ensureVisible(everyOther);
      await t.pumpAndSettle();
      await t.tap(everyOther);
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('supplement-time')), '20:30');
      final reminder = find.byKey(const ValueKey('supplement-reminder'));
      await t.ensureVisible(reminder);
      await t.pumpAndSettle();
      await t.tap(reminder);
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const ValueKey('supplement-save')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('supplement-save')));
      await t.pumpAndSettle();
      expect(j.ferritin.supplements, hasLength(1));
      final saved = j.ferritin.supplements.single;
      expect(saved.drug, 'Maltofer');
      expect(saved.doseMg, 100);
      expect(saved.schedule, 'every_other_day');
      expect(saved.time, '20:30');
      expect(saved.reminder, isFalse);
      expect(saved.startedOn, '2026-12-27');
      expect(find.text('Через день'), findsOneWidget);
      expect(find.text('20:30'), findsOneWidget);
      expect(find.text('Напоминание'), findsNothing);
    },
  );

  testWidgets(
    'Shows the supplement limit snackbar instead of exceeding capacity',
    (t) async {
      final j = Journal();
      for (var i = 0; i < 20; i++) {
        expect(j.ferritin.addSupplement(supplement(id: 's$i')), isTrue);
      }
      final today = DateTime.utc(2026, 12, 27);
      await t.pumpWidget(
        MaterialApp(home: FerritinPage(j, today, (action) => action())),
      );
      await t.pumpAndSettle();
      final add = find.byKey(const ValueKey('ferritin-add-supplement'));
      await reveal(t, add, delta: 400, maxScrolls: 90);
      await t.tap(add);
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('supplement-drug')),
        'Iron 50',
      );
      await t.enterText(find.byKey(const ValueKey('supplement-dose')), '50');
      await t.ensureVisible(find.byKey(const ValueKey('supplement-save')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('supplement-save')));
      await t.pumpAndSettle();
      expect(j.ferritin.supplements, hasLength(20));
      expect(
        find.text('Не удалось добавить приём: достигнут лимит.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Partner switch previews zone and reminder without digits', (
    t,
  ) async {
    final j = Journal();
    j.ferritin.addReading(reading('2026-12-20', 22));
    j.ferritin.addSupplement(supplement(startedOn: '2026-12-20'));
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    final share = find.byKey(const ValueKey('ferritin-partner-share'));
    await reveal(t, share, delta: 400, maxScrolls: 80);
    final preview = find.byKey(const ValueKey('ferritin-partner-preview'));
    expect(preview, findsNothing);
    await t.tap(share);
    await t.pumpAndSettle();
    expect(j.ferritin.partnerShare, isTrue);
    expect(preview, findsOneWidget);
    expect(find.text('Зона ферритина: Низкий запас'), findsOneWidget);
    expect(
      find.text('Напоминание: контрольный анализ запланирован.'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('ferritin-partner-send')), findsOneWidget);

    await t.tap(share);
    await t.pumpAndSettle();
    expect(j.ferritin.partnerShare, isFalse);
    expect(preview, findsNothing);
  });

  testWidgets('English mode translates forms, errors and delete tooltips', (
    t,
  ) async {
    english = true;
    final j = Journal();
    j.ferritin.restore(sample().json());
    final today = DateTime.utc(2026, 12, 27);
    await t.pumpWidget(
      MaterialApp(home: FerritinPage(j, today, (action) => action())),
    );
    await t.pumpAndSettle();
    final cyrillic = RegExp('[А-Яа-яЁё]');
    void check() {
      for (final w in t.widgetList<RichText>(find.byType(RichText))) {
        final s = w.text.toPlainText();
        expect(cyrillic.hasMatch(s), isFalse, reason: 'Untranslated text: $s');
      }
      for (final w in t.widgetList<Tooltip>(find.byType(Tooltip))) {
        final s = w.message ?? '';
        expect(
          cyrillic.hasMatch(s),
          isFalse,
          reason: 'Untranslated tooltip: $s',
        );
      }
    }

    check();
    final addReading = find.byKey(const ValueKey('ferritin-add-reading'));
    await reveal(t, addReading);
    await t.tap(addReading);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('reading-value')), 'oops');
    await t.ensureVisible(find.byKey(const ValueKey('reading-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('reading-save')));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Check the fields: date as YYYY-MM-DD'),
      findsOneWidget,
    );
    check();
    Navigator.of(t.element(find.byType(FerritinPage))).pop();
    await t.pumpAndSettle();

    final add = find.byKey(const ValueKey('ferritin-add-supplement'));
    await reveal(t, add, delta: 300);
    await t.tap(add);
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('supplement-dose')), '999');
    await t.ensureVisible(find.byKey(const ValueKey('supplement-save')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('supplement-save')));
    await t.pumpAndSettle();
    expect(
      find.textContaining('Check the fields: supplement name'),
      findsOneWidget,
    );
    check();
    Navigator.of(t.element(find.byType(FerritinPage))).pop();
    await t.pumpAndSettle();

    await reveal(
      t,
      find.byKey(const ValueKey('ferritin-add-reading-secondary')),
      delta: -300,
    );
    final deleteTooltip = find.byTooltip('Delete test');
    expect(deleteTooltip, findsNWidgets(2));
    check();
  });
}
