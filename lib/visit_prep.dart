import 'cycle.dart';
import 'ferritin.dart';
import 'journal.dart';
import 'lang_core.dart' show comma;

/// Stable identifiers of questions suggested by the app. Persisted questions
/// keep the source id so the interface can tell whether a suggestion is already
/// in the user's list.
const visitSuggestionIds = {
  'cycle-spread',
  'cycle-range',
  'long-periods',
  'heavy-flow',
  'bleeding-signs',
  'pain',
  'low-mood',
  'sleep-short',
  'ferritin-followup',
  'ferritin-flags',
};

final _questionIdPattern = RegExp(r'^[A-Za-z0-9_-]{1,48}$');

String _ruDay(String day) {
  final p = day.split('-');
  return '${p[2]}.${p[1]}.${p[0]}';
}

String _number(num value) {
  final d = value.toDouble();
  final text = d == d.roundToDouble()
      ? d.toInt().toString()
      : d.toStringAsFixed(1);
  return comma(text);
}

String _form(int n, String one, String few, String many) {
  final k = n.abs() % 100;
  if (k >= 11 && k <= 14) return many;
  return switch (n.abs() % 10) {
    1 => one,
    2 || 3 || 4 => few,
    _ => many,
  };
}

/// Word after a plain count: 1 день, 2 дня, 5 дней.
String _days(int n) => _form(n, 'день', 'дня', 'дней');

/// Genitive after "из": 1 из 1 дня, 2 из 5 дней, 1 из 21 дня.
String _ofDays(int n) => _form(n, 'дня', 'дней', 'дней');

/// Prepositional after "в": в 1 дне, в 2 днях, в 21 дне.
String _inDays(int n) => _form(n, 'дне', 'днях', 'днях');

class VisitQuestion {
  VisitQuestion({
    required this.id,
    required this.text,
    this.source,
    this.done = false,
  });

  final String id;
  final String text;

  /// Suggestion id for app-generated questions; null for user-written ones.
  final String? source;
  bool done;

  Map<String, dynamic> json() => {
    'id': id,
    'text': text,
    'done': done,
    if (source != null) 'source': source,
  };

  factory VisitQuestion.parse(Object? raw) {
    if (raw is! Map) throw const FormatException('visit question');
    final id = raw['id'];
    final text = raw['text'];
    final done = raw['done'] ?? false;
    final source = raw['source'];
    if (id is! String || !_questionIdPattern.hasMatch(id)) {
      throw const FormatException('visit question id');
    }
    if (text is! String ||
        text.isEmpty ||
        text.length > VisitPrepData.maxQuestionLength ||
        text.trim() != text) {
      throw const FormatException('visit question text');
    }
    if (done is! bool) throw const FormatException('visit question done');
    if (source != null &&
        (source is! String || !visitSuggestionIds.contains(source))) {
      throw const FormatException('visit question source');
    }
    return VisitQuestion(
      id: id,
      text: text,
      source: source as String?,
      done: done,
    );
  }
}

class VisitPrepData {
  static const int maxQuestions = 20;
  static const int maxQuestionLength = 160;

  final List<VisitQuestion> questions = [];
  String? visitDay;

  bool setVisitDay(String day) {
    try {
      date(day);
    } on FormatException {
      return false;
    }
    visitDay = day;
    return true;
  }

  void clearVisitDay() => visitDay = null;

  static int _lastId = 0;

  String _nextId() {
    var n = DateTime.now().microsecondsSinceEpoch;
    if (n <= _lastId) n = _lastId + 1;
    while (questions.any((q) => q.id == 'v$n')) {
      n++;
    }
    _lastId = n;
    return 'v$n';
  }

  bool _conflicts(VisitQuestion q) => questions.any(
    (e) =>
        e.id == q.id ||
        e.text.toLowerCase() == q.text.toLowerCase() ||
        (q.source != null && e.source == q.source),
  );

  VisitQuestion? addQuestion(String text, {String? source, String? id}) {
    final clean = text.trim();
    if (clean.isEmpty ||
        clean.length > maxQuestionLength ||
        questions.length >= maxQuestions) {
      return null;
    }
    if (source != null && !visitSuggestionIds.contains(source)) return null;
    final question = VisitQuestion(
      id: id ?? _nextId(),
      text: clean,
      source: source,
    );
    if (!_questionIdPattern.hasMatch(question.id) || _conflicts(question)) {
      return null;
    }
    questions.add(question);
    return question;
  }

