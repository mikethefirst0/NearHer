import 'cycle.dart';
import 'journal.dart';

/// Monday of the civil week that contains [day].
DateTime weekStart(DateTime day) =>
    civil(day).subtract(Duration(days: day.weekday - 1));

Period? _periodOn(DateTime day, Rhythm r) {
  for (final p in r.periods) {
    if (!p.start.isAfter(day)) return p;
  }
  return null;
}

int? cycleDayOn(DateTime day, Rhythm r) {
  final p = _periodOn(day, r);
  return p == null ? null : day.difference(p.start).inDays + 1;
}

/// Cycle phase for a civil day not later than today, mirroring [Rhythm.phase].
/// Older cycles use their own interval when it is plausible.
String phaseOn(DateTime day, Rhythm r) {
  final p = _periodOn(day, r);
  if (p == null) return 'unknown';
  final n = day.difference(p.start).inDays + 1;
  if (n <= p.length) return 'menstrual';
  final current = r.periods.isNotEmpty && identical(p, r.periods.first);
  final length = current
      ? r.average
      : (p.interval >= 15 && p.interval <= 90 ? p.interval : r.average);
  final hidden = r.manualPaused || (!day.isBefore(r.today) && r.pausedOn(day));
  if (hidden || length == null || length <= 14) return 'unknown';
  if (n <= length - 16) return 'follicular';
  return n <= length - 12 ? 'ovulation' : 'luteal';
}

/// Calm seven-day summary of one civil week (Monday to Sunday). It is always
/// computed from the diary on the fly: nothing extra is stored or backed up.
class WeeklySummary {
  final DateTime start, end, today, focus;
  final int offset, elapsed;
  final int records, periodDays, habitsDone;
  final List<int> sleep;
  final int painMarked, strongPainDays, moodMarked, lowMoodDays;
  final double? painMean, moodMean;
  final int? sleepMean, sleepDelta;
  final List<(String, int)> symptoms, feelings, tags;
  final List<(int, int)> cycleRanges;
  final int? firstCycleDay, lastCycleDay, focusCycleDay;
  final String focusPhase;
  final DateTime? nextPeriod, ferritinControl;
  final bool empty;

  int? get daysToNext => nextPeriod?.difference(today).inDays;

  WeeklySummary._({
    required this.start,
    required this.end,
    required this.today,
    required this.focus,
    required this.offset,
    required this.elapsed,
    required this.records,
    required this.periodDays,
    required this.habitsDone,
    required this.sleep,
    required this.painMarked,
    required this.strongPainDays,
    required this.moodMarked,
    required this.lowMoodDays,
    required this.painMean,
    required this.moodMean,
    required this.sleepMean,
    required this.sleepDelta,
    required this.symptoms,
    required this.feelings,
    required this.tags,
    required this.cycleRanges,
    required this.firstCycleDay,
    required this.lastCycleDay,
    required this.focusCycleDay,
    required this.focusPhase,
    required this.nextPeriod,
    required this.ferritinControl,
    required this.empty,
  });

