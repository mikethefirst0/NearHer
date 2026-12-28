// Civil days use UTC midnight so DST never affects intervals.
DateTime civil(DateTime d) => DateTime.utc(d.year, d.month, d.day);
String iso(DateTime d) => civil(d).toIso8601String().substring(0, 10);

/// Strict `YYYY-MM-DD` to a civil day. Parsed by hand: every diary load and
/// save checks thousands of keys, and `DateTime.parse` plus a round trip
/// through `iso` took most of that time.
DateTime date(String value) {
  if (value.length == 10 &&
      value.codeUnitAt(4) == 0x2D &&
      value.codeUnitAt(7) == 0x2D) {
    int number(int from, int to) {
      var n = 0;
      for (var i = from; i < to; i++) {
        final digit = value.codeUnitAt(i) - 0x30;
        if (digit < 0 || digit > 9) return -1;
        n = n * 10 + digit;
      }
      return n;
    }

    final y = number(0, 4), m = number(5, 7), d = number(8, 10);
    if (y >= 0 && m >= 1 && d >= 1) {
      final day = DateTime.utc(y, m, d);
      if (day.month == m && day.day == d) return day;
    }
  }
  throw const FormatException();
}

const pmsSigns = {
  'fatigue': 'Усталость',
  'sleep': 'Трудности со сном',
  'headache': 'Головная боль',
  'bloating': 'Вздутие',
  'cramps': 'Спазмы',
  'breast': 'Чувствительность груди',
  'mood': 'Перепады настроения',
  'irritable': 'Раздражительность',
};
const flowNames = {
  'light': 'Слабые',
  'medium': 'Умеренные',
  'heavy': 'Обильные',
  'spot': 'Мажущие',
};

const phases = {
  'menstrual': 'Менструация',
  'follicular': 'Фолликулярная фаза',
  'ovulation': 'Возможная овуляция',
  'luteal': 'Лютеиновая фаза',
  'unknown': 'Пока мало данных',
};
const moods = {
  'low_energy': 'Мало сил',
  'want_silence': 'Хочу тишины',
  'need_hugs': 'Хочу объятий',
  'normal_day': 'Обычный день',
  'stomach_ache': 'Болит живот',
};
const care = {
  'warm_tea': 'Тёплый чай',
  'silence': 'Тишина',
  'walk': 'Прогулка',
  'movie': 'Фильм',
  'chores': 'Помощь по дому',
};

class Period {
  final DateTime start;
  int length = 1;
  int interval = 0;
  Period(this.start);
}

const maxPauseRanges = 24;

/// Inclusive range of civil days during which forecasts and cycle phases are
/// hidden. History and recorded marks are never changed by a pause range.
class PauseRange {
  final DateTime start, end;

  PauseRange(DateTime start, DateTime end)
    : start = civil(start),
      end = civil(end) {
    if (this.start.isAfter(this.end)) {
      throw const FormatException('pause range');
    }
  }

  factory PauseRange.parse(String start, String end) =>
      PauseRange(date(start), date(end));

  factory PauseRange.fromJson(Object? raw) {
    if (raw is! Map || raw.length != 2) {
      throw const FormatException('pause range');
    }
    final start = raw['start'], end = raw['end'];
    if (start is! String || end is! String) {
      throw const FormatException('pause range');
    }
    return PauseRange.parse(start, end);
  }

  Map<String, String> toJson() => {'start': iso(start), 'end': iso(end)};