  VisitQuestion? addSuggestion(VisitSuggestion suggestion) =>
      addQuestion(suggestion.question, source: suggestion.id);

  bool? toggleQuestion(String id) {
    for (final q in questions) {
      if (q.id == id) {
        q.done = !q.done;
        return q.done;
      }
    }
    return null;
  }

  (VisitQuestion, int)? removeQuestion(String id) {
    final index = questions.indexWhere((q) => q.id == id);
    if (index < 0) return null;
    return (questions.removeAt(index), index);
  }

  bool restoreQuestion(VisitQuestion q, int index) {
    if (questions.length >= maxQuestions || _conflicts(q)) return false;
    questions.insert(index.clamp(0, questions.length), q);
    return true;
  }

  /// Clears everything for an undo snapshot restore.
  void clear() {
    questions.clear();
    visitDay = null;
  }

  Map<String, dynamic> json() => {
    'visitDay': visitDay,
    'questions': [for (final q in questions) q.json()],
  };

  /// Strict: invalid data throws [FormatException], so backups stay exact.
  /// In lenient mode the caller's step() keeps a good-enough default.
  void restore(Object? input) {
    if (input == null) return;
    if (input is! Map) throw const FormatException('visit prep');
    final rawDay = input['visitDay'];
    if (rawDay != null) {
      if (rawDay is! String) throw const FormatException('visit day');
      date(rawDay);
    }
    final list = input['questions'];
    if (list is! List || list.length > maxQuestions) {
      throw const FormatException('visit questions');
    }
    final parsed = <VisitQuestion>[];
    final ids = <String>{};
    final texts = <String>{};
    final sources = <String>{};
    for (final raw in list) {
      final q = VisitQuestion.parse(raw);
      if (!ids.add(q.id) ||
          !texts.add(q.text.toLowerCase()) ||
          (q.source != null && !sources.add(q.source!))) {
        throw const FormatException('visit question duplicate');
      }
      parsed.add(q);
    }
    visitDay = rawDay as String?;
    questions
      ..clear()
      ..addAll(parsed);
  }
}

class VisitSuggestion {
  const VisitSuggestion(this.id, this.question);
  final String id;
  final String question;
}

class VisitObservation {
  const VisitObservation(this.id, this.title, this.lines);
  final String id;
  final String title;
  final List<String> lines;
}

/// Calm, local-only preparation for a doctor's visit. Nothing is stored:
/// every run is derived from the diary, cycle and ferritin screens as they are
/// now. Text contains counts and denominators, never a diagnosis.
class VisitBrief {
  VisitBrief._({
    required this.today,
    required this.observations,
    required this.suggestions,
    required this.completedCycles,
    required this.shortestCycle,
    required this.longestCycle,
    required this.medianCycle,
    required this.periods180,
    required this.shortestPeriod,
    required this.longestPeriod,
    required this.longPeriods180,
    required this.flowDays180,
    required this.heavyFlowDays180,
    required this.diaryDays90,
    required this.painDays90,
    required this.lowMoodDays90,
    required this.sleepDays90,
    required this.shortSleep90,
    required this.latestFerritin,
  });

  static const int diaryWindowDays = 90;
  static const int bleedingWindowDays = 180;

