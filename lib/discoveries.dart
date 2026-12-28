import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'handbook.dart';
import 'journal.dart';
import 'style.dart';

typedef Forms = (String, String, String);
const _periods = ('менструация', 'менструации', 'менструаций');
const _cycles = ('завершённый цикл', 'завершённых цикла', 'завершённых циклов');
const _records = ('день с записью', 'дня с записями', 'дней с записями');

String plural(int n, Forms f) {
  if (english) return tr(n == 1 ? f.$1 : f.$3);
  final k = n % 100;
  if (k >= 11 && k <= 14) return f.$3;
  return switch (n % 10) {
    1 => f.$1,
    2 || 3 || 4 => f.$2,
    _ => f.$3,
  };
}

// Cumulative: a discovery never closes because of a missed day.
class Discovery {
  const Discovery(this.name, this.benefit, this.have, this.need, this.unit);
  final String name, benefit;
  final int have, need;
  final Forms unit;
  bool get open => have >= need;
  int get left => need - have;
  String get remaining => 'Ещё $left ${plural(left, unit)}';
}

List<Discovery> discoveries(Journal j, Rhythm r) {
  final marked = r.periods.where(r.included).length;
  final done = r.periods.skip(1).where(r.included).length;
  return [
    Discovery(
      'День цикла и фаза',
      'Круг на экране «Сегодня» показывает день цикла и фазу.',
      r.periods.length,
      1,
      _periods,
    ),
    Discovery(
      'Прогноз по вашей истории',
      'Дата следующих месячных считается по вашим циклам, а не по настройке.',
      done,
      1,
      _cycles,
    ),
    Discovery(
      'Насколько меняются даты',
      'В «Анализе» видно, на сколько дней обычно сдвигается начало.',
      done,
      2,
      _cycles,
    ),
    if (!j.discreet)
      Discovery(
        'Расчётное фертильное окно',
        'Можно включить в «Настройки» → «Цикл». Это оценка, а не способ контрацепции.',
        marked,
        3,
        _periods,
      ),
    Discovery(
      'Оценка ритма',
      'В «Анализе» появляются типичный цикл и регулярность.',
      r.history.length,
      3,
      _cycles,
    ),
    Discovery(
      'Сравнение самочувствия',
      'С семью записями сравнение боли, сна и настроения за неделю становится содержательным.',
      j.entries.length,
      7,
      _records,
    ),
  ];
}

class DiscoveryHint extends StatelessWidget {
  const DiscoveryHint(this.j, this.r, this.onOpen, {super.key});
  final Journal j;
  final Rhythm r;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final next = discoveries(j, r).where((d) => !d.open).firstOrNull;
    if (next == null) return const SizedBox.shrink();
    return ListTile(
      key: const ValueKey('discovery-hint'),
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.auto_awesome_outlined),
      title: Text('Дальше: ${next.name}'),
      subtitle: Text('${next.remaining} · без сроков'),
      trailing: const Icon(Icons.chevron_right),
      onTap: onOpen,
    );
  }
}

class DiscoveryCard extends StatelessWidget {
  const DiscoveryCard(this.j, this.r, {super.key});
  final Journal j;
  final Rhythm r;
  @override
  Widget build(BuildContext context) {
    final all = discoveries(j, r);
    final opened = all.where((d) => d.open).length;
    final next = all.where((d) => !d.open).firstOrNull;
    final c = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.bodySmall;
    return Panel([
      helpTitle('Открытия', HelpSection.stats, 'Открытия'),
      Text(
        next == null
            ? 'Все открытия доступны. Новые записи делают оценки точнее.'
            : 'Открыто $opened из ${all.length}. Без сроков: пропуски ничего не отнимают.',
      ),
      gap,
      Semantics(
        label: tr('Открыто $opened из ${all.length}'),
        child: Row(
          children: [
            for (final (i, d) in all.indexed)
              Expanded(
                child: Container(
                  height: 6,
                  margin: EdgeInsets.only(right: i == all.length - 1 ? 0 : 4),
                  decoration: BoxDecoration(
                    color: d.open ? c.primary : c.outlineVariant,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
          ],
        ),
      ),
      gap,
      if (next != null) ...[
        Text(
          'Дальше: ${next.name}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        Text(next.benefit),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: next.have / next.need,
          minHeight: 6,
          borderRadius: BorderRadius.circular(6),
        ),
        const SizedBox(height: 4),
        Text('${next.remaining} · сейчас ${next.have} из ${next.need}'),
      ],
      if (r.paused)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Прогнозы приостановлены. Открытия сохраняются и вернутся вместе с прогнозами.',
          ),
        ),
      ExpansionTile(
        key: const ValueKey('all-discoveries'),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: EdgeInsets.zero,
        title: const Text('Все открытия'),
        children: [
          for (final d in all)
            MergeSemantics(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  d.open
                      ? Icons.check_circle_outline
                      : Icons.radio_button_unchecked,
                  color: d.open ? c.primary : c.outline,
                ),
                title: Text(d.name),
                subtitle: Text(
                  d.open ? d.benefit : '${d.benefit}\n${d.remaining}',
                ),
                trailing: d.open
                    ? null
                    : Text('${d.have} из ${d.need}', style: small),
              ),
            ),
        ],
      ),
    ], tint: next != null);
  }
}