  bool covers(DateTime day) {
    final d = civil(day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  bool overlaps(PauseRange other) =>
      !end.isBefore(other.start) && !other.end.isBefore(start);

  bool overlapsInterval(DateTime from, DateTime to) {
    final a = civil(from), b = civil(to);
    return !end.isBefore(a) && !b.isBefore(start);
  }

  @override
  bool operator ==(Object other) =>
      other is PauseRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '${iso(start)}..${iso(end)}';
}

int median(List<int> values) {
  final a = [...values]..sort();
  return ((a[a.length ~/ 2] + a[(a.length - 1) ~/ 2]) / 2).round();
}

const lifeStages = {
  'unspecified': 'Не указывать',
  'regular': 'Регулярный цикл',
  'irregular': 'Нерегулярный цикл',
  'perimenopause': 'Перименопауза',
  'postpartum': 'После родов',
  'hormonal_contraception': 'Гормональная контрацепция',
};

class Rhythm {
  final DateTime today;
  final List<Period> periods = [];
  final Set<String> excluded;
  final bool manualPaused;
  final List<PauseRange> pauseRanges;
  final bool automatic;
  final int fallback, limit, periodHint;
  Rhythm(
    Iterable<String> marks,
    this.today, {
    this.excluded = const {},
    bool paused = false,
    this.automatic = true,
    this.fallback = 28,
    this.periodHint = 5,
    this.limit = 6,
    Iterable<PauseRange> pauses = const [],
  }) : manualPaused = paused,
       pauseRanges = List.unmodifiable(pauses) {
    final days =
        marks.toSet().map(date).where((d) => !d.isAfter(today)).toList()
          ..sort();
    for (final d in days) {
      if (periods.isEmpty) {
        periods.add(Period(d));
        continue;
      }
      final last = periods.first;
      final diff = d.difference(last.start).inDays;
      if (diff <= last.length + 1) {
        last.length = diff + 1;
      } else {
        last.interval = diff;
        periods.insert(0, Period(d));
      }
    }
  }

  /// A forecast is paused today when the global switch is on or a dated pause
  /// covers [today].
  bool get paused => manualPaused || pausedOn(today);

  bool pausedOn(DateTime day) {
    final d = civil(day);
    for (final range in pauseRanges) {
      if (range.covers(d)) return true;
    }
    return false;
  }

  bool overlapsPause(DateTime from, DateTime to) {
    final a = civil(from), b = civil(to);
    for (final range in pauseRanges) {
      if (range.overlapsInterval(a, b)) return true;
    }
    return false;
  }

  bool included(Period p) => !excluded.contains(iso(p.start));
  List<Period> get history => periods
      .skip(1)
      .take(12)
      .where((p) => included(p) && p.interval >= 15 && p.interval <= 90)
      .toList();
  List<int> get lengths => history.map((p) => p.interval).toList()..sort();
  String get regularity {
    final a = lengths;
    if (a.length < 3) return 'Пока мало данных';
    final spread = a.last - a.first;
    return spread <= 7
        ? 'Длины циклов близки'
        : spread <= 9
        ? 'Длины немного различаются'
        : 'Длины заметно различаются';
  }

  int get markingDays => automatic ? typicalPeriod ?? periodHint : periodHint;
  int get forecastDays {
    if (!automatic) return periodHint;
    final list = periods.take(limit).skip(1).where(included).toList();
    return list.isEmpty
        ? periodHint
        : (list.fold<int>(0, (a, b) => a + b.length) / list.length).round();
  }

  int? get typical => history.length < 3 ? null : median(lengths).clamp(21, 45);
  int? get typicalPeriod => history.length < 3
      ? null
      : median(history.map((p) => p.length).toList()).clamp(2, 10);
  int? get day =>
      periods.isEmpty ? null : today.difference(periods.first.start).inDays + 1;
  int? get average {
    if (periods.isEmpty || !included(periods.first)) return null;
    if (!automatic) return fallback;
    final a = periods.take(limit).skip(1).where(included).toList();
    if (periods.length == 1 && included(periods.first)) return fallback;
    if (a.isEmpty) return null;
    return (a.fold<int>(0, (sum, p) => sum + p.interval) / a.length).round();
  }

  String get phase {
    if (day == null) return 'unknown';
    if (day! <= periods.first.length) return 'menstrual';
    if (paused || average == null || average! <= 14) return 'unknown';
    if (day! <= average! - 16) return 'follicular';
    return day! <= average! - 12 ? 'ovulation' : 'luteal';
  }

  DateTime? get next {
    final n = average;
    if (manualPaused || n == null || n <= 0) return null;
    var candidate = periods.first.start.add(Duration(days: n));
    DateTime? lastEnd;
    for (final range in pauseRanges) {
      if (lastEnd == null || range.end.isAfter(lastEnd)) lastEnd = range.end;
    }
    while (pausedOn(candidate)) {
      candidate = candidate.add(Duration(days: n));
      if (lastEnd != null && candidate.isAfter(lastEnd)) break;
    }
    return pausedOn(candidate) ? null : candidate;
  }

  /// Forecast starts for the next cycles, extrapolated by the average length.
  /// Candidate starts covered by a dated pause are skipped.
  List<DateTime> upcoming([int count = 6]) {
    final n = average;
    if (manualPaused || n == null || n <= 0 || count <= 0) return const [];
    final base = periods.first.start.add(Duration(days: n));
    final extra = pauseRanges.fold<int>(
      0,
      (sum, range) => sum + range.end.difference(range.start).inDays ~/ n + 2,
    );
    final out = <DateTime>[];
    var candidate = base;
    for (var step = 0; step < count + extra && out.length < count; step++) {
      if (!pausedOn(candidate)) out.add(candidate);
      candidate = candidate.add(Duration(days: n));
    }
    return out;
  }

  Map<String, String>? get window {
    final candidate = next;
    if (paused || candidate == null) return null;
    final n = forecastDays;
    final start = candidate.isBefore(today) ? today : candidate;
    if (pausedOn(start)) return null;
    var end = start.add(Duration(days: n - 1));
    for (
      var day = start;
      !day.isAfter(end);
      day = day.add(const Duration(days: 1))
    ) {
      if (pausedOn(day)) {
        end = day.subtract(const Duration(days: 1));
        break;
      }
    }
    if (end.isBefore(start)) return null;
    return {'startDate': iso(start), 'endDate': iso(end)};
  }
}
