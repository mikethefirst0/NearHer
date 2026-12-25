// Civil days use UTC midnight so DST never affects intervals.
DateTime civil(DateTime d) => DateTime.utc(d.year, d.month, d.day);
String iso(DateTime d) => civil(d).toIso8601String().substring(0, 10);
DateTime date(String value) {
  final d = DateTime.parse(value);
  if (iso(d) != value) throw const FormatException();
  return civil(d);
}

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

int median(List<int> values) {
  final a = [...values]..sort();
  return ((a[a.length ~/ 2] + a[(a.length - 1) ~/ 2]) / 2).round();
}

class Rhythm {
  final DateTime today;
  final List<Period> periods = [];
  final Set<String> excluded;
  final bool paused;
  final int fallback, limit, periodHint;
  Rhythm(
    Iterable<String> marks,
    this.today, {
    this.excluded = const {},
    this.paused = false,
    this.fallback = 28,
    this.periodHint = 5,
    this.limit = 6,
  }) {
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
  bool included(Period p) => !excluded.contains(iso(p.start));
  List<Period> get history => periods
      .skip(1)
      .take(12)
      .where((p) => included(p) && p.interval >= 15 && p.interval <= 90)
      .toList();
  List<int> get lengths => history.map((p) => p.interval).toList()..sort();
  int? get typical => history.length < 3 ? null : median(lengths).clamp(21, 45);
  int? get typicalPeriod => history.length < 3
      ? null
      : median(history.map((p) => p.length).toList()).clamp(2, 10);
  int? get day =>
      periods.isEmpty ? null : today.difference(periods.first.start).inDays + 1;
  int? get average {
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

  DateTime? get next => paused || average == null
      ? null
      : periods.first.start.add(Duration(days: average!));
  Map<String, String>? get window {
    if (next == null) return null;
    final p = periods.take(limit).where(included).toList();
    final n = (p.fold<int>(0, (sum, x) => sum + x.length) / p.length).round();
    final start = next!.isBefore(today) ? today : next!;
    return {
      'startDate': iso(start),
      'endDate': iso(start.add(Duration(days: n - 1))),
    };
  }
}
