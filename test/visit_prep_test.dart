import 'dart:convert';

import 'package:flutter/services.dart'
    show MethodCall, MethodChannel, PlatformException, SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/backup.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/data_center.dart';
import 'package:nearher/diary.dart' show EntryPage;
import 'package:nearher/ferritin.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/main.dart';
import 'package:nearher/visit_prep.dart';
import 'package:nearher/visit_prep_ui.dart';

final today = DateTime.utc(2026, 12, 28);
final december = DataPeriod(
  from: DateTime.utc(2026, 12, 1),
  to: DateTime.utc(2026, 12, 31),
);
final november = DataPeriod(
  from: DateTime.utc(2026, 11, 1),
  to: DateTime.utc(2026, 11, 30),
);

void addPeriod(Journal j, DateTime start, {int days = 5}) {
  for (var i = 0; i < days; i++) {
    j.days.add(iso(start.add(Duration(days: i))));
  }
}

VisitObservation observation(VisitBrief b, String id) =>
    b.observations.firstWhere((o) => o.id == id);

VisitSuggestion suggestion(VisitBrief b, String id) =>
    b.suggestions.firstWhere((s) => s.id == id);

List<String> suggestionIds(VisitBrief b) => [
  for (final s in b.suggestions) s.id,
];

Journal richJournal() {
  final j = Journal()..partner = false;
  addPeriod(j, DateTime.utc(2026, 7, 20));
  addPeriod(j, DateTime.utc(2026, 8, 10));
  addPeriod(j, DateTime.utc(2026, 9, 4));
  addPeriod(j, DateTime.utc(2026, 10, 8));
  addPeriod(j, DateTime.utc(2026, 11, 15));
  j.entries['2026-12-20'] = {
    'flow': 'heavy',
    'pain': 5,
    'mood': 2,
    'sleepMinutes': 390,
  };
  j.entries['2026-12-21'] = {
    'flow': 'heavy',
    'pain': 4,
    'mood': 1,
    'sleepMinutes': 300,
  };
  j.entries['2026-12-22'] = {'flow': 'medium', 'sleepMinutes': 420};
  j.entries['2026-12-23'] = {'flow': 'light'};
  j.entries['2026-12-24'] = {'pain': 1, 'sleepMinutes': 400};
  final f = j.ferritin;
  f.clots = true;
  f.addReading(
    const FerritinReading(date: '2026-11-20', value: 12.5, hemoglobin: 112),
  );
  f.setCheck('2026-11-21', const SymptomCheck(scores: {'fatigue': 2}));
  f.modes.add('pregnancy');
  f.addSupplement(
    const FerritinSupplement(
      id: 's1',
      drug: 'Iron',
      doseMg: 50,
      schedule: 'daily',
      time: '09:00',
      reminder: false,
      startedOn: '2026-11-01',
    ),
  );
  return j;
}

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

Future<void> revealVisit(WidgetTester t, Finder finder) async {
  await t.scrollUntilVisible(
    finder,
    240,
    scrollable: find.byType(Scrollable).first,
    maxScrolls: 80,
  );
  await t.pumpAndSettle();
}

Future<void> scrollVisitTop(WidgetTester t, Finder target) async {
  await t.dragUntilVisible(
    target,
    find.byKey(const ValueKey('visit-scroll')),
    const Offset(0, 400),
  );
  await t.pumpAndSettle();
}

