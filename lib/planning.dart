import 'cycle.dart';

String relativeDay(DateTime day, DateTime today) {
  final n = civil(day).difference(civil(today)).inDays;
  if (n == 0) return 'Сегодня';
  if (n == 1) return 'Завтра';
  if (n == -1) return 'Вчера';
  final k = n.abs();
  final word = k % 100 >= 11 && k % 100 <= 14
      ? 'дней'
      : switch (k % 10) {
          1 => 'день',
          2 || 3 || 4 => 'дня',
          _ => 'дней',
        };
  return n < 0 ? '$k $word назад' : 'Через $k $word';
}

String freshness(DateTime stamp, DateTime now) {
  final delay = now.difference(stamp);
  if (delay.isNegative) return 'Проверьте время на телефонах';
  if (delay.inMinutes == 0) return 'Только что';
  if (delay.inHours == 0) return '${delay.inMinutes} мин назад';
  if (delay.inHours < 24) return '${delay.inHours} ч назад';
  return '${delay.inDays} дн. назад · лучше обновить';
}

class Projection {
  final Rhythm r;
  Projection(this.r);
  // Reconstruct at most six forecasts without using the target interval.
  List<({DateTime actual, int error})> get checks {
    final out = <({DateTime actual, int error})>[];
    if (r.paused) return out;
    for (int i = 1; i < r.periods.length && out.length < 6; i++) {
      final cycle = r.periods[i];
      if (!r.included(cycle)) continue;
      final earlier = r.periods
          .skip(i + 1)
          .take(r.limit - 1)
          .where(r.included)
          .toList();
      if (earlier.isEmpty) continue;
      final estimate =
          (earlier.fold<int>(0, (v, p) => v + p.interval) / earlier.length)
              .round();
      out.add((
        actual: r.periods[i - 1].start,
        error: cycle.interval - estimate,
      ));
    }
    return out;
  }

  late final sample = r.periods
      .skip(1)
      .where(r.included)
      .take(6)
      .map((p) => p.interval)
      .toList();
  int? get weighted {
    if (sample.isEmpty) return null;
    const weights = [3.0, 2.0, 1.5, 1.0, 1.0, 1.0];
    double sum = 0, total = 0;
    for (final (i, n) in sample.indexed) {
      sum += n * weights[i];
      total += weights[i];
    }
    return (sum / total).round();
  }

  int? get spread {
    if (sample.length < 2) return null;
    final sorted = [...sample]..sort();
    return sorted.last - sorted.first;
  }

  int? get margin {
    final s = spread;
    if (s == null) return null;
    if (s <= 3 && sample.length >= 3) return 1;
    return (s / 2).ceil().clamp(2, 7);
  }

  String get variability => spread == null
      ? 'Мало данных'
      : spread! <= 3 && sample.length >= 3
      ? 'Небольшой разброс'
      : spread! <= 7
      ? 'Умеренный разброс'
      : 'Большой разброс';
  int get duration {
    final list = r.periods.take(r.limit).skip(1).where(r.included).toList();
    return list.isEmpty
        ? r.periodHint
        : (list.fold<int>(0, (a, b) => a + b.length) / list.length).round();
  }

  ({int day, String phase})? at(DateTime target) {
    final n = r.average;
    if (r.paused ||
        r.periods.isEmpty ||
        n == null ||
        n <= 14 ||
        !r.included(r.periods.first) ||
        target.isBefore(r.today)) {
      return null;
    }
    if (r.next!.isBefore(r.today)) return null;
    final d = target.difference(r.periods.first.start).inDays % n + 1;
    return (
      day: d,
      phase: d <= duration
          ? 'menstrual'
          : d <= n - 16
          ? 'follicular'
          : d <= n - 12
          ? 'ovulation'
          : 'luteal',
    );
  }

  bool forecast(DateTime target) =>
      r.next != null &&
      !target.isBefore(r.next!) &&
      at(target)?.phase == 'menstrual';
}

const messages = [
  'Можно сделать меньше и оставить время на отдых.',
  'Не обязательно решать всё сегодня.',
  'Выберите одну задачу, остальное может подождать.',
];
String tip(String? status, String phase) => switch (status) {
  'low_energy' =>
    'Оставьте в плане одно важное дело. Остальное можно перенести.',
  'stomach_ache' =>
    'Запишите интенсивность боли в дневнике и выберите удобный темп.',
  'want_silence' =>
    'Заложите паузу без уведомлений. В «Паре» можно попросить тишины.',
  'need_hugs' =>
    'Скажите, какая поддержка приятна. Например: «Можно меня обнять?»',
  'normal_day' =>
    'Ориентируйтесь на текущие силы, а не на календарный прогноз.',
  _ => switch (phase) {
    'menstrual' =>
      'Проверьте запас средств гигиены и оставьте возможность сделать перерыв.',
    'follicular' =>
      'Если есть силы, запланируйте прогулку или попробуйте новое занятие.',
    'ovulation' =>
      'Не делайте выводов о настроении по дате. Отметьте, как вы сейчас.',
    'luteal' =>
      'Оставьте свободное время между делами, если хочется снизить темп.',
    _ => 'Отметьте самочувствие, чтобы подобрать план на сегодня.',
  },
};
const essentials = [
  'Средства гигиены',
  'Сменное бельё',
  'Вода и перекус',
  'Удобная одежда',
  'Паузы в маршруте',
];
List<MapEntry<String, String>> upcoming(
  Map<String, String> dates,
  DateTime today,
) {
  final list = dates.entries
      .where((e) => !date(e.value).isBefore(today))
      .toList();
  return list..sort((a, b) => a.value.compareTo(b.value));
}
