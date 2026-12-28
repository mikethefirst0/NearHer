import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'handbook.dart';
import 'style.dart';

enum RangeFit {
  unknown('Пока мало данных', Icons.hourglass_empty_rounded),
  within('В пределах ориентира', Icons.check_circle_outline),
  edge('На границе · источники расходятся', Icons.adjust_rounded),
  outside('Вне ориентира', Icons.info_outline);

  const RangeFit(this.label, this.icon);
  final String label;
  final IconData icon;
}

// Reference ranges: NHS 21–35 / 2–7 days, FIGO 2018 24–38 / up to 8 days,
// shortest-to-longest variation up to 7–9 days depending on age.
class Benchmarks {
  int count = 0;
  int? cycle, period, spread;
  Benchmarks(Rhythm r) {
    final done = r.history;
    count = done.length;
    if (done.isEmpty) return;
    cycle = (done.fold<int>(0, (a, p) => a + p.interval) / count).round();
    period = (done.fold<int>(0, (a, p) => a + p.length) / count).round();
    if (count > 1) spread = r.lengths.last - r.lengths.first;
  }
  static RangeFit _fit(
    int? v,
    bool Function(int) inner,
    bool Function(int) outer,
  ) => v == null
      ? RangeFit.unknown
      : inner(v)
      ? RangeFit.within
      : outer(v)
      ? RangeFit.edge
      : RangeFit.outside;
  RangeFit get cycleFit =>
      _fit(cycle, (v) => v >= 24 && v <= 35, (v) => v >= 21 && v <= 38);
  RangeFit get periodFit =>
      _fit(period, (v) => v >= 2 && v <= 7, (v) => v >= 1 && v <= 8);
  RangeFit get spreadFit => _fit(spread, (v) => v <= 7, (v) => v <= 9);
  bool get attention =>
      [cycleFit, periodFit, spreadFit].contains(RangeFit.outside);
}

const _visit = [
  'Циклы регулярно короче 21 дня или длиннее 35 дней.',
  'Менструация длится дольше 7 дней.',
  'Прокладку или тампон приходится менять каждые 1–2 часа.',
  'Кровотечение между месячными, после секса или после менопаузы.',
  'Месячных нет три месяца подряд.',
  'Боль или обильные выделения мешают обычным делам.',
];

class BenchmarkCard extends StatelessWidget {
  const BenchmarkCard(this.r, {super.key, this.profile});
  final Rhythm r;
  final String? profile;
  @override
  Widget build(BuildContext context) {
    final b = Benchmarks(r);
    final c = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.bodySmall;
    final special = const {
      'perimenopause',
      'postpartum',
      'hormonal_contraception',
    }.contains(profile);
    Widget bullets(List<String> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  '),
                Expanded(child: Text(item)),
              ],
            ),
          ),
      ],
    );
    return Panel([
      helpTitle('Ориентиры цикла', HelpSection.stats, 'Ориентиры цикла'),
      Text(
        b.count == 0
            ? 'Сравнение появится после первого завершённого цикла.'
            : 'По завершённым циклам: ${b.count}. Текущий и исключённые не учитываются.',
      ),
      gap,
      for (final row in [
        (
          'Средний цикл',
          b.cycle,
          'Обычно 21–35 дн. · по FIGO 24–38',
          b.cycleFit,
        ),
        ('Менструация', b.period, 'Обычно 2–7 дн. · по FIGO до 8', b.periodFit),
        (
          'Разброс между циклами',
          b.spread,
          b.count == 1 ? 'Нужно два завершённых цикла' : 'Обычно до 7–9 дн.',
          b.spreadFit,
        ),
      ])
        MergeSemantics(
          child: Padding(
            key: ValueKey('benchmark-${row.$1}'),
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  row.$4.icon,
                  size: 22,
                  color: switch (row.$4) {
                    RangeFit.unknown => c.outline,
                    RangeFit.within => c.primary,
                    _ => c.tertiary,
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.$2 == null ? row.$1 : '${row.$1} · ${row.$2} дн.',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(row.$4.label),
                      Text(row.$3, style: small),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      if (b.attention)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Если так повторяется несколько циклов, это можно спокойно обсудить с гинекологом.',
          ),
        ),
      if (special)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'В профиле «${lifeStages[profile]}» цикл может отличаться от общих ориентиров.',
          ),
        ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Когда обратиться к врачу'),
        children: [
          bullets(_visit),
          const Text(
            'Срочно: если прокладка или тампон промокают каждый час дольше двух часов подряд и есть боль в груди, одышка или головокружение.',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          gap,
        ],
      ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Почему диапазоны разные'),
        children: [
          bullets(const [
            'NHS называет обычным цикл 21–35 дней и менструацию 2–7 дней.',
            'FIGO: цикл 24–38 дней, менструация до 8 дней.',
            'Разброс по FIGO зависит от возраста: до 7 дней в 26–41 год, до 9 дней в 18–25 и 42–45 лет.',
            'У подростков в первые годы циклы 21–45 дней тоже считаются обычными.',
          ]),
        ],
      ),
      Text(
        'Справочные ориентиры NHS, FIGO и ACOG. Это не диагноз и не метод контрацепции.',
        style: small,
      ),
    ]);
  }
}