void main() {
  tearDown(() => english = false);

  group('VisitPrepData', () {
    test('adds trimmed questions and rejects duplicates and bad input', () {
      final p = VisitPrepData();
      expect(p.visitDay, isNull);
      expect(p.json(), {'visitDay': null, 'questions': []});

      final q = p.addQuestion('  Когда проверить ферритин?  ')!;
      expect(q.text, 'Когда проверить ферритин?');
      expect(q.done, isFalse);
      expect(q.source, isNull);
      expect(q.id, startsWith('v'));
      expect(q.json(), {
        'id': q.id,
        'text': 'Когда проверить ферритин?',
        'done': false,
      });

      expect(p.addQuestion('   '), isNull);
      expect(p.addQuestion('когда проверить ферритин?'), isNull);
      expect(p.addQuestion('Вопрос', source: 'bad'), isNull);
      expect(
        p.addQuestion('a' * (VisitPrepData.maxQuestionLength + 1)),
        isNull,
      );
      final longest = p.addQuestion('b' * VisitPrepData.maxQuestionLength)!;
      expect(longest.text.length, VisitPrepData.maxQuestionLength);
      expect(p.addQuestion('Ещё вопрос', id: 'bad id'), isNull);
      expect(p.addQuestion('Ещё вопрос', id: q.id), isNull);
      final explicit = p.addQuestion('Свой вопрос', id: 'custom-1')!;
      expect(explicit.id, 'custom-1');
      expect(p.questions.length, 3);
    });

    test('adds suggestions once and enforces the question limit', () {
      final p = VisitPrepData();
      const s = VisitSuggestion('pain', 'Как облегчить боль?');
      final q = p.addSuggestion(s)!;
      expect(q.source, 'pain');
      expect(q.text, 'Как облегчить боль?');
      expect(p.addSuggestion(s), isNull);
      expect(p.addQuestion('как облегчить боль?'), isNull);

      final limited = VisitPrepData();
      for (var i = 0; i < VisitPrepData.maxQuestions; i++) {
        expect(limited.addQuestion('Вопрос $i'), isNotNull);
      }
      expect(limited.questions.length, VisitPrepData.maxQuestions);
      expect(limited.addQuestion('Лишний вопрос'), isNull);

      final removed = limited.removeQuestion(limited.questions.first.id)!;
      expect(limited.questions.length, VisitPrepData.maxQuestions - 1);
      expect(limited.restoreQuestion(removed.$1, removed.$2), isTrue);
      expect(limited.questions.length, VisitPrepData.maxQuestions);
      expect(limited.restoreQuestion(removed.$1, 0), isFalse);
    });

    test('toggles, removes, restores and clears questions', () {
      final p = VisitPrepData();
      final q = p.addQuestion('Вопрос для врача')!;
      expect(p.toggleQuestion('missing'), isNull);
      expect(p.toggleQuestion(q.id), isTrue);
      expect(q.done, isTrue);
      expect(p.toggleQuestion(q.id), isFalse);
      expect(q.done, isFalse);

      final removed = p.removeQuestion(q.id)!;
      expect(removed.$1.id, q.id);
      expect(removed.$2, 0);
      expect(p.questions, isEmpty);
      expect(p.removeQuestion(q.id), isNull);

      final other = p.addQuestion('Другой вопрос')!;
      expect(p.restoreQuestion(q, 0), isTrue);
      expect(p.questions.map((e) => e.id).toList(), [q.id, other.id]);
      expect(p.restoreQuestion(q, 0), isFalse);

      p.removeQuestion(other.id);
      final conflict = p.addQuestion('Другой вопрос')!;
      expect(p.restoreQuestion(other, 0), isFalse);
      expect(p.questions.map((e) => e.id).toList(), [q.id, conflict.id]);

      p.setVisitDay('2026-12-30');
      p.clear();
      expect(p.questions, isEmpty);
      expect(p.visitDay, isNull);
    });

    test('visit day accepts only valid civil dates', () {
      final p = VisitPrepData();
      expect(p.setVisitDay('2026-12-30'), isTrue);
      expect(p.visitDay, '2026-12-30');
      expect(p.setVisitDay('2026-02-30'), isFalse);
      expect(p.setVisitDay('not-a-date'), isFalse);
      expect(p.visitDay, '2026-12-30');
      p.clearVisitDay();
      expect(p.visitDay, isNull);
    });

    test('json round-trips questions and strict restore validates input', () {
      final p = VisitPrepData();
      p.setVisitDay('2026-12-30');
      final custom = p.addQuestion('Свой вопрос', id: 'q1')!;
      p.toggleQuestion(custom.id);
      final suggested = p.addSuggestion(
        const VisitSuggestion('pain', 'Как облегчить боль?'),
      )!;
      expect(suggested.source, 'pain');

      final copy = VisitPrepData()..restore(jsonDecode(jsonEncode(p.json())));
      expect(copy.visitDay, '2026-12-30');
      expect(copy.questions.length, 2);
      expect(copy.questions.first.json(), p.questions.first.json());
      expect(copy.questions.first.done, isTrue);
      expect(copy.questions.last.source, 'pain');

      expect(() => VisitPrepData().restore(null), returnsNormally);
      expect(VisitPrepData().questions, isEmpty);

      final parsed = VisitQuestion.parse({
        'id': 'q1',
        'text': 'Как облегчить боль?',
        'done': true,
        'source': 'pain',
      });
      expect(parsed.json(), {
        'id': 'q1',
        'text': 'Как облегчить боль?',
        'done': true,
        'source': 'pain',
      });

      final tooMany = [
        for (var i = 0; i < VisitPrepData.maxQuestions + 1; i++)
          {'id': 'q$i', 'text': 'Вопрос $i', 'done': false},
      ];
      final invalid = <Object?>[
        'not-a-map',
        <String, Object?>{},
        {'visitDay': '2026-02-30', 'questions': []},
        {'visitDay': 12, 'questions': []},
        {'visitDay': null, 'questions': 'bad'},
        {'visitDay': null, 'questions': tooMany},
        {
          'visitDay': null,
          'questions': [
            {'id': 'q1', 'text': 'A', 'done': false},
            {'id': 'q1', 'text': 'B', 'done': false},
          ],
        },
        {
          'visitDay': null,
          'questions': [
            {'id': 'q1', 'text': 'A', 'done': false},
            {'id': 'q2', 'text': 'a', 'done': false},
          ],
        },
        {
          'visitDay': null,
          'questions': [
            {'id': 'q1', 'text': 'A', 'done': false, 'source': 'pain'},
            {'id': 'q2', 'text': 'B', 'done': false, 'source': 'pain'},
          ],
        },
        {
          'visitDay': null,
          'questions': [
            {'id': 'bad id', 'text': 'A', 'done': false},
          ],
        },
        {
          'visitDay': null,
          'questions': [
            {'id': 'q1', 'text': ' A', 'done': false},
          ],
        },
        {
          'visitDay': null,
          'questions': [
            {'id': 'q1', 'text': 'A', 'done': false, 'source': 'unknown'},
          ],
        },
        {
          'visitDay': null,
          'questions': [
            {'id': 'q1', 'text': 'A', 'done': 'yes'},
          ],
        },
        {
          'visitDay': null,
          'questions': ['bad'],
        },
      ];
      for (final raw in invalid) {
        expect(
          () => VisitPrepData().restore(raw),
          throwsFormatException,
          reason: '$raw',
        );
      }
    });

    test(
      'failed restore keeps existing state and missing done defaults off',
      () {
        final p = VisitPrepData();
        expect(p.setVisitDay('2026-12-30'), isTrue);
        final kept = p.addQuestion('Остаётся в списке')!;
        p.toggleQuestion(kept.id);
        p.addSuggestion(const VisitSuggestion('pain', 'Как облегчить боль?'));
        final before = jsonEncode(p.json());

        final invalid = <Object?>[
          {'visitDay': '2026-02-30', 'questions': []},
          {
            'visitDay': null,
            'questions': [
              {'id': 'q1', 'text': 'Первый', 'done': false},
              {'id': 'q2', 'text': 'первый', 'done': false},
            ],
          },
          {
            'visitDay': null,
            'questions': [
              {'id': 'q1', 'text': 'A', 'done': false, 'source': 'pain'},
              {'id': 'q2', 'text': 'B', 'done': false, 'source': 'pain'},
            ],
          },
          {
            'visitDay': null,
            'questions': [
              {'id': 'q1', 'text': 'Валидный', 'done': false},
              {'id': 'q2', 'text': ' bad ', 'done': false},
            ],
          },
        ];
        for (final raw in invalid) {
          expect(() => p.restore(raw), throwsFormatException, reason: '$raw');
          expect(jsonEncode(p.json()), before, reason: '$raw');
        }

        expect(
          VisitQuestion.parse({'id': 'q1', 'text': 'Без флага'}).done,
          isFalse,
        );
        p.restore({
          'visitDay': null,
          'questions': [
            {'id': 'q1', 'text': 'Без флага'},
          ],
        });
        expect(p.visitDay, isNull);
        expect(p.questions.single.id, 'q1');
        expect(p.questions.single.done, isFalse);

        p.restore({'visitDay': '2026-01-05', 'questions': []});
        expect(p.visitDay, '2026-01-05');
        expect(p.questions, isEmpty);
      },
    );

    test(
      'restoring a question clamps index and checks id, text and source',
      () {
        final p = VisitPrepData();
        final first = p.addQuestion('Первый')!;
        final second = p.addQuestion('Второй')!;
        final removedFirst = p.removeQuestion(first.id)!;
        expect(p.restoreQuestion(removedFirst.$1, -5), isTrue);
        expect(p.questions.first.id, first.id);

        p.removeQuestion(first.id);
        expect(p.restoreQuestion(first, 999), isTrue);
        expect(p.questions.last.id, first.id);

        final suggestion = p.addSuggestion(
          const VisitSuggestion('pain', 'Исходный вопрос?'),
        )!;
        final removedSuggestion = p.removeQuestion(suggestion.id)!;
        final replacement = p.addSuggestion(
          const VisitSuggestion('pain', 'Другой вопрос?'),
        )!;
        expect(replacement.source, 'pain');
        expect(p.restoreQuestion(removedSuggestion.$1, 0), isFalse);
        expect(p.questions.map((q) => q.id), isNot(contains(suggestion.id)));

        final duplicateText = VisitQuestion(
          id: 'custom-copy',
          text: second.text,
        );
        expect(p.restoreQuestion(duplicateText, 0), isFalse);
      },
    );
  });

  group('VisitBrief', () {
    test('empty journal produces no observations or suggestions', () {
      final j = Journal()..partner = false;
      final b = VisitBrief(j, today);
      expect(b.empty, isTrue);
      expect(b.observations, isEmpty);
      expect(b.suggestions, isEmpty);
      expect(b.completedCycles, 0);
      expect(b.shortestCycle, isNull);
      expect(b.longestCycle, isNull);
      expect(b.medianCycle, isNull);
      expect(b.periods180, 0);
      expect(b.shortestPeriod, isNull);
      expect(b.longestPeriod, isNull);
      expect(b.longPeriods180, 0);
      expect(b.flowDays180, 0);
      expect(b.heavyFlowDays180, 0);
      expect(b.diaryDays90, 0);
      expect(b.painDays90, 0);
      expect(b.lowMoodDays90, 0);
      expect(b.sleepDays90, 0);
      expect(b.shortSleep90, 0);
      expect(b.latestFerritin, isNull);
    });

    test('cycle statistics use completed cycle lengths', () {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 9, 1));
      addPeriod(j, DateTime.utc(2026, 9, 24));
      addPeriod(j, DateTime.utc(2026, 10, 25));
      addPeriod(j, DateTime.utc(2026, 11, 20));
      addPeriod(j, DateTime.utc(2026, 12, 18));
      final b = VisitBrief(j, today);
      expect(b.completedCycles, 4);
      expect(b.shortestCycle, 23);
      expect(b.longestCycle, 31);
      expect(b.medianCycle, 27);
      expect(b.observations.map((o) => o.id).toList(), ['cycle', 'bleeding']);
      expect(observation(b, 'cycle').lines, [
        'Длина завершённых циклов: от 23 до 31 дней (медиана 27, циклов: 4).',
        'Длины циклов немного различаются: разброс 8 дней.',
      ]);
      expect(observation(b, 'bleeding').lines, [
        'Менструаций за 180 дней: 5.',
        'Длительность менструаций: от 5 до 5 дней.',
      ]);
      expect(b.periods180, 5);
      expect(b.shortestPeriod, 5);
      expect(b.longestPeriod, 5);
      expect(b.longPeriods180, 0);
      expect(b.suggestions, isEmpty);
    });

    test('single completed cycle uses the correct day form', () {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 10, 1));
      addPeriod(j, DateTime.utc(2026, 10, 23));
      final b = VisitBrief(j, today);
      expect(b.completedCycles, 1);
      expect(b.shortestCycle, 22);
      expect(b.longestCycle, 22);
      expect(b.medianCycle, 22);
      expect(observation(b, 'cycle').lines, [
        'Длина единственного завершённого цикла: 22 дня.',
      ]);
      expect(b.suggestions, isEmpty);
    });

    test('wide spread and out-of-range cycles add questions', () {
      final j = richJournal();
      final b = VisitBrief(j, today);
      expect(b.completedCycles, 4);
      expect(b.shortestCycle, 21);
      expect(b.longestCycle, 38);
      expect(b.medianCycle, 30);
      expect(observation(b, 'cycle').lines, [
        'Длина завершённых циклов: от 21 до 38 дней (медиана 30, циклов: 4).',
        'Длины циклов заметно различаются: разброс 17 дней.',
        'Циклов длиннее 35 дней: 1 из 4.',
      ]);
      expect(
        suggestion(b, 'cycle-spread').question,
        'Длины циклов различаются на 17 дней (от 21 до 38). С чем это может '
        'быть связано и нужно ли обследование?',
      );
      expect(
        suggestion(b, 'cycle-range').question,
        'Есть циклы короче 21 или длиннее 35 дней (от 21 до 38). Нужно ли в '
        'этом разбираться?',
      );
      expect(
        b.suggestions.every((s) => visitSuggestionIds.contains(s.id)),
        isTrue,
      );
    });

    test('cycle spread and range boundaries only add expected questions', () {
      final noticeable = Journal()..partner = false;
      addPeriod(noticeable, DateTime.utc(2026, 9, 1));
      addPeriod(noticeable, DateTime.utc(2026, 9, 26));
      addPeriod(noticeable, DateTime.utc(2026, 10, 24));
      addPeriod(noticeable, DateTime.utc(2026, 11, 28));
      final a = VisitBrief(noticeable, today);
      expect(a.completedCycles, 3);
      expect(a.shortestCycle, 25);
      expect(a.longestCycle, 35);
      expect(a.medianCycle, 28);
      expect(observation(a, 'cycle').lines, [
        'Длина завершённых циклов: от 25 до 35 дней (медиана 28, циклов: 3).',
        'Длины циклов заметно различаются: разброс 10 дней.',
      ]);
      expect(suggestionIds(a), ['cycle-spread']);

      final slight = Journal()..partner = false;
      addPeriod(slight, DateTime.utc(2026, 9, 1));
      addPeriod(slight, DateTime.utc(2026, 9, 26));
      addPeriod(slight, DateTime.utc(2026, 10, 24));
      addPeriod(slight, DateTime.utc(2026, 11, 27));
      final b = VisitBrief(slight, today);
      expect(b.completedCycles, 3);
      expect(b.longestCycle, 34);
      expect(observation(b, 'cycle').lines, [
        'Длина завершённых циклов: от 25 до 34 дней (медиана 28, циклов: 3).',
        'Длины циклов немного различаются: разброс 9 дней.',
      ]);
      expect(b.suggestions, isEmpty);

      final edges = Journal()..partner = false;
      addPeriod(edges, DateTime.utc(2026, 8, 1));
      addPeriod(edges, DateTime.utc(2026, 8, 21));
      addPeriod(edges, DateTime.utc(2026, 9, 11));
      addPeriod(edges, DateTime.utc(2026, 10, 16));
      addPeriod(edges, DateTime.utc(2026, 11, 21));
      final c = VisitBrief(edges, today);
      expect(c.completedCycles, 4);
      expect(c.shortestCycle, 20);
      expect(c.longestCycle, 36);
      expect(c.medianCycle, 28);
      expect(observation(c, 'cycle').lines, [
        'Длина завершённых циклов: от 20 до 36 дней (медиана 28, циклов: 4).',
        'Длины циклов заметно различаются: разброс 16 дней.',
        'Циклов короче 21 дня: 1 из 4.',
        'Циклов длиннее 35 дней: 1 из 4.',
      ]);
      expect(suggestionIds(c), ['cycle-spread', 'cycle-range']);
    });

    test('periods, flow marks and bleeding signs use 180-day window', () {
      final j = Journal()..partner = false;
      addPeriod(j, DateTime.utc(2026, 10, 1), days: 8);
      addPeriod(j, DateTime.utc(2026, 11, 5));
      addPeriod(j, DateTime.utc(2026, 12, 3));
      j.entries['2026-10-02'] = {'flow': 'heavy'};
      j.entries['2026-10-03'] = {'flow': 'heavy'};
      j.entries['2026-10-04'] = {'flow': 'medium'};
      j.entries['2026-07-02'] = {'flow': 'light'};
      j.entries['2026-07-01'] = {'flow': 'spot'};
      j.entries['2026-12-29'] = {'flow': 'heavy'};
      j.entries['2026-11-10'] = {'flow': 'weird'};
      j.ferritin.clots = true;

      final b = VisitBrief(j, today);
      expect(b.completedCycles, 2);
      expect(b.shortestCycle, 28);
      expect(b.longestCycle, 35);
      expect(b.periods180, 3);
      expect(b.shortestPeriod, 5);
      expect(b.longestPeriod, 8);
      expect(b.longPeriods180, 1);
      expect(b.flowDays180, 4);
      expect(b.heavyFlowDays180, 2);
      expect(observation(b, 'bleeding').lines, [
        'Менструаций за 180 дней: 3.',
        'Длительность менструаций: от 5 до 8 дней.',
        'Менструаций длиннее 7 дней: 1 из 3.',
        'Дней с обильными выделениями: 2 из 4 дней с отметкой об обильности '
            '(за 180 дней).',
        'Отмечены сгустки при менструации.',
      ]);
      expect(suggestionIds(b), [
        'long-periods',
        'heavy-flow',
        'bleeding-signs',
      ]);
      expect(
        suggestion(b, 'long-periods').question,
        'Менструации длиннее 7 дней: 1 из 3 за 180 дней. Нужно ли проверять '
        'причину?',
      );
      expect(
        suggestion(b, 'heavy-flow').question,
        'Обильные выделения отмечены в 2 днях из 4 дней за 180 дней. Как это '
        'оценивать и нужно ли обследование?',
      );
      expect(
        suggestion(b, 'bleeding-signs').question,
        'При менструации отмечаю сгустки. С чем это может быть связано?',
      );
    });

    test('light flow and both bleeding signs use specific wording', () {
      final only = Journal()..partner = false;
      only.entries['2026-12-28'] = {'flow': 'light'};
      only.ferritin.frequentChange = true;
      final a = VisitBrief(only, today);
      expect(observation(a, 'bleeding').lines, [
        'Обильных выделений не отмечено (дней с отметкой об обильности: 1, за '
            '180 дней).',
        'Отмечена смена средства чаще чем раз в 2 часа.',
      ]);
      expect(suggestionIds(a), ['bleeding-signs']);
      expect(
        suggestion(a, 'bleeding-signs').question,
        'При менструации отмечаю очень частую смену средств. С чем это может '
        'быть связано?',
      );

      final both = Journal()..partner = false;
      both.ferritin
        ..clots = true
        ..frequentChange = true;
      final b = VisitBrief(both, today);
      expect(
        suggestion(b, 'bleeding-signs').question,
        'При менструации отмечаю сгустки и очень частую смену средств. С чем '
        'это может быть связано?',
      );
    });

    test(
      'diary thresholds wait for minimum days and ignore invalid values',
      () {
        final below = Journal()..partner = false;
        below.entries['2026-12-28'] = {'mood': 2, 'sleepMinutes': 419};
        below.entries['2026-12-27'] = {'mood': 5, 'sleepMinutes': 400};
        below.entries['2026-12-26'] = {'mood': 5, 'sleepMinutes': 420};
        final a = VisitBrief(below, today);
        expect(a.diaryDays90, 3);
        expect(a.lowMoodDays90, 1);
        expect(a.sleepDays90, 3);
        expect(a.shortSleep90, 2);
        expect(observation(a, 'diary').lines, [
          'Дней с записями в дневнике за 90 дней: 3.',
          'Сильная боль (4 и выше) не отмечена.',
          'Низкое настроение (2 и ниже): 1 из 3 дней.',
          'Сон указан в 3 из 3 дней; короче 7 часов: 2.',
        ]);
        expect(a.suggestions, isEmpty);

        final j = Journal()..partner = false;
        j.entries['2026-12-28'] = {'pain': 3.9, 'mood': 2.1, 'sleepMinutes': 0};
        j.entries['2026-12-27'] = {
          'pain': 4.0,
          'mood': 2.0,
          'sleepMinutes': 1440,
        };
        j.entries['2026-12-26'] = {
          'pain': '4',
          'mood': '1',
          'sleepMinutes': '400',
        };
        j.entries['2026-12-25'] = {'pain': 4.5, 'mood': 2, 'sleepMinutes': -1};
        j.entries['2026-12-24'] = {'pain': 5, 'mood': 1, 'sleepMinutes': 419.9};
        j.entries['2026-12-23'] = {
          'pain': null,
          'mood': null,
          'sleepMinutes': 1441,
        };
        final b = VisitBrief(j, today);
        expect(b.diaryDays90, 6);
        expect(b.painDays90, 3);
        expect(b.lowMoodDays90, 3);
        expect(b.sleepDays90, 3);
        expect(b.shortSleep90, 2);
        expect(observation(b, 'diary').lines, [
          'Дней с записями в дневнике за 90 дней: 6.',
          'Сильная боль (4 и выше): 3 из 6 дней.',
          'Низкое настроение (2 и ниже): 3 из 6 дней.',
          'Сон указан в 3 из 6 дней; короче 7 часов: 2.',
        ]);
        expect(suggestionIds(b), ['pain', 'low-mood']);
        expect(
          suggestion(b, 'pain').question,
          'За последние 90 дней сильная боль отмечена в 3 днях из 6 дней. Как '
          'безопасно её облегчать и нужно ли обследование?',
        );
      },
    );

    test('diary symptoms and sleep use 90-day window and thresholds', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-28'] = {'pain': 4, 'mood': 2, 'sleepMinutes': 419};
      j.entries['2026-12-27'] = {'pain': 3, 'mood': 3, 'sleepMinutes': 420};
      j.entries['2026-12-26'] = {'pain': 5, 'mood': 1, 'sleepMinutes': 0};
      j.entries['2026-12-25'] = {'mood': 2, 'sleepMinutes': 1441};
      j.entries['2026-09-30'] = {'pain': 4, 'mood': 2, 'sleepMinutes': 400};
      j.entries['2026-09-29'] = {'pain': 5, 'mood': 1, 'sleepMinutes': 100};
      j.entries['2026-12-29'] = {'pain': 5, 'mood': 1};
      j.entries['not-a-day'] = {'pain': 5};

      final b = VisitBrief(j, today);
      expect(b.diaryDays90, 5);
      expect(b.painDays90, 3);
      expect(b.lowMoodDays90, 4);
      expect(b.sleepDays90, 4);
      expect(b.shortSleep90, 3);
      expect(observation(b, 'diary').lines, [
        'Дней с записями в дневнике за 90 дней: 5.',
        'Сильная боль (4 и выше): 3 из 5 дней.',
        'Низкое настроение (2 и ниже): 4 из 5 дней.',
        'Сон указан в 4 из 5 дней; короче 7 часов: 3.',
      ]);
      expect(suggestionIds(b), ['pain', 'low-mood', 'sleep-short']);
      expect(
        suggestion(b, 'pain').question,
        'За последние 90 дней сильная боль отмечена в 3 днях из 5 дней. Как '
        'безопасно её облегчать и нужно ли обследование?',
      );
      expect(
        suggestion(b, 'low-mood').question,
        'За последние 90 дней низкое настроение отмечено в 4 днях из 5 дней. '
        'Может ли это быть связано с циклом?',
      );
      expect(
        suggestion(b, 'sleep-short').question,
        'Сон короче 7 часов в 3 днях из 4 дней за 90 дней. Может ли это влиять '
        'на самочувствие?',
      );
    });

    test('diary thresholds below limits add no symptom questions', () {
      final j = Journal()..partner = false;
      j.entries['2026-12-28'] = {'pain': 3, 'mood': 3, 'sleepMinutes': 420};
      final b = VisitBrief(j, today);
      expect(observation(b, 'diary').lines, [
        'Дней с записями в дневнике за 90 дней: 1.',
        'Сильная боль (4 и выше) не отмечена.',
        'Низкое настроение (2 и ниже) не отмечено.',
        'Сон указан в 1 из 1 дня; короче 7 часов: 0.',
      ]);
      expect(b.suggestions, isEmpty);
    });

    test('normal ferritin reading has no flags or follow-up date', () {
      final j = Journal()..partner = false;
      j.ferritin.addReading(
        const FerritinReading(date: '2026-11-20', value: 40, hemoglobin: 130),
      );
      final b = VisitBrief(j, today);
      expect(b.latestFerritin, 40);
      expect(observation(b, 'ferritin').lines, [
        'Ферритин: 40 нг/мл, дата анализа: 20.11.2026.',
        'Гемоглобин: 130 г/л, дата анализа: 20.11.2026.',
      ]);
      expect(suggestionIds(b), ['ferritin-followup']);
      expect(
        suggestion(b, 'ferritin-followup').question,
        'Когда лучше проверить ферритин и гемоглобин повторно?',
      );
    });

    test('ferritin readings, hemoglobin, flags and supplements are summarised', () {
      final j = Journal()..partner = false;
      j.ferritin.addReading(
        const FerritinReading(date: '2026-10-01', value: 40, hemoglobin: 105),
      );
      j.ferritin.addReading(
        const FerritinReading(date: '2026-11-20', value: 41),
      );
      final b = VisitBrief(j, today);
      expect(b.latestFerritin, 41);
      expect(observation(b, 'ferritin').lines, [
        'Ферритин: 41 нг/мл, дата анализа: 20.11.2026.',
        'Гемоглобин: 105 г/л, дата анализа: 01.10.2026.',
        'Есть поводы обсудить с врачом:',
        'Гемоглобин ниже 120 г/л',
      ]);
      expect(suggestionIds(b), ['ferritin-followup', 'ferritin-flags']);
      expect(
        suggestion(b, 'ferritin-followup').question,
        'Когда лучше проверить ферритин и гемоглобин повторно?',
      );

      final only = Journal()..partner = false;
      only.ferritin.addSupplement(
        const FerritinSupplement(
          id: 's1',
          drug: 'Iron',
          doseMg: 50,
          schedule: 'daily',
          time: '09:00',
          reminder: false,
          startedOn: '2026-11-01',
        ),
      );
      final a = VisitBrief(only, today);
      expect(a.latestFerritin, isNull);
      expect(observation(a, 'ferritin').lines, [
        'Добавок железа: 1.',
        'Расчётная дата контрольного анализа: 10.01.2027.',
      ]);
      expect(suggestionIds(a), ['ferritin-followup']);
      expect(
        suggestion(a, 'ferritin-followup').question,
        'Принимаю добавки железа. Когда лучше проверить ферритин и гемоглобин '
        'повторно?',
      );
    });

    test(
      'rich journal combines cycle, period, diary and ferritin observations',
      () {
        final b = VisitBrief(richJournal(), today);
        expect(b.empty, isFalse);
        expect(b.observations.map((o) => o.id).toList(), [
          'cycle',
          'bleeding',
          'diary',
          'ferritin',
        ]);
        expect(b.observations.map((o) => o.title).toList(), [
          'Цикл',
          'Менструация',
          'Дневник',
          'Ферритин',
        ]);
        expect(observation(b, 'bleeding').lines, [
          'Менструаций за 180 дней: 5.',
          'Длительность менструаций: от 5 до 5 дней.',
          'Дней с обильными выделениями: 2 из 4 дней с отметкой об обильности '
              '(за 180 дней).',
          'Отмечены сгустки при менструации.',
        ]);
        expect(observation(b, 'diary').lines, [
          'Дней с записями в дневнике за 90 дней: 5.',
          'Сильная боль (4 и выше): 2 из 5 дней.',
          'Низкое настроение (2 и ниже): 2 из 5 дней.',
          'Сон указан в 4 из 5 дней; короче 7 часов: 3.',
        ]);
        expect(observation(b, 'ferritin').lines, [
          'Ферритин: 12,5 нг/мл, дата анализа: 20.11.2026.',
          'Гемоглобин: 112 г/л, дата анализа: 20.11.2026.',
          'Есть поводы обсудить с врачом:',
          'Ферритин ниже 15 нг/мл при симптомах',
          'Гемоглобин ниже 120 г/л',
          'Беременность или планирование — контроль по назначению врача',
          'Добавок железа: 1.',
          'Расчётная дата контрольного анализа: 10.01.2027.',
        ]);
        expect(
          b.suggestions.every((s) => visitSuggestionIds.contains(s.id)),
          isTrue,
        );
      },
    );
  });

  group('buildVisitSummary', () {
    test(
      'lists date, observations and questions without translating user text',
      () {
        final j = Journal()..partner = false;
        j.entries['2026-12-28'] = {'pain': 5, 'mood': 1, 'sleepMinutes': 400};
        final brief = VisitBrief(j, today);
        expect(observation(brief, 'diary').lines, [
          'Дней с записями в дневнике за 90 дней: 1.',
          'Сильная боль (4 и выше): 1 из 1 дня.',
          'Низкое настроение (2 и ниже): 1 из 1 дня.',
          'Сон указан в 1 из 1 дня; короче 7 часов: 1.',
        ]);
        final painText = suggestion(brief, 'pain').question;
        expect(
          painText,
          'За последние 90 дней сильная боль отмечена в 1 дне из 1 дня. Как '
          'безопасно её облегчать и нужно ли обследование?',
        );

        final prep = VisitPrepData();
        expect(prep.setVisitDay('2026-12-30'), isTrue);
        final custom = prep.addQuestion('Что скажете о сне?')!;
        prep.toggleQuestion(custom.id);
        prep.addSuggestion(suggestion(brief, 'pain'));

        final calls = <String>[];
        String translate(String s) {
          calls.add(s);
          return 'T:$s';
        }

        final summary = buildVisitSummary(brief, prep, translate);
        expect(summary.split('\n'), [
          'T:Сводка для визита к врачу',
          'T:Дата визита: 30.12.2026',
          '',
          'T:Наблюдения по записям:',
          '• T:Дневник',
          '  T:Дней с записями в дневнике за 90 дней: 1.',
          '  T:Сильная боль (4 и выше): 1 из 1 дня.',
          '  T:Низкое настроение (2 и ниже): 1 из 1 дня.',
          '  T:Сон указан в 1 из 1 дня; короче 7 часов: 1.',
          '',
          'T:Вопросы врачу:',
          '• [x] Что скажете о сне?',
          '• [ ] T:$painText',
          '',
          'T:Это заметки из приложения NearHer, не диагноз и не медицинское '
              'заключение.',
        ]);
        expect(calls, isNot(contains('Что скажете о сне?')));
      },
    );

    test('empty brief keeps title and disclaimer only', () {
      final j = Journal()..partner = false;
      final text = buildVisitSummary(
        VisitBrief(j, today),
        VisitPrepData(),
        (s) => s,
      );
      expect(text.split('\n'), [
        'Сводка для визита к врачу',
        '',
        'Это заметки из приложения NearHer, не диагноз и не медицинское '
            'заключение.',
      ]);
    });

    test('questions-only summary skips observations and keeps visit date', () {
      final j = Journal()..partner = false;
      final prep = VisitPrepData();
      expect(prep.setVisitDay('2026-12-30'), isTrue);
      final q = prep.addQuestion('Что скажете о сне?')!;
      prep.toggleQuestion(q.id);
      final text = buildVisitSummary(VisitBrief(j, today), prep, (s) => s);
      expect(text.split('\n'), [
        'Сводка для визита к врачу',
        'Дата визита: 30.12.2026',
        '',
        'Вопросы врачу:',
        '• [x] Что скажете о сне?',
        '',
        'Это заметки из приложения NearHer, не диагноз и не медицинское '
            'заключение.',
      ]);
    });

    test('english day counts use natural singular and plural forms', () {
      english = true;
      final one = Journal()..partner = false;
      one.entries['2026-12-28'] = {'pain': 5, 'mood': 1, 'sleepMinutes': 400};
      final single = VisitBrief(one, today);
      expect(observation(single, 'diary').lines.map(tr).toList(), [
        'Days with diary entries in the last 90 days: 1.',
        'Severe pain (4 or higher): 1 of 1 day.',
        'Low mood (2 or lower): 1 of 1 day.',
        'Sleep was entered on 1 of 1 day; under 7 hours: 1.',
      ]);
      expect(
        tr(suggestion(single, 'pain').question),
        'Severe pain was noted over the last 90 days on 1 day of 1 day. How can '
        'it be safely relieved, and is an examination needed?',
      );

      final many = Journal()..partner = false;
      addPeriod(many, DateTime.utc(2026, 10, 1));
      addPeriod(many, DateTime.utc(2026, 10, 22));
      for (var i = 0; i < 21; i++) {
        final day = DateTime.utc(2026, 12, 8).add(Duration(days: i));
        many.entries[iso(day)] = {
          'flow': 'heavy',
          'pain': 5,
          'mood': 2,
          'sleepMinutes': 400,
        };
      }
      final brief = VisitBrief(many, today);
      expect(brief.completedCycles, 1);
      expect(brief.shortestCycle, 21);
      expect(brief.diaryDays90, 21);
      expect(
        tr(observation(brief, 'cycle').lines.single),
        'Length of the only completed cycle: 21 days.',
      );
      expect(
        tr(observation(brief, 'bleeding').lines[2]),
        'Heavy flow days: 21 of 21 days marked as heavy (over 180 days).',
      );
      expect(observation(brief, 'diary').lines.map(tr).toList(), [
        'Days with diary entries in the last 90 days: 21.',
        'Severe pain (4 or higher): 21 of 21 days.',
        'Low mood (2 or lower): 21 of 21 days.',
        'Sleep was entered on 21 of 21 days; under 7 hours: 21.',
      ]);
      expect(
        tr(suggestion(brief, 'heavy-flow').question),
        'Heavy flow was noted on 21 days of 21 days over 180 days. How should '
        'this be assessed, and is an examination needed?',
      );
      expect(
        tr(suggestion(brief, 'pain').question),
        'Severe pain was noted over the last 90 days on 21 days of 21 days. How '
        'can it be safely relieved, and is an examination needed?',
      );
      expect(
        tr(suggestion(brief, 'low-mood').question),
        'Low mood was noted over the last 90 days on 21 days of 21 days. Could '
        'this be related to the cycle?',
      );
      expect(
        tr(suggestion(brief, 'sleep-short').question),
        'Sleep under 7 hours was noted on 21 days of 21 days over 90 days. '
        'Could this affect how you feel?',
      );
    });

    test(
      'english summary translates generated text and keeps custom question',
      () {
        english = true;
        final j = richJournal();
        final brief = VisitBrief(j, today);
        final prep = VisitPrepData();
        expect(prep.setVisitDay('2026-12-30'), isTrue);
        prep.addQuestion('Should I check vitamin D?');
        prep.addSuggestion(suggestion(brief, 'pain'));

        final text = buildVisitSummary(brief, prep, tr);
        expect(RegExp('[А-Яа-яЁё]').hasMatch(text), isFalse, reason: text);
        expect(text, contains("Summary for a doctor's visit"));
        expect(text, contains('Visit date: 30.12.2026'));
        expect(text, contains('Observations from your records:'));
        expect(text, contains('• Cycle'));
        expect(text, contains('• Diary'));
        expect(text, contains('Severe pain (4 or higher): 2 of 5 days.'));
        expect(text, contains('• [ ] Should I check vitamin D?'));
        expect(
          text,
          contains(
            'Severe pain was noted over the last 90 days on 2 days of 5 days. '
            'How can it be safely relieved, and is an examination needed?',
          ),
        );
        expect(text, contains('not a diagnosis or medical opinion'));
      },
    );
  });

  group('visit prep persistence and data centre', () {
    test('journal round-trips visit prep and accepts older backups', () {
      final j = Journal()..partner = false;
      final q = j.visitPrep.addQuestion('Можно ли проверить витамин D?')!;
      j.visitPrep.addQuestion('Вопрос из подсказки', source: 'pain');
      j.visitPrep.toggleQuestion(q.id);
      j.visitPrep.setVisitDay('2026-12-30');

      final restored = Journal.read(jsonEncode(j.json()));
      expect(restored.json(), j.json());
      expect(restored.visitPrep.visitDay, '2026-12-30');
      expect(restored.visitPrep.questions.map((e) => e.text).toList(), [
        'Можно ли проверить витамин D?',
        'Вопрос из подсказки',
      ]);
      expect(restored.visitPrep.questions.first.done, isTrue);
      expect(restored.visitPrep.questions.last.source, 'pain');

      final old = j.json()..remove('visitPrep');
      final oldRestored = Journal.read(jsonEncode(old));
      expect(oldRestored.visitPrep.visitDay, isNull);
      expect(oldRestored.visitPrep.questions, isEmpty);

      final broken = j.json()
        ..['visitPrep'] = {'visitDay': '2026-02-30', 'questions': []};
      expect(() => Journal.read(jsonEncode(broken)), throwsFormatException);
      final lenient = Journal.read(jsonEncode(broken), lenient: true);
      expect(lenient.visitPrep.visitDay, isNull);
      expect(lenient.visitPrep.questions, isEmpty);
    });

    test('sealed backup keeps visit day and questions', () async {
      final j = Journal()..partner = false;
      expect(j.visitPrep.setVisitDay('2026-12-30'), isTrue);
      final custom = j.visitPrep.addQuestion('Можно ли проверить витамин D?')!;
      j.visitPrep.toggleQuestion(custom.id);
      j.visitPrep.addSuggestion(
        const VisitSuggestion('pain', 'Как облегчить боль?'),
      );

      final code = await backupCode();
      final sealed = await sealJournal(j, code);
      final restored = await unsealJournal(sealed, code);
      expect(restored.visitPrep.json(), j.visitPrep.json());
      expect(restored.visitPrep.visitDay, '2026-12-30');
      expect(restored.visitPrep.questions.first.done, isTrue);
      expect(restored.visitPrep.questions.last.source, 'pain');
    });

    test('data centre counts, previews, deletes and restores visit prep', () {
      final j = Journal()..partner = false;
      expect(dataKindCount(j, DataKind.visit, const DataPeriod()), 0);
      final first = j.visitPrep.addQuestion('Вопрос 1')!;
      j.visitPrep.addQuestion('Вопрос 2');
      expect(j.visitPrep.setVisitDay('2026-12-20'), isTrue);

      expect(dataKindCount(j, DataKind.visit, const DataPeriod()), 3);
      expect(dataKindCount(j, DataKind.visit, december), 3);
      expect(dataKindCount(j, DataKind.visit, november), 0);
      final preview = previewData(j, {DataKind.visit}, december);
      expect(preview.items.single.kind, DataKind.visit);
      expect(preview.items.single.count, 3);

      expect(deleteData(j, {DataKind.visit}, november), 0);
      expect(j.visitPrep.questions.length, 2);
      expect(j.visitPrep.visitDay, '2026-12-20');

      final undoRange = DataUndo.capture(j, {DataKind.visit});
      expect(deleteData(j, {DataKind.visit}, december), 3);
      expect(j.visitPrep.questions, isEmpty);
      expect(j.visitPrep.visitDay, isNull);
      expect(
        previewData(j, {DataKind.visit}, const DataPeriod()).empty,
        isTrue,
      );
      undoRange.restore(j);
      expect(j.visitPrep.visitDay, '2026-12-20');
      expect(j.visitPrep.questions.map((e) => e.text).toList(), [
        'Вопрос 1',
        'Вопрос 2',
      ]);
      expect(j.visitPrep.questions.first.id, first.id);

      final undoAll = DataUndo.capture(j, {DataKind.visit});
      expect(deleteData(j, {DataKind.visit}, const DataPeriod()), 3);
      expect(j.visitPrep.questions, isEmpty);
      expect(j.visitPrep.visitDay, isNull);
      undoAll.restore(j);
      expect(j.visitPrep.visitDay, '2026-12-20');
      expect(j.visitPrep.questions.length, 2);

      j.visitPrep.clearVisitDay();
      expect(dataKindCount(j, DataKind.visit, const DataPeriod()), 2);
      expect(dataKindCount(j, DataKind.visit, november), 0);
      expect(dataKindLabels[DataKind.visit], 'Визит к врачу');
      expect(
        dataKindHints[DataKind.visit],
        'Дата визита, вопросы и история приёмов',
      );
    });
  });

  group('VisitPrepPage', () {
    testWidgets('empty journal shows empty state and opens the diary', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(find.text('Визит к врачу'), findsOneWidget);
      expect(find.text('Подготовка к приёму'), findsOneWidget);
      expect(find.text('Пока мало данных для заметок'), findsOneWidget);
      expect(find.byKey(const ValueKey('visit-fill')), findsOneWidget);
      expect(find.byKey(const ValueKey('visit-share')), findsNothing);
      expect(find.byKey(const ValueKey('visit-copy')), findsNothing);
      expect(find.byKey(const ValueKey('visit-date')), findsOneWidget);
      expect(t.takeException(), isNull);

      await t.tap(find.byKey(const ValueKey('visit-fill')));
      await t.pumpAndSettle();
      expect(find.byType(EntryPage), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('rich journal displays observations and suggestions', (
      t,
    ) async {
      final j = richJournal();
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(find.text('Поделиться сводкой'), findsOneWidget);
      expect(find.text('Скопировать текст'), findsOneWidget);
      await reveal(t, find.text('Цикл'));
      expect(
        find.text(
          'Длина завершённых циклов: от 21 до 38 дней (медиана 30, циклов: 4).',
        ),
        findsOneWidget,
      );
      await reveal(t, find.text('Менструация'));
      await reveal(t, find.text('Дневник'));
      await reveal(t, find.text('Ферритин'));
      const disclaimer =
          'Заметки собраны по вашим записям на этом устройстве. Они не '
          'являются диагнозом или медицинским заключением и не заменяют '
          'консультацию врача.';
      await reveal(t, find.text(disclaimer));
      expect(find.text(disclaimer), findsOneWidget);
      await reveal(t, find.text('Что спросить у врача'));
      await reveal(t, find.byKey(const ValueKey('visit-suggest-cycle-spread')));
      expect(
        find.byKey(const ValueKey('visit-suggest-cycle-spread')),
        findsOneWidget,
      );
      await reveal(
        t,
        find.byKey(const ValueKey('visit-suggest-ferritin-flags')),
      );
      expect(
        find.byKey(const ValueKey('visit-suggest-ferritin-flags')),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'adds suggestion, toggles, adds custom, deletes, undoes and copies',
      (t) async {
        String? copied;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (
              MethodCall call,
            ) async {
              if (call.method == 'Clipboard.setData') {
                copied = (call.arguments as Map)['text'] as String?;
              }
              return null;
            });
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance
              .defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        final j = Journal()..partner = false;
        j.entries['2026-12-28'] = {'pain': 5, 'mood': 1, 'sleepMinutes': 400};
        await t.pumpWidget(
          MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
        );
        await t.pumpAndSettle();

        final suggestPain = find.byKey(const ValueKey('visit-suggest-pain'));
        await reveal(t, suggestPain);
        await t.tap(suggestPain);
        await t.pumpAndSettle();
        expect(j.visitPrep.questions.length, 1);
        expect(j.visitPrep.questions.single.source, 'pain');
        expect(find.text('Уже в списке вопросов'), findsOneWidget);
        await scrollVisitTop(t, find.byKey(const ValueKey('visit-notice')));
        expect(find.text('Вопрос добавлен в список.'), findsOneWidget);

        final q1 = j.visitPrep.questions.single;
        final tile1 = find.byKey(ValueKey('visit-question-${q1.id}'));
        await reveal(t, tile1);
        expect(find.text('Обсуждено 0 из 1.'), findsOneWidget);
        await t.tap(tile1);
        await t.pumpAndSettle();
        expect(q1.done, isTrue);
        expect(find.text('Обсуждено 1 из 1.'), findsOneWidget);
        await scrollVisitTop(t, find.byKey(const ValueKey('visit-notice')));
        expect(find.text('Вопрос отмечен как обсуждённый.'), findsOneWidget);
        await reveal(t, tile1);
        await t.tap(tile1);
        await t.pumpAndSettle();
        expect(q1.done, isFalse);
        expect(find.text('Обсуждено 0 из 1.'), findsOneWidget);

        final addButton = find.byKey(const ValueKey('visit-add-custom'));
        await reveal(t, addButton);
        await t.tap(addButton);
        await t.pumpAndSettle();
        expect(find.text('Свой вопрос'), findsOneWidget);
        final field = find.byKey(const ValueKey('visit-question-field'));
        final save = find.byKey(const ValueKey('visit-question-save'));
        final cancel = find.byKey(const ValueKey('visit-question-cancel'));

        await t.tap(save);
        await t.pumpAndSettle();
        expect(find.text('Введите вопрос'), findsOneWidget);

        await t.enterText(
          field,
          suggestion(VisitBrief(j, today), 'pain').question,
        );
        await t.pumpAndSettle();
        await t.tap(save);
        await t.pumpAndSettle();
        expect(find.text('Такой вопрос уже есть в списке.'), findsOneWidget);
        expect(j.visitPrep.questions.length, 1);

        await t.enterText(field, 'Можно ли проверить витамин D?');
        await t.pumpAndSettle();
        await t.tap(save);
        await t.pumpAndSettle();
        expect(find.text('Свой вопрос'), findsNothing);
        expect(j.visitPrep.questions.length, 2);
        final q2 = j.visitPrep.questions.last;
        expect(q2.source, isNull);
        expect(q2.text, 'Можно ли проверить витамин D?');
        await scrollVisitTop(t, find.byKey(const ValueKey('visit-notice')));
        expect(find.text('Вопрос добавлен в список.'), findsOneWidget);

        await reveal(t, addButton);
        await t.tap(addButton);
        await t.pumpAndSettle();
        await t.enterText(field, 'Не сохранять');
        await t.pumpAndSettle();
        await t.tap(cancel);
        await t.pumpAndSettle();
        expect(find.text('Свой вопрос'), findsNothing);
        expect(j.visitPrep.questions.length, 2);

        await reveal(t, tile1);
        await t.tap(tile1);
        await t.pumpAndSettle();
        expect(q1.done, isTrue);

        final copy = find.byKey(const ValueKey('visit-copy'));
        await scrollVisitTop(t, copy);
        await t.tap(copy);
        await t.pumpAndSettle();
        expect(copied, isNotNull);
        expect(copied, contains('Сводка для визита к врачу'));
        expect(
          copied,
          contains(
            '• [x] ${suggestion(VisitBrief(j, today), 'pain').question}',
          ),
        );
        expect(copied, contains('• [ ] Можно ли проверить витамин D?'));
        expect(copied, contains('• Дневник'));
        await scrollVisitTop(t, find.byKey(const ValueKey('visit-notice')));
        expect(find.text('Сводка скопирована'), findsOneWidget);

        final delete2 = find.byKey(ValueKey('visit-delete-${q2.id}'));
        await reveal(t, delete2);
        await t.tap(delete2);
        await t.pumpAndSettle();
        expect(j.visitPrep.questions.length, 1);
        expect(find.text('Вопрос удалён'), findsOneWidget);
        await t.tap(find.text('Вернуть'));
        await t.pumpAndSettle();
        expect(j.visitPrep.questions.length, 2);
        expect(j.visitPrep.questions.last.id, q2.id);
        expect(
          j.visitPrep.questions.last.text,
          'Можно ли проверить витамин D?',
        );
        await scrollVisitTop(t, find.byKey(const ValueKey('visit-notice')));
        expect(find.text('Вопрос возвращён.'), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('empty journal still saves questions and offers sharing', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      final add = find.byKey(const ValueKey('visit-add-custom'));
      await reveal(t, add);
      await t.tap(add);
      await t.pumpAndSettle();
      await t.enterText(
        find.byKey(const ValueKey('visit-question-field')),
        'Когда проверить ферритин?',
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('visit-question-save')));
      await t.pumpAndSettle();
      expect(j.visitPrep.questions.length, 1);
      expect(find.byKey(const ValueKey('visit-share')), findsNothing);
      final shareQuestions = find.byKey(
        const ValueKey('visit-share-questions'),
      );
      await reveal(t, shareQuestions);
      expect(shareQuestions, findsOneWidget);
      expect(find.text('Поделиться вопросами'), findsOneWidget);
      expect(find.byKey(const ValueKey('visit-fill')), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('sets and clears the visit date', (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('visit-date')));
      await t.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(j.visitPrep.visitDay, '2026-12-28');
      expect(find.text('Визит: 28.12.2026'), findsOneWidget);
      expect(find.text('Дата визита сохранена'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('visit-date-clear')));
      await t.pumpAndSettle();
      expect(j.visitPrep.visitDay, isNull);
      expect(find.byKey(const ValueKey('visit-date-label')), findsNothing);
      expect(find.text('Дата визита убрана'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'english page translates generated text and keeps custom text',
      (t) async {
        english = true;
        final j = richJournal();
        final brief = VisitBrief(j, today);
        j.visitPrep.setVisitDay('2026-12-30');
        j.visitPrep.addSuggestion(suggestion(brief, 'pain'));
        j.visitPrep.addQuestion('Should I check vitamin D?');
        await t.pumpWidget(
          MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
        );
        await t.pumpAndSettle();
        expect(find.text('Doctor visit'), findsOneWidget);
        expect(find.text('Share summary'), findsOneWidget);
        await reveal(t, find.text('Cycle'));
        expectNoCyrillic(t);
        await reveal(
          t,
          find.byKey(const ValueKey('visit-suggest-cycle-spread')),
        );
        expectNoCyrillic(t);
        await reveal(t, find.text('Should I check vitamin D?'));
        expect(find.text('Should I check vitamin D?'), findsOneWidget);
        await reveal(t, find.byKey(const ValueKey('visit-progress')));
        expectNoCyrillic(t);
        final scroll = find.byKey(const ValueKey('visit-scroll'));
        for (var i = 0; i < 12; i++) {
          await t.drag(scroll, const Offset(0, -400));
          await t.pumpAndSettle();
          expectNoCyrillic(t);
        }
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('analysis tab opens the visit prep tile', (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      await t.tap(find.text('Анализ').last);
      await t.pumpAndSettle();
      final list = find.byKey(const ValueKey((false, 2)));
      expect(list, findsOneWidget);
      final tile = find.byKey(const ValueKey('open-visit-prep'));
      await t.dragUntilVisible(tile, list, const Offset(0, -260));
      await t.pumpAndSettle();
      expect(find.text('Заметки о цикле и вопросы для приёма'), findsOneWidget);
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('visit-scroll')), findsOneWidget);
      expect(find.text('Визит к врачу'), findsOneWidget);
      expect(find.text('Пока мало данных для заметок'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets(
      'fill today only confirms real changes and refreshes the brief',
      (t) async {
        final j = Journal()..partner = false;
        await t.pumpWidget(
          MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
        );
        await t.pumpAndSettle();

        final fill = find.byKey(const ValueKey('visit-fill'));
        expect(fill, findsOneWidget);
        await t.tap(fill);
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsOneWidget);
        await t.tap(find.text('Сохранить запись'));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsNothing);
        expect(j.entries['2026-12-28'], isNull);
        expect(find.text('Пока мало данных для заметок'), findsOneWidget);
        expect(find.byKey(const ValueKey('visit-notice')), findsNothing);
        expect(find.byKey(const ValueKey('visit-share')), findsNothing);

        await t.tap(find.byKey(const ValueKey('visit-fill')));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsOneWidget);
        final pain5 = find.byKey(const ValueKey('pain5'));
        await reveal(t, pain5);
        await t.tap(pain5);
        await t.pumpAndSettle();
        await t.tap(find.text('Сохранить запись'));
        await t.pumpAndSettle();
        expect(find.byType(EntryPage), findsNothing);
        expect(j.entries['2026-12-28'], {'pain': 5});
        expect(find.text('Пока мало данных для заметок'), findsNothing);
        expect(find.byKey(const ValueKey('visit-share')), findsOneWidget);
        expect(find.byKey(const ValueKey('visit-copy')), findsOneWidget);
        expect(find.text('Запись сохранена'), findsOneWidget);
        await reveal(t, find.text('Дневник'));
        expect(
          find.text('Сильная боль (4 и выше): 1 из 1 дня.'),
          findsOneWidget,
        );
        await reveal(t, find.byKey(const ValueKey('visit-suggest-pain')));
        expect(
          find.byKey(const ValueKey('visit-suggest-pain')),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('question limit rejects custom and suggested additions', (
      t,
    ) async {
      final j = richJournal();
      for (var i = 0; i < VisitPrepData.maxQuestions; i++) {
        expect(j.visitPrep.addQuestion('Свой вопрос $i'), isNotNull);
      }
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();

      final add = find.byKey(const ValueKey('visit-add-custom'));
      await reveal(t, add);
      await t.tap(add);
      await t.pumpAndSettle();
      final field = find.byKey(const ValueKey('visit-question-field'));
      await t.enterText(field, 'Новый вопрос');
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('visit-question-save')));
      await t.pumpAndSettle();
      expect(
        find.text('Достигнут лимит: не больше 20 вопросов.'),
        findsOneWidget,
      );
      expect(j.visitPrep.questions.length, VisitPrepData.maxQuestions);
      await t.tap(find.byKey(const ValueKey('visit-question-cancel')));
      await t.pumpAndSettle();
      expect(find.text('Свой вопрос'), findsNothing);

      final suggestPain = find.byKey(const ValueKey('visit-suggest-pain'));
      await scrollVisitTop(t, suggestPain);
      await t.tap(suggestPain);
      await t.pumpAndSettle();
      expect(
        find.text('Вопрос не добавлен: он уже есть или достигнут лимит.'),
        findsOneWidget,
      );
      expect(j.visitPrep.questions.length, VisitPrepData.maxQuestions);
      expect(t.takeException(), isNull);
    });

    testWidgets('copy failure shows an error without a success notice', (
      t,
    ) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (
            MethodCall call,
          ) async {
            if (call.method == 'Clipboard.setData') {
              throw PlatformException(code: 'clipboard', message: 'denied');
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final j = richJournal();
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('visit-copy')));
      await t.pumpAndSettle();
      expect(find.text('Не удалось скопировать сводку.'), findsOneWidget);
      expect(find.text('Сводка скопирована'), findsNothing);
      expect(find.byKey(const ValueKey('visit-notice')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('english empty state dialog delete and undo stay translated', (
      t,
    ) async {
      english = true;
      final j = Journal()..partner = false;
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(find.text('Doctor visit'), findsOneWidget);
      expect(find.text('Not enough data for notes yet'), findsOneWidget);
      expectNoCyrillic(t);

      final add = find.byKey(const ValueKey('visit-add-custom'));
      await reveal(t, add);
      await t.tap(add);
      await t.pumpAndSettle();
      expect(find.text('Your question'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('visit-question-save')));
      await t.pumpAndSettle();
      expect(find.text('Enter a question'), findsOneWidget);
      expectNoCyrillic(t);
      await t.enterText(
        find.byKey(const ValueKey('visit-question-field')),
        'Should I check vitamin D?',
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('visit-question-save')));
      await t.pumpAndSettle();
      expect(j.visitPrep.questions.length, 1);
      expect(find.text('Your question'), findsNothing);
      await scrollVisitTop(t, find.byKey(const ValueKey('visit-notice')));
      expect(find.text('Question added to your list.'), findsOneWidget);
      expectNoCyrillic(t);

      final q = j.visitPrep.questions.single;
      final delete = find.byKey(ValueKey('visit-delete-${q.id}'));
      await reveal(t, delete);
      await t.tap(delete);
      await t.pumpAndSettle();
      expect(j.visitPrep.questions, isEmpty);
      expect(find.text('Question deleted'), findsOneWidget);
      expectNoCyrillic(t);
      await t.tap(find.text('Restore'));
      await t.pumpAndSettle();
      expect(j.visitPrep.questions.length, 1);
      await scrollVisitTop(t, find.byKey(const ValueKey('visit-notice')));
      expect(find.text('Question restored.'), findsOneWidget);
      expectNoCyrillic(t);
      expect(t.takeException(), isNull);
    });

    testWidgets('english share keeps a Russian custom question unchanged', (
      t,
    ) async {
      english = true;
      String? shared;
      const channel = MethodChannel('dev.fluttercommunity.plus/share');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (MethodCall call) async {
            if (call.method == 'share') {
              shared = (call.arguments as Map)['text'] as String?;
              return 'success';
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );

      final j = richJournal();
      j.visitPrep.setVisitDay('2026-12-30');
      j.visitPrep.addQuestion('Сегодня');
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('visit-share')));
      await t.pumpAndSettle();

      expect(shared, isNotNull);
      expect(shared, contains("Summary for a doctor's visit"));
      expect(shared, contains('Visit date: 30.12.2026'));
      expect(shared, contains('Severe pain (4 or higher): 2 of 5 days.'));
      expect(shared, contains('• [ ] Сегодня'));
      expect(shared, isNot(contains('• [ ] Today')));
      expect(t.takeException(), isNull);
    });

    testWidgets('cancelling the date picker keeps the current visit date', (
      t,
    ) async {
      final j = Journal()..partner = false;
      expect(j.visitPrep.setVisitDay('2026-12-30'), isTrue);
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('visit-date')));
      await t.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(j.visitPrep.visitDay, '2026-12-30');
      expect(find.text('Визит: 30.12.2026'), findsOneWidget);
      expect(find.byKey(const ValueKey('visit-notice')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('tap targets stay at least 48dp on a compact 200% screen', (
      t,
    ) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

      final j = richJournal();
      j.visitPrep.setVisitDay('2026-12-30');
      final custom = j.visitPrep.addQuestion('Можно ли проверить витамин D?')!;
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(j, today, (a) => a())),
      );
      await t.pumpAndSettle();

      void checkTarget(Finder finder, String name) {
        expect(finder, findsOneWidget, reason: name);
        final size = t.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(48), reason: '$name width');
        expect(size.height, greaterThanOrEqualTo(48), reason: '$name height');
      }

      await reveal(t, find.byKey(const ValueKey('visit-date')));
      checkTarget(find.byKey(const ValueKey('visit-date')), 'date');
      checkTarget(find.byKey(const ValueKey('visit-date-clear')), 'date clear');
      await reveal(t, find.byKey(const ValueKey('visit-share')));
      checkTarget(find.byKey(const ValueKey('visit-share')), 'share');
      await reveal(t, find.byKey(const ValueKey('visit-copy')));
      checkTarget(find.byKey(const ValueKey('visit-copy')), 'copy');
      checkTarget(find.byKey(const ValueKey('visit-fill')), 'fill');
      await reveal(t, find.byKey(const ValueKey('visit-suggest-pain')));
      checkTarget(find.byKey(const ValueKey('visit-suggest-pain')), 'suggest');
      final tile = find.byKey(ValueKey('visit-question-${custom.id}'));
      await reveal(t, tile);
      checkTarget(tile, 'question');
      final delete = find.byKey(ValueKey('visit-delete-${custom.id}'));
      await reveal(t, delete);
      checkTarget(delete, 'delete');
      final add = find.byKey(const ValueKey('visit-add-custom'));
      await reveal(t, add);
      checkTarget(add, 'add');
      await t.tap(add);
      await t.pumpAndSettle();
      checkTarget(
        find.byKey(const ValueKey('visit-question-cancel')),
        'dialog cancel',
      );
      checkTarget(
        find.byKey(const ValueKey('visit-question-save')),
        'dialog save',
      );
      await t.tap(find.byKey(const ValueKey('visit-question-cancel')));
      await t.pumpAndSettle();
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
      await t.pumpWidget(
        MaterialApp(home: VisitPrepPage(empty, today, (a) => a())),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final emptyScroll = find.byKey(const ValueKey('visit-scroll'));
      for (var i = 0; i < 6; i++) {
        await t.drag(emptyScroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'empty drag $i');
      }

      final j = richJournal();
      final brief = VisitBrief(j, today);
      j.visitPrep.setVisitDay('2026-12-30');
      j.visitPrep.addSuggestion(suggestion(brief, 'pain'));
      j.visitPrep.addQuestion('Можно ли проверить витамин D?');
      await t.pumpWidget(
        MaterialApp(
          key: const ValueKey('compact-full'),
          home: VisitPrepPage(j, today, (a) => a()),
        ),
      );
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      final scroll = find.byKey(const ValueKey('visit-scroll'));
      for (var i = 0; i < 40; i++) {
        await t.drag(scroll, const Offset(0, -420));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'full drag $i');
      }
    });
  });
}