  factory WeeklySummary(Journal j, Rhythm r, DateTime today, {int offset = 0}) {
    final day = civil(today);
    final safe = offset < 0 ? 0 : offset;
    final start = weekStart(day).subtract(Duration(days: 7 * safe));
    final end = start.add(const Duration(days: 6));
    final last = end.isAfter(day) ? day : end;
    final elapsed = last.difference(start).inDays + 1;

    var records = 0, periodDays = 0;
    var painMarked = 0, painSum = 0, strongPainDays = 0;
    var moodMarked = 0, moodSum = 0, lowMoodDays = 0;
    final sleep = <int>[];
    final signs = <String, int>{};
    final feelingCounts = <String, int>{};
    final tagCounts = <String, int>{};
    final tagNames = <String, String>{};
    int? firstCycleDay, lastCycleDay, runStart, runEnd;
    final cycleRanges = <(int, int)>[];

    for (var i = 0; i < elapsed; i++) {
      final d = start.add(Duration(days: i));
      final key = iso(d);
      if (j.days.contains(key)) periodDays++;
      final n = cycleDayOn(d, r);
      if (n != null) {
        firstCycleDay ??= n;
        lastCycleDay = n;
        if (runStart == null) {
          runStart = n;
          runEnd = n;
        } else if (n == runEnd! + 1) {
          runEnd = n;
        } else {
          cycleRanges.add((runStart, runEnd));
          runStart = n;
          runEnd = n;
        }
      }
      final feeling = j.feelings[key];
      if (feeling != null) {
        final label = moods[feeling] ?? feeling;
        feelingCounts[label] = (feelingCounts[label] ?? 0) + 1;
      }
      final e = j.entries[key];
      if (e == null) continue;
      records++;
      final minutes = e['sleepMinutes'];
      if (minutes is int) sleep.add(minutes);
      final pain = e['pain'];
      if (pain is int) {
        painMarked++;
        painSum += pain;
        if (pain >= 4) strongPainDays++;
      }
      final mood = e['mood'];
      if (mood is int) {
        moodMarked++;
        moodSum += mood;
        if (mood <= 2) lowMoodDays++;
      }
      final pms = e['pms'];
      if (pms is List) {
        for (final sign in pms) {
          if (sign is String && pmsSigns.containsKey(sign)) {
            signs[sign] = (signs[sign] ?? 0) + 1;
          }
        }
      }
      final tags = e['tags'];
      if (tags is List) {
        for (final raw in tags) {
          if (raw is! String) continue;
          final trimmed = raw.trim();
          if (trimmed.isEmpty) continue;
          final lower = trimmed.toLowerCase();
          tagNames.putIfAbsent(lower, () => trimmed);
          tagCounts[lower] = (tagCounts[lower] ?? 0) + 1;
        }
      }
    }

    if (runStart != null) cycleRanges.add((runStart, runEnd!));

    final dayKeys = {
      for (var i = 0; i < elapsed; i++) iso(start.add(Duration(days: i))),
    };
    final habitsDone = j.habits
        .where(
          (h) =>
              h.length >= 12 &&
              h[10] == ':' &&
              dayKeys.contains(h.substring(0, 10)),
        )
        .length;

    final signOrder = {for (final (i, key) in pmsSigns.keys.indexed) key: i};
    final symptomRows =
        [
          for (final e in signs.entries)
            (pmsSigns[e.key]!, e.value, signOrder[e.key]!),
        ]..sort((a, b) {
          final c = b.$2.compareTo(a.$2);
          return c != 0 ? c : a.$3.compareTo(b.$3);
        });
    final symptoms = [for (final row in symptomRows.take(3)) (row.$1, row.$2)];

    final feelingRows =
        [for (final e in feelingCounts.entries) (e.key, e.value)]..sort((a, b) {
          final c = b.$2.compareTo(a.$2);
          return c != 0 ? c : a.$1.compareTo(b.$1);
        });
    final feelings = feelingRows.take(3).toList();

    final tagRows =
        [for (final e in tagCounts.entries) (tagNames[e.key]!, e.value, e.key)]
          ..sort((a, b) {
            final c = b.$2.compareTo(a.$2);
            return c != 0 ? c : a.$3.compareTo(b.$3);
          });
    final tags = [for (final row in tagRows.take(3)) (row.$1, row.$2)];

    final sleepMean = sleep.isEmpty
        ? null
        : (sleep.reduce((a, b) => a + b) / sleep.length).round();
    int? sleepDelta;
    final prevStart = start.subtract(const Duration(days: 7));
    final prevSleep = <int>[];
    for (var i = 0; i < 7; i++) {
      final m =
          j.entries[iso(prevStart.add(Duration(days: i)))]?['sleepMinutes'];
      if (m is int) prevSleep.add(m);
    }
    if (sleep.length >= 3 && prevSleep.length >= 3) {
      final now = sleep.reduce((a, b) => a + b) / sleep.length;
      final before = prevSleep.reduce((a, b) => a + b) / prevSleep.length;
      sleepDelta = (now - before).round();
    }

    return WeeklySummary._(
      start: start,
      end: end,
      today: day,
      focus: last,
      offset: safe,
      elapsed: elapsed,
      records: records,
      periodDays: periodDays,
      habitsDone: habitsDone,
      sleep: sleep,
      painMarked: painMarked,
      strongPainDays: strongPainDays,
      moodMarked: moodMarked,
      lowMoodDays: lowMoodDays,
      painMean: painMarked == 0 ? null : painSum / painMarked,
      moodMean: moodMarked == 0 ? null : moodSum / moodMarked,
      sleepMean: sleepMean,
      sleepDelta: sleepDelta,
      symptoms: symptoms,
      feelings: feelings,
      tags: tags,
      cycleRanges: cycleRanges,
      firstCycleDay: firstCycleDay,
      lastCycleDay: lastCycleDay,
      focusCycleDay: cycleDayOn(last, r),
      focusPhase: phaseOn(last, r),
      nextPeriod: r.next,
      ferritinControl: j.ferritin.controlDate(),
      empty:
          records == 0 &&
          periodDays == 0 &&
          habitsDone == 0 &&
          feelings.isEmpty,
    );
  }
}

const weeklySuggestionsCap = 3;

/// Up to three gentle, non-judgmental tips for the week. They never grade the
/// user and never promise a medical effect.
List<String> weeklySuggestions(WeeklySummary s) {
  if (s.empty) return const [];
  final tips = <String>[];
  if (s.strongPainDays > 0) {
    tips.add(
      'Были дни с сильной болью. Тепло, удобная поза и спокойный темп могут помочь; если боль повторяется, обсудите её с врачом.',
    );
  }
  if (s.lowMoodDays > 0) {
    tips.add(
      'Были дни с низким настроением. Короткая прогулка, разговор с близким или любимое дело могут поддержать.',
    );
  }
  final mean = s.sleepMean;
  if (mean != null && mean < 390) {
    tips.add(
      'Сон в среднем был короче 6,5 часов. Несколько вечеров без экрана и с более ранним отбоем помогут восстановиться.',
    );
  }
  if (s.periodDays > 0 || (s.offset == 0 && s.focusPhase == 'menstrual')) {
    tips.add('Дни менструации — время тепла, воды и чуть большего отдыха.');
  } else if (s.offset == 0 && s.focusPhase == 'luteal') {
    tips.add(
      'Идёт лютеиновая фаза. Бережное отношение ко сну и спокойный ритм помогают переживать ПМС мягче.',
    );
  }
  if (tips.isEmpty) {
    tips.add(
      'Записывайте то, что чувствуете: короткие заметки помогают замечать перемены.',
    );
  }
  return tips.take(weeklySuggestionsCap).toList();
}