  factory VisitBrief(Journal j, DateTime today) {
    final limit = civil(today);
    final rhythm = j.rhythm(limit);
    final observations = <VisitObservation>[];
    final suggestions = <VisitSuggestion>[];

    // Completed cycles (excluded and less-than-two-week cycles are skipped by
    // rhythm.history, matching the rest of the app).
    final cycleLengths = [for (final p in rhythm.history) p.interval]..sort();
    final completed = cycleLengths.length;
    final shortestCycle = completed == 0 ? null : cycleLengths.first;
    final longestCycle = completed == 0 ? null : cycleLengths.last;
    final medianCycle = completed == 0 ? null : median(cycleLengths);
    final spread = completed == 0 ? null : longestCycle! - shortestCycle!;
    final shortCycles = cycleLengths.where((l) => l < 21).length;
    final longCycles = cycleLengths.where((l) => l > 35).length;

    if (completed > 0) {
      final lines = <String>[];
      if (completed == 1) {
        lines.add(
          'Длина единственного завершённого цикла: $shortestCycle '
          '${_days(shortestCycle!)}.',
        );
      } else {
        lines.add(
          'Длина завершённых циклов: от $shortestCycle до $longestCycle дней '
          '(медиана $medianCycle, циклов: $completed).',
        );
      }
      if (completed >= 3) {
        if (spread! <= 7) {
          lines.add('Длины циклов близки: разброс $spread ${_days(spread)}.');
        } else if (spread <= 9) {
          lines.add(
            'Длины циклов немного различаются: разброс $spread '
            '${_days(spread)}.',
          );
        } else {
          lines.add(
            'Длины циклов заметно различаются: разброс $spread '
            '${_days(spread)}.',
          );
        }
      }
      if (shortCycles > 0) {
        lines.add('Циклов короче 21 дня: $shortCycles из $completed.');
      }
      if (longCycles > 0) {
        lines.add('Циклов длиннее 35 дней: $longCycles из $completed.');
      }
      observations.add(VisitObservation('cycle', 'Цикл', lines));
      if (completed >= 3 && spread! > 9) {
        suggestions.add(
          VisitSuggestion(
            'cycle-spread',
            'Длины циклов различаются на $spread ${_days(spread)} (от '
                '$shortestCycle до $longestCycle). С чем это может быть '
                'связано и нужно ли обследование?',
          ),
        );
      }
      if (shortCycles > 0 || longCycles > 0) {
        suggestions.add(
          VisitSuggestion(
            'cycle-range',
            'Есть циклы короче 21 или длиннее 35 дней (от $shortestCycle '
                'до $longestCycle). Нужно ли в этом разбираться?',
          ),
        );
      }
    }

    // Periods and flow marks in the last 180 days.
    final periods = <Period>[];
    var flowDays180 = 0;
    var heavyFlowDays180 = 0;
    final bleedingLines = <String>[];
    final periodLengths = <int>[];
    for (final p in rhythm.periods) {
      final away = limit.difference(civil(p.start)).inDays;
      if (away >= 0 && away < bleedingWindowDays) {
        periods.add(p);
        periodLengths.add(p.length);
      }
    }
    periodLengths.sort();
    final periods180 = periods.length;
    final shortestPeriod = periods180 == 0 ? null : periodLengths.first;
    final longestPeriod = periods180 == 0 ? null : periodLengths.last;
    final longPeriods180 = periodLengths.where((l) => l > 7).length;
    if (periods180 > 0) {
      bleedingLines.add('Менструаций за 180 дней: $periods180.');
      bleedingLines.add(
        periods180 == 1
            ? 'Длительность: $shortestPeriod ${_days(shortestPeriod!)}.'
            : 'Длительность менструаций: от $shortestPeriod до $longestPeriod '
                  'дней.',
      );
      if (longPeriods180 > 0) {
        bleedingLines.add(
          'Менструаций длиннее 7 дней: $longPeriods180 из $periods180.',
        );
      }
    }
    for (final row in j.entries.entries) {
      final DateTime day;
      try {
        day = date(row.key);
      } on FormatException {
        continue;
      }
      final away = limit.difference(day).inDays;
      if (away < 0 || away >= bleedingWindowDays) continue;
      final flow = row.value['flow'];
      if (flow is String && flowNames.containsKey(flow)) {
        flowDays180++;
        if (flow == 'heavy') heavyFlowDays180++;
      }
    }
    if (flowDays180 > 0) {
      bleedingLines.add(
        heavyFlowDays180 > 0
            ? 'Дней с обильными выделениями: $heavyFlowDays180 из $flowDays180 '
                  '${_ofDays(flowDays180)} с отметкой об обильности '
                  '(за 180 дней).'
            : 'Обильных выделений не отмечено (дней с отметкой об '
                  'обильности: $flowDays180, за 180 дней).',
      );
    }
    final clots = j.ferritin.clots;
    final frequentChange = j.ferritin.frequentChange;
    if (clots) bleedingLines.add('Отмечены сгустки при менструации.');
    if (frequentChange) {
      bleedingLines.add('Отмечена смена средства чаще чем раз в 2 часа.');
    }
    if (bleedingLines.isNotEmpty) {
      observations.add(
        VisitObservation('bleeding', 'Менструация', bleedingLines),
      );
    }
    if (longPeriods180 > 0) {
      suggestions.add(
        VisitSuggestion(
          'long-periods',
          'Менструации длиннее 7 дней: $longPeriods180 из $periods180 за '
              '180 дней. Нужно ли проверять причину?',
        ),
      );
    }
    if (heavyFlowDays180 > 0) {
      suggestions.add(
        VisitSuggestion(
          'heavy-flow',
          'Обильные выделения отмечены в $heavyFlowDays180 '
              '${_inDays(heavyFlowDays180)} из $flowDays180 '
              '${_ofDays(flowDays180)} за 180 дней. Как это оценивать и нужно '
              'ли обследование?',
        ),
      );
    }
    if (clots || frequentChange) {
      final signs = clots && frequentChange
          ? 'сгустки и очень частую смену средств'
          : clots
          ? 'сгустки'
          : 'очень частую смену средств';
      suggestions.add(
        VisitSuggestion(
          'bleeding-signs',
          'При менструации отмечаю $signs. С чем это может быть связано?',
        ),
      );
    }

    // Diary symptoms and sleep in the last 90 days.
    var diaryDays90 = 0;
    var painDays90 = 0;
    var lowMoodDays90 = 0;
    var sleepDays90 = 0;
    var shortSleep90 = 0;
    for (final row in j.entries.entries) {
      final DateTime day;
      try {
        day = date(row.key);
      } on FormatException {
        continue;
      }
      final away = limit.difference(day).inDays;
      if (away < 0 || away >= diaryWindowDays) continue;
      diaryDays90++;
      final pain = row.value['pain'];
      if (pain is num && pain >= 4) painDays90++;
      final mood = row.value['mood'];
      if (mood is num && mood <= 2) lowMoodDays90++;
      final sleep = row.value['sleepMinutes'];
      if (sleep is num && sleep >= 0 && sleep <= 1440) {
        sleepDays90++;
        if (sleep < 420) shortSleep90++;
      }
    }
    if (diaryDays90 > 0) {
      final lines = <String>[
        'Дней с записями в дневнике за 90 дней: $diaryDays90.',
        painDays90 > 0
            ? 'Сильная боль (4 и выше): $painDays90 из $diaryDays90 '
                  '${_ofDays(diaryDays90)}.'
            : 'Сильная боль (4 и выше) не отмечена.',
        lowMoodDays90 > 0
            ? 'Низкое настроение (2 и ниже): $lowMoodDays90 из $diaryDays90 '
                  '${_ofDays(diaryDays90)}.'
            : 'Низкое настроение (2 и ниже) не отмечено.',
        if (sleepDays90 > 0)
          'Сон указан в $sleepDays90 из $diaryDays90 ${_ofDays(diaryDays90)}; '
              'короче 7 часов: $shortSleep90.',
      ];
      observations.add(VisitObservation('diary', 'Дневник', lines));
      if (painDays90 > 0) {
        suggestions.add(
          VisitSuggestion(
            'pain',
            'За последние 90 дней сильная боль отмечена в $painDays90 '
                '${_inDays(painDays90)} из $diaryDays90 ${_ofDays(diaryDays90)}. '
                'Как безопасно её облегчать и нужно ли обследование?',
          ),
        );
      }
      if (lowMoodDays90 >= 2) {
        suggestions.add(
          VisitSuggestion(
            'low-mood',
            'За последние 90 дней низкое настроение отмечено в '
                '$lowMoodDays90 ${_inDays(lowMoodDays90)} из $diaryDays90 '
                '${_ofDays(diaryDays90)}. Может ли это быть связано с циклом?',
          ),
        );
      }
      if (shortSleep90 >= 3) {
        suggestions.add(
          VisitSuggestion(
            'sleep-short',
            'Сон короче 7 часов в $shortSleep90 ${_inDays(shortSleep90)} из '
                '$sleepDays90 ${_ofDays(sleepDays90)} за 90 дней. Может ли это '
                'влиять на самочувствие?',
          ),
        );
      }
    }

    // Ferritin readings, red flags and supplement control date.
    final f = j.ferritin;
    final latestReading = f.latestReading;
    final ferritinLines = <String>[];
    if (latestReading != null) {
      ferritinLines.add(
        'Ферритин: ${_number(latestReading.value)} нг/мл, дата анализа: '
        '${_ruDay(latestReading.date)}.',
      );
    }
    final hbReading = f.latestHemoglobinReading;
    if (hbReading != null) {
      ferritinLines.add(
        'Гемоглобин: ${_number(hbReading.hemoglobin!)} г/л, дата анализа: '
        '${_ruDay(hbReading.date)}.',
      );
    }
    final flags = f.redFlags();
    if (flags.isNotEmpty) {
      ferritinLines.add('Есть поводы обсудить с врачом:');
      for (final flag in flags) {
        ferritinLines.add(ferritinFlagLabels[flag]!);
      }
    }
    if (f.supplements.isNotEmpty) {
      ferritinLines.add('Добавок железа: ${f.supplements.length}.');
      final control = f.controlDate();
      if (control != null) {
        ferritinLines.add(
          'Расчётная дата контрольного анализа: ${_ruDay(iso(control))}.',
        );
      }
    }
    if (ferritinLines.isNotEmpty) {
      observations.add(VisitObservation('ferritin', 'Ферритин', ferritinLines));
    }
    if (latestReading != null || f.supplements.isNotEmpty) {
      suggestions.add(
        VisitSuggestion(
          'ferritin-followup',
          f.supplements.isNotEmpty
              ? 'Принимаю добавки железа. Когда лучше проверить ферритин и '
                    'гемоглобин повторно?'
              : 'Когда лучше проверить ферритин и гемоглобин повторно?',
        ),
      );
    }
    if (flags.isNotEmpty) {
      suggestions.add(
        const VisitSuggestion(
          'ferritin-flags',
          'Есть особенности по анализам и самочувствию. Что стоит проверить '
              'в первую очередь?',
        ),
      );
    }

    // Active medications and supplements, with schedule for the doctor.
    final activeMeds = j.meds.activeOn(limit);
    if (activeMeds.isNotEmpty) {
      final medLines = <String>[
        for (final med in activeMeds)
          [
            med.name,
            if (med.dose.isNotEmpty) med.dose,
            med.time,
            med.alternate ? 'через день' : 'каждый день',
          ].join(', '),
      ];
      observations.add(
        VisitObservation('meds', 'Лекарства и добавки', medLines),
      );
      suggestions.add(
        const VisitSuggestion(
          'meds-review',
          'Принимаю лекарства и добавки. Всё ли сочетается и нужно ли что-то изменить?',
        ),
      );
    }

    return VisitBrief._(
      today: limit,
      observations: List.unmodifiable(observations),
      suggestions: List.unmodifiable(suggestions),
      completedCycles: completed,
      shortestCycle: shortestCycle,
      longestCycle: longestCycle,
      medianCycle: medianCycle,
      periods180: periods180,
      shortestPeriod: shortestPeriod,
      longestPeriod: longestPeriod,
      longPeriods180: longPeriods180,
      flowDays180: flowDays180,
      heavyFlowDays180: heavyFlowDays180,
      diaryDays90: diaryDays90,
      painDays90: painDays90,
      lowMoodDays90: lowMoodDays90,
      sleepDays90: sleepDays90,
      shortSleep90: shortSleep90,
      latestFerritin: latestReading?.value,
    );
  }

