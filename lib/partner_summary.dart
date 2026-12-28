import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'planning.dart';
import 'snapshot.dart';
import 'style.dart';

// The receiver and the local preview deliberately accept only a filtered wire model.
class SharedSummary extends StatelessWidget {
  const SharedSummary(this.data, {super.key});
  final Snapshot data;
  @override
  Widget build(BuildContext context) {
    final stamp = DateTime.parse(data.published).toLocal();
    final now = DateTime.now();
    final current = data.isForDay(now) && !stamp.isAfter(now);
    final time =
        '${stamp.hour.toString().padLeft(2, '0')}:${stamp.minute.toString().padLeft(2, '0')}';
    final c = Theme.of(context).colorScheme;
    return Panel([
      Row(
        children: [
          Icon(Icons.favorite_border_rounded, color: c.onPrimaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              current
                  ? 'Сводка · сегодня в $time'
                  : 'Сводка от ${pretty(stamp)} ${stamp.year} · $time',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
      const Divider(height: 26),
      if (data.status != null) title(moods[data.status]!),
      if (data.phase != null) Text('Оценка фазы: ${phases[data.phase]}'),
      if (data.start != null)
        Text(
          'Прогноз: ${pretty(date(data.start!))} – ${pretty(date(data.end!))}',
        ),
      if (data.requests.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(
          current ? 'Что сейчас поможет' : 'Пожелания на дату сводки',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        for (final id in data.requests)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                Icon(
                  switch (id) {
                    'warm_tea' => Icons.local_cafe_outlined,
                    'walk' => Icons.directions_walk_rounded,
                    'silence' => Icons.volume_off_outlined,
                    'movie' => Icons.movie_outlined,
                    _ => Icons.home_outlined,
                  },
                  size: 18,
                  color: c.onPrimaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(care[id]!)),
              ],
            ),
          ),
      ],
      gap,
      Text(freshness(stamp, now), style: Theme.of(context).textTheme.bodySmall),
      Text(
        current
            ? 'Самочувствие могло измениться.'
            : 'Не считайте эту сводку описанием сегодняшнего дня.',
      ),
    ], tint: true);
  }
}

class PreviewSummaryButton extends StatelessWidget {
  const PreviewSummaryButton({
    super.key,
    required this.buildPayload,
    required this.count,
    this.automatic = false,
    this.paused = false,
  });
  final String? Function() buildPayload;
  final int count;
  final bool automatic, paused;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: const ValueKey('preview-summary'),
    icon: const Icon(Icons.visibility_outlined),
    label: const Text('Как увидит партнёр'),
    onPressed: count == 0
        ? null
        : () async {
            Snapshot? data;
            try {
              final raw = buildPayload();
              if (raw != null) data = Snapshot.parse(raw);
            } on FormatException {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Не удалось подготовить сводку. Проверьте выбранные поля.',
                  ),
                ),
              );
              return;
            }
            final s = data;
            final available = s == null
                ? 0
                : [
                    s.phase,
                    s.start,
                    s.status,
                    if (s.requests.isNotEmpty) true,
                  ].whereType<Object>().length;
            await showModalBottomSheet<void>(
              context: context,
              useSafeArea: true,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (sheet) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: title('Предпросмотр')),
                        IconButton(
                          tooltip: tr('Закрыть'),
                          onPressed: () => Navigator.pop(sheet),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    Text(
                      paused
                          ? 'Обмен на паузе. Здесь показан пример после возобновления.'
                          : automatic
                          ? 'Сводка по выбранным полям на данный момент. Просмотр не запускает отправку.'
                          : 'Только на этом устройстве. Ничего не отправлено.',
                    ),
                    gap,
                    if (s != null)
                      SharedSummary(s)
                    else
                      const Text(
                        'Для этих полей пока нет данных. Пустая сводка не отправляется.',
                      ),
                    if (automatic && available < count) ...[
                      Text(
                        'Заполнено полей: $available из $count. Остальные попадут в сводку, когда появятся данные и будет включён обмен.',
                      ),
                      gap,
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.lock_outline, size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'История цикла, симптомы, сон, метки, заметки и привычки не входят в сводку.',
                          ),
                        ),
                      ],
                    ),
                    gap,
                    OutlinedButton(
                      onPressed: () => Navigator.pop(sheet),
                      child: const Text('Вернуться к выбору'),
                    ),
                  ],
                ),
              ),
            );
          },
  );
}
