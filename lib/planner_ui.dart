import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'package:share_plus/share_plus.dart';

import 'style.dart';
import 'cycle.dart';
import 'planning.dart';
import 'feel.dart';

Future<void> sendText(
  BuildContext context,
  String text, {
  bool translate = true,
}) async {
  try {
    await SharePlus.instance.share(
      ShareParams(text: translate ? tr(text) : text),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Не удалось открыть меню отправки.')),
      );
    }
  }
}

Future<DateTime?> chooseDate(
  BuildContext context,
  DateTime today, [
  DateTime? current,
]) async {
  final start = current != null && current.isBefore(today) ? current : today;
  final day = await showDatePicker(
    context: context,
    firstDate: start,
    initialDate: current ?? today,
    lastDate: DateTime(today.year + 10, 12, 31),
  );
  return day == null ? null : civil(day);
}

class DateBook extends StatelessWidget {
  const DateBook(
    this.dates,
    this.today,
    this.change, {
    super.key,
    this.allowShare = true,
  });
  final bool allowShare;
  final Map<String, String> dates;
  final DateTime today;
  final ValueChanged<VoidCallback> change;
  Future<void> edit(BuildContext context, [String? old]) async {
    String name = old ?? '';
    DateTime? when = old == null ? null : date(dates[old]!);
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) => AlertDialog(
          title: Text(old == null ? 'Важная дата' : 'Изменить дату'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  maxLength: 40,
                  decoration: InputDecoration(
                    labelText: tr('Событие'),
                    errorText: trn(error),
                  ),
                  onChanged: (v) => name = v.trim(),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await chooseDate(ctx, today, when);
                    if (d != null && ctx.mounted) update(() => when = d);
                  },
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    when == null
                        ? 'Выбрать дату'
                        : '${pretty(when!)} ${when!.year}',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (name.isEmpty ||
                    when == null ||
                    dates.keys.any(
                      (k) => k != old && k.toLowerCase() == name.toLowerCase(),
                    )) {
                  update(() => error = 'Нужны дата и новое название');
                  return;
                }
                Feel.success();
                change(() {
                  if (old != null) dates.remove(old);
                  dates[name] = iso(when!);
                });
                Navigator.pop(ctx);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  void remove(BuildContext context, String name) {
    final value = dates[name];
    if (value == null) return;
    final messenger = ScaffoldMessenger.of(context);
    change(() => dates.remove(name));
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Событие удалено'),
          action: SnackBarAction(
            label: tr('Вернуть'),
            onPressed: () {
              if (dates.length < 3 && !dates.containsKey(name)) {
                change(() => dates[name] = value);
              }
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final all = [
      ...upcoming(dates, today),
      ...dates.entries.where((e) => date(e.value).isBefore(today)),
    ];
    return Panel([
      helpTitle('Важные даты', HelpSection.plan, 'Важные даты'),
      if (all.isEmpty)
        const Text(
          'Встреча, годовщина или поездка. До трёх событий на этом устройстве.',
        ),
      for (final e in all)
        SwipeDelete(
          key: ValueKey('date-swipe-${e.key}'),
          onDelete: () => remove(context, e.key),
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            title: Plain(e.key),
            subtitle: Text(
              '${pretty(date(e.value))} ${date(e.value).year} · ${relativeDay(date(e.value), today)}',
            ),
            onTap: () => edit(context, e.key),
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'share') {
                  await sendText(
                    context,
                    '${e.key} · ${pretty(date(e.value))} ${date(e.value).year}',
                  );
                }
                if (v == 'edit' && context.mounted) await edit(context, e.key);
                if (v == 'remove' && context.mounted) {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Убрать событие?'),
                      content: Plain(e.key),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Отмена'),
                        ),
                        TextButton(
                          onPressed: () {
                            Feel.warning();
                            Navigator.pop(ctx, true);
                          },
                          child: const Text('Убрать'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) {
                    change(() => dates.remove(e.key));
                  }
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(value: 'edit', child: Text('Изменить')),
                if (allowShare)
                  const PopupMenuItem(
                    value: 'share',
                    child: Text('Поделиться датой'),
                  ),
                const PopupMenuItem(value: 'remove', child: Text('Убрать')),
              ],
            ),
          ),
        ),
      if (dates.length < 3)
        TextButton.icon(
          onPressed: () => edit(context),
          icon: const Icon(Icons.add),
          label: const Text('Добавить событие'),
        ),
      if (all.isNotEmpty && allowShare)
        const Text(
          'Не входит в сводку. Отправить дату можно через меню события.',
        ),
    ]);
  }
}

class TripPage extends StatefulWidget {
  const TripPage(this.r, this.initial, this.packed, this.change, {super.key});
  final Rhythm r;
  final DateTime initial;
  final Set<String> packed;
  final ValueChanged<VoidCallback> change;
  @override
  State<TripPage> createState() => _TripState();
}

class _TripState extends State<TripPage> {
  late DateTime target = widget.initial;
  @override
  Widget build(BuildContext context) {
    final plan = Projection(widget.r);
    final p = plan.at(target);
    final key = iso(target);
    final count = essentials
        .where((e) => widget.packed.contains('$key:$e'))
        .length;
    return Scaffold(
      appBar: AppBar(
        actions: const [HelpButton(HelpSection.plan)],
        title: const Text('План на дату'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.date_range_outlined),
                label: Text(
                  '${pretty(target)} ${target.year} · ${relativeDay(target, widget.r.today)}',
                ),
                onPressed: () async {
                  final d = await chooseDate(context, widget.r.today, target);
                  if (d != null && mounted) setState(() => target = d);
                },
              ),
              gap,
              Panel([
                if (p == null) ...[
                  title('Без прогноза'),
                  Text(
                    widget.r.paused || widget.r.pausedOn(target)
                        ? 'Прогнозы приостановлены. Список остаётся доступен.'
                        : 'Проверьте даты последней менструации. Для оценки нужны актуальные записи.',
                  ),
                ] else ...[
                  title(phases[p.phase]!),
                  Text('Расчётный день цикла: ${p.day}'),
                  gap,
                  Text(tip(null, p.phase)),
                  gap,
                  const Text(
                    'Чем дальше дата, тем условнее оценка. Не для контрацепции.',
                  ),
                ],
              ], tint: true),
              Panel([
                title('В дорогу · $count из ${essentials.length}'),
                LinearProgressIndicator(
                  value: count / essentials.length,
                  minHeight: 5,
                  borderRadius: BorderRadius.circular(6),
                ),
                gap,
                for (final item in essentials)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item),
                    value: widget.packed.contains('$key:$item'),
                    onChanged: (_) {
                      widget.change(() {
                        if (!widget.packed.remove('$key:$item')) {
                          widget.packed.add('$key:$item');
                        }
                      });
                      setState(() {});
                    },
                  ),
                const Text(
                  'У каждой даты свой список. Отметки видны только вам.',
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

const reactions = [
  'Прочитал, обнимаю',
  'Помню про чай',
  'Желаю спокойного дня',
  'Напиши, когда тебе удобно',
];

class Replies extends StatelessWidget {
  const Replies({super.key});
  @override
  Widget build(BuildContext context) => Panel([
    helpTitle(
      'Ответить без лишних слов',
      HelpSection.plan,
      'Ответить без лишних слов',
    ),
    const Text('Выберите фразу, затем получателя. Отправится только текст.'),
    gap,
    Wrap(
      spacing: 6,
      children: [
        for (final text in reactions)
          ActionChip(
            label: Text(text),
            onPressed: () => sendText(context, text),
          ),
      ],
    ),
  ]);
}