  final DateTime today;
  final List<VisitObservation> observations;
  final List<VisitSuggestion> suggestions;

  final int completedCycles;
  final int? shortestCycle, longestCycle, medianCycle;
  final int periods180;
  final int? shortestPeriod, longestPeriod;
  final int longPeriods180, flowDays180, heavyFlowDays180;
  final int diaryDays90, painDays90, lowMoodDays90, sleepDays90, shortSleep90;
  final double? latestFerritin;

  bool get empty => observations.isEmpty;
}

/// Plain-text summary for copying or sharing. App-generated lines are
/// translated; user-written questions stay exactly as typed.
String buildVisitSummary(
  VisitBrief brief,
  VisitPrepData prep,
  String Function(String) translate,
) {
  final lines = <String>[];
  lines.add(translate('Сводка для визита к врачу'));
  if (prep.visitDay != null) {
    lines.add(translate('Дата визита: ${_ruDay(prep.visitDay!)}'));
  }
  if (brief.observations.isNotEmpty) {
    lines.add('');
    lines.add(translate('Наблюдения по записям:'));
    for (final observation in brief.observations) {
      lines.add('• ${translate(observation.title)}');
      for (final line in observation.lines) {
        lines.add('  ${translate(line)}');
      }
    }
  }
  if (prep.questions.isNotEmpty) {
    lines.add('');
    lines.add(translate('Вопросы врачу:'));
    for (final q in prep.questions) {
      final text = q.source == null ? q.text : translate(q.text);
      lines.add('• ${q.done ? '[x]' : '[ ]'} $text');
    }
  }
  lines.add('');
  lines.add(
    translate(
      'Это заметки из приложения NearHer, не диагноз и не медицинское '
      'заключение.',
    ),
  );
  return lines.join('\n');
}
