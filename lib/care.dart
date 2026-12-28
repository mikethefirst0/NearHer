import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'style.dart';
import 'handbook.dart';
import 'feel.dart';

const ideas = {
  'pms': (
    'Когда хочется меньше нагрузки',
    'Предложите перенести одно дело или взять его на себя. Не объясняйте чувства другого человека ПМС.',
    'Можно заранее договориться о тихом вечере. Если прикосновения неприятны, близостью может быть просто время рядом.',
  ),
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

const prompts = {
  'menstrual': (
    'Мне сейчас хочется отдохнуть. Можешь взять на себя ужин?',
    'Принести что-нибудь или дать тебе отдохнуть?',
  ),
  'follicular': (
    'Мне хочется куда-нибудь выбраться. Что тебе интересно?',
    'Хочешь прогуляться или лучше останемся дома?',
  ),
  'ovulation': (
    'Давай обсудим, что сейчас приятно каждому из нас.',
    'Можно тебя обнять?',
  ),
  'luteal': (
    'Давай сегодня оставим планы открытыми.',
    'Как сделать этот вечер легче для тебя?',
  ),
  'pms': (
    'Мне сейчас важно, чтобы меня выслушали без советов.',
    'Тебе сейчас больше поможет разговор или немного тишины?',
  ),
  'unknown': (
    'Я пока не знаю, чего хочу. Давай вернёмся к этому позже.',
    'Как тебе хотелось бы провести время сегодня?',
  ),
};

class Guide extends StatelessWidget {
  const Guide(this.phase, {super.key, this.partner = false});
  final bool partner;
  final String phase;
  @override
  Widget build(BuildContext context) {
    final active = ideas.containsKey(phase) ? phase : 'unknown';
    return Panel([
      helpTitle(
        'Близость и поддержка',
        HelpSection.care,
        'Разговор в паре и близость',
      ),
      const Text(
        'Фаза не определяет желание. Важнее то, что вы оба чувствуете сейчас.',
      ),
      for (final k in [
        active,
        ...ideas.keys.where((e) => e != active && e != 'unknown'),
      ])
        ExpansionTile(
          key: ValueKey('guide-$k'),
          tilePadding: EdgeInsets.zero,
          maintainState: false,
          title: Text(
            k == 'unknown'
                ? 'Без привязки к фазе'
                : k == 'pms'
                ? 'Если есть симптомы ПМС'
                : phases[k]!,
          ),
          subtitle: Text(ideas[k]!.$1),
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.chat_bubble_outline),
              title: Text(
                partner
                    ? 'Как предложить поддержку'
                    : 'Как сказать о своих желаниях',
              ),
              subtitle: Text('«${partner ? prompts[k]!.$2 : prompts[k]!.$1}»'),
            ),
            if (partner) ...[Text(ideas[k]!.$2), gap],
            Text(ideas[k]!.$3),
            gap,
          ],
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
    'Как говорить о предпочтениях',
    'По очереди закончите фразы «Мне приятно, когда…» и «Сейчас я не хочу…». Не требуйте взаимности и не спорьте с ответом.',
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
    required this.reset,
  });
  final VoidCallback reset;
  final String day;
  final Set<String> actions, answers;
  final ValueChanged<String> log, answer;
  @override
  State<CarePath> createState() => _CarePathState();
}

class _CarePathState extends State<CarePath> {
  bool open = true;
  late int index =
      quiz.indexed
          .where((item) => !widget.answers.contains('${item.$1}'))
          .firstOrNull
          ?.$1 ??
      0;
  int? picked;
  String? feedback;
  Future<void> confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Начать путь заново?'),
        content: const Text(
          'Сбросятся отметки пути и ответы. Главы будут открываться заново. Открытые карточки, избранное, дневник и связь сохранятся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Оставить как есть'),
          ),
          TextButton(
            onPressed: () {
              Feel.warning();
              Navigator.pop(ctx, true);
            },
            child: const Text('Сбросить путь'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    widget.reset();
    setState(() {
      picked = null;
      index = 0;
      feedback = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = availableLessons(widget.actions, widget.answers);
    final q = quiz[index];
    return Column(
      children: [
        Panel([
          Row(
            children: [
              Expanded(child: title('Путь заботы')),
              const HelpLink(HelpSection.care, 'Путь заботы'),
              IconButton(
                tooltip: tr(
                  open ? 'Свернуть путь заботы' : 'Развернуть путь заботы',
                ),
                onPressed: () => setState(() => open = !open),
                icon: AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: const Icon(Icons.expand_more),
                ),
              ),
            ],
          ),
          if (!open) Text('Доступно глав: $unlocked из ${lessons.length}'),
          if (open) ...[
            const Text(
              'Можно отметить то, что было уместно. Новый день практики открывает идеи заботы. Дни не обязательно должны идти подряд.',
            ),
            gap,
            for (final (i, name) in practices.indexed)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(name),
                value: widget.actions.contains('${widget.day}:$i'),
                onChanged: (value) {
                  widget.log('${widget.day}:$i');
                  setState(
                    () => feedback = value == true
                        ? 'Отмечено только у вас. Партнёру ничего не отправлено.'
                        : 'Отметка снята.',
                  );
                },
              ),
            if (feedback != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  feedback!,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ], tint: true),
        if (open)
          Panel([
            helpTitle(
              'Ситуация для размышления',
              HelpSection.care,
              'Следующая ситуация',
            ),
            Text(
              'Ситуация ${index + 1} из ${quiz.length}',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            gap,
            Text(q.$1),
            gap,
            for (final (i, text) in q.$2.indexed)
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: picked == i
                      ? Theme.of(context).colorScheme.secondaryContainer
                      : null,
                  foregroundColor: picked == i
                      ? Theme.of(context).colorScheme.onSecondaryContainer
                      : null,
                ),
                onPressed: () {
                  setState(() => picked = i);
                },
                child: Text(text, textAlign: TextAlign.center),
              ),
            if (picked != null) ...[
              gap,
              Semantics(liveRegion: true, child: Text(q.$3)),
              TextButton(
                onPressed: () {
                  widget.answer('$index');
                  setState(() {
                    index = (index + 1) % quiz.length;
                    picked = null;
                  });
                },
                child: const Text('Следующая ситуация'),
              ),
            ],
          ]),
        if (open)
          Panel([
            title('Для двоих'),
            Text('Доступно глав: $unlocked из ${lessons.length}'),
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
            if (widget.actions.isNotEmpty || widget.answers.isNotEmpty)
              TextButton(
                onPressed: confirmReset,
                child: const Text('Начать путь заново'),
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
            onSelected: Feel.tick((_) => toggle(e.key)),
          ),
      ],
    ),
    gap,
    const Text('Пожелания попадут в код только с вашего разрешения.'),
  ]);
}
