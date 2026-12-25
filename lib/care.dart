import 'package:material_ui/material_ui.dart';

import 'cycle.dart';
import 'style.dart';

const ideas = {
  'menstrual': (
    'Комфорт и отдых',
    'Если есть спазмы, обсудите, хочется ли тепла, тишины или компании. Предложите взять бытовое дело на себя.',
    'Если обоим хочется секса, заранее приготовьте полотенце. Можно лечь на бок и договориться о комфортной глубине. При боли остановитесь.',
  ),
  'follicular': (
    'Попробовать новое',
    'Запланируйте прогулку или свидание, оставив возможность сменить планы. Ориентируйтесь на силы, а не календарь.',
    'Обсудите заранее по одной идее, которую хотелось бы попробовать. Выберите только то, что нравится обоим. Можно начать с массажа и на нём закончить.',
  ),
  'ovulation': (
    'Сначала спросить',
    'Не угадывайте настроение по расчётной фазе. Спросите, хочется ли провести время вместе или сохранить вечер для себя.',
    'Флирт не означает согласия на секс. Спросите о желании и границах сейчас. Не выбирайте способ защиты по прогнозу овуляции.',
  ),
  'luteal': (
    'Больше гибкости',
    'Выберите короткий план без обязательств. Спросите, какая помощь сейчас уместна, вместо объяснения настроения гормонами.',
    'Если грудь или живот чувствительны, избегайте давления. Можно выбрать положение на боку или сверху, чтобы было проще управлять темпом.',
  ),
  'unknown': (
    'Внимание к словам',
    'Спросите: «Хочешь, чтобы я выслушал или помог с делами?» Ответ важнее предположений.',
    'Обсудите, что сегодня приятно: разговор, прикосновения или отдых по отдельности. Согласие можно изменить в любой момент.',
  ),
};

class Guide extends StatelessWidget {
  const Guide(this.phase, {super.key});
  final String phase;
  @override
  Widget build(BuildContext context) {
    final active = ideas.containsKey(phase) ? phase : 'unknown';
    return Panel([
      title('Близость и поддержка'),
      const Text(
        'Фаза не определяет желание. Важнее то, что вы оба чувствуете сейчас.',
      ),
      for (final k in [
        active,
        ...ideas.keys.where((e) => e != active && e != 'unknown'),
      ])
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          maintainState: false,
          title: Text(k == 'unknown' ? 'Без привязки к фазе' : phases[k]!),
          subtitle: Text(ideas[k]!.$1),
          children: [Text(ideas[k]!.$2), gap, Text(ideas[k]!.$3), gap],
        ),
      gap,
      const Text(
        'Любую практику можно остановить. Прогноз не заменяет контрацепцию.',
      ),
    ]);
  }
}

const practices = [
  'Спросил, какая помощь нужна',
  'Взял на себя бытовую задачу',
  'Оставил время для отдыха',
  'Подстроил совместные планы',
];
const lessons = [
  (
    'Слушать без советов',
    'Попробуйте пересказать услышанное своими словами. Спросите, верно ли вы поняли, и дайте время на ответ.',
  ),
  (
    'Как говорить о сексе',
    'Выберите спокойное время вне спальни. По очереди закончите фразы «Мне приятно, когда…» и «Сейчас я не хочу…». Не требуйте взаимности.',
  ),
  (
    'После сложного дня',
    'Предложите два варианта: помочь с одним конкретным делом или оставить пространство. Не нужно просить отчёта о самочувствии.',
  ),
  (
    'Нежность без ожиданий',
    'Договоритесь о времени для объятий без продолжения. В конце спросите, что понравилось и что лучше изменить.',
  ),
];
const quiz = [
  (
    'Партнёрша говорит, что устала. С чего начать?',
    ['Уточнить, нужна ли помощь', 'Самому решить, что ей нужно'],
    'Спросите о конкретном деле и примите любой ответ.',
  ),
  (
    'Можно ли по календарю узнать, хочется ли ей близости?',
    ['Да, если цикл регулярный', 'Нет, лучше спросить'],
    'Предполагаемая фаза ничего не говорит о согласии.',
  ),
  (
    'Планы изменились. Что поможет?',
    ['Предложить перенос без претензий', 'Напомнить, как долго ждал встречи'],
    'Перенос не создаёт долга. Выберите время, подходящее обоим.',
  ),
  (
    'Обязательно ли продолжать после объятий?',
    ['Нет', 'Да, если договорились раньше'],
    'Каждый вправе передумать в любой момент.',
  ),
];
int availableLessons(Set<String> practice, Set<String> answers) {
  final days = practice.map((e) => e.split(':').first).toSet().length;
  return 1 + [1, 3, 6].where((n) => days + answers.length >= n).length;
}

class CarePath extends StatefulWidget {
  const CarePath(
    this.day,
    this.actions,
    this.answers,
    this.log,
    this.answer, {
    super.key,
  });
  final String day;
  final Set<String> actions, answers;
  final ValueChanged<String> log, answer;
  @override
  State<CarePath> createState() => _CarePathState();
}

class _CarePathState extends State<CarePath> {
  int index = 0;
  int? picked;
  @override
  Widget build(BuildContext context) {
    final unlocked = availableLessons(widget.actions, widget.answers);
    final q = quiz[index];
    return Column(
      children: [
        Panel([
          title('Путь заботы'),
          const Text(
            'Можно отмечать только то, что было уместно. Нет обязательных заданий и пропущенных дней.',
          ),
          gap,
          for (final (i, name) in practices.indexed)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(name),
              value: widget.actions.contains('${widget.day}:$i'),
              onChanged: widget.actions.contains('${widget.day}:$i')
                  ? null
                  : (_) => widget.log('${widget.day}:$i'),
            ),
        ], tint: true),
        Panel([
          title('Ситуация для размышления'),
          Text(q.$1),
          gap,
          for (final (i, text) in q.$2.indexed)
            OutlinedButton(
              onPressed: () {
                setState(() => picked = i);
                if (i == [0, 1, 0, 0][index]) widget.answer('$index');
              },
              child: Text(text, textAlign: TextAlign.center),
            ),
          if (picked != null) ...[
            gap,
            Text(q.$3),
            TextButton(
              onPressed: () => setState(() {
                index = (index + 1) % quiz.length;
                picked = null;
              }),
              child: const Text('Следующая ситуация'),
            ),
          ],
        ]),
        Panel([
          title('Для двоих'),
          for (final chapter in lessons.take(unlocked))
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(chapter.$1),
              children: [Text(chapter.$2), gap],
            ),
          if (unlocked < lessons.length)
            const Text(
              'Другие главы постепенно откроются после практики в разные дни и размышлений. Спешить не нужно.',
            ),
        ]),
      ],
    );
  }
}

class RequestList extends StatelessWidget {
  const RequestList(this.selected, this.toggle, {super.key});
  final Set<String> selected;
  final ValueChanged<String> toggle;
  @override
  Widget build(BuildContext context) => Panel([
    title('Что сейчас поможет?'),
    Wrap(
      spacing: 6,
      children: [
        for (final e in care.entries)
          FilterChip(
            label: Text(e.value),
            selected: selected.contains(e.key),
            onSelected: (_) => toggle(e.key),
          ),
      ],
    ),
    gap,
    const Text('Пожелания попадут в код только с вашего разрешения.'),
  ]);
}
