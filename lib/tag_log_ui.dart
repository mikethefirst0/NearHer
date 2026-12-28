import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';
import 'style.dart';

import 'cycle.dart';
import 'diary.dart';
import 'discoveries.dart' show plural;
import 'journal.dart';
import 'tag_log.dart';
import 'weekly.dart' show cycleDayOn, phaseOn;
import 'feel.dart';

const _tagForms = ('метка', 'метки', 'меток');
const _dayForms = ('день', 'дня', 'дней');

class TagsPage extends StatefulWidget {
  const TagsPage(this.j, this.today, this.change, {super.key});

  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;

  @override
  State<TagsPage> createState() => _TagsPageState();
}

class _TagsPageState extends State<TagsPage> {
  /// Number of days to count back; `null` means all time.
  int? _span;
  bool _saved = false;

  Journal get j => widget.j;

  void update(VoidCallback action) => setState(() => widget.change(action));

  Future<void> fillToday() async {
    final key = iso(widget.today);
    final before = jsonEncode(j.entries[key]);
    if (_saved) setState(() => _saved = false);
    await editDay(context, j, widget.today, widget.change);
    if (!mounted) return;
    setState(() => _saved = jsonEncode(j.entries[key]) != before);
  }

  Future<void> openDay(DateTime day) async {
    if (_saved) setState(() => _saved = false);
    await editDay(context, j, day, widget.change);
    if (mounted) setState(() {});
  }

  void removeTag(DateTime day, String label) {
    final key = iso(day);
    final current = j.entries[key];
    if (current == null) return;
    final before = Map<String, dynamic>.from(current);
    final next = entryWithoutTag(before, label);
    if (jsonEncode(next) == jsonEncode(before)) return;
    update(() => j.record(key, next));
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Метка снята только с этого дня'),
          action: SnackBarAction(
            label: tr('Вернуть'),
            onPressed: () => update(() => j.record(key, before)),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final all = TagInsights(j, widget.today);
    final insights = _span == null
        ? all
        : TagInsights(j, widget.today, span: _span);
    final rhythm = j.rhythm(widget.today);
    return Scaffold(
      appBar: AppBar(title: const Text('Мои метки')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: ListView(
              key: const ValueKey('tags-scroll'),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                _spanChips(),
                gap,
                if (all.empty)
                  _emptyAll(context)
                else if (insights.empty)
                  _emptyPeriod(context)
                else ...[
                  FilledButton.icon(
                    key: const ValueKey('tags-fill'),
                    onPressed: fillToday,
                    icon: const Icon(Icons.edit_calendar_outlined),
                    label: const Text('Записать сегодняшний день'),
                  ),
                  if (_saved) _savedNotice(context),
                  gap,
                  _summary(context, insights),
                  for (final stat in insights.tags)
                    _tagTile(context, stat, rhythm),
                  const Text(
                    'Список собран из ваших записей на этом устройстве. Снятие отметки меняет только выбранный день.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _spanChips() {
    const options = <(String, int?, String)>[
      ('За 30 дней', 30, 'tags-span-last30'),
      ('За 90 дней', 90, 'tags-span-last90'),
      ('Всё время', null, 'tags-span-all'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (label, span, key) in options)
          ChoiceChip(
            key: ValueKey(key),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            label: Text(label),
            selected: _span == span,
            onSelected: Feel.tick(
              (_) => setState(() {
                _span = span;
                _saved = false;
              }),
            ),
          ),
      ],
    );
  }

  Widget _savedNotice(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, size: 20, color: c.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Запись сохранена',
              key: const ValueKey('tags-saved'),
              style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyAll(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel(tint: true, [
      Center(child: Icon(Icons.label_outline, size: 44, color: c.primary)),
      gap,
      title('Пока нет меток'),
      const Text(
        'Добавляйте свои метки в дневнике, например «прогулка», «кофе» или «болит голова». Здесь будет видно, как часто они повторяются и в какие дни.',
      ),
      gap,
      FilledButton.icon(
        key: const ValueKey('tags-fill'),
        onPressed: fillToday,
        icon: const Icon(Icons.edit_calendar_outlined),
        label: const Text('Заполнить сегодняшний день'),
      ),
      if (_saved) _savedNotice(context),
    ]);
  }

  Widget _emptyPeriod(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel(tint: true, [
      Center(
        child: Icon(Icons.filter_alt_off_outlined, size: 44, color: c.primary),
      ),
      gap,
      title('За этот период меток нет'),
      const Text(
        'Записи с метками есть, но не в выбранном периоде. Покажите всё время или выберите другой период.',
      ),
      gap,
      FilledButton(
        key: const ValueKey('tags-show-all'),
        onPressed: () => setState(() => _span = null),
        child: const Text('Показать всё время'),
      ),
    ]);
  }

  Widget _summary(BuildContext context, TagInsights insights) {
    return Panel(tint: true, [
      title('Частота меток'),
      Text(
        '${insights.tags.length} ${plural(insights.tags.length, _tagForms)} · ${insights.daysWithTags} ${plural(insights.daysWithTags, _dayForms)}',
        key: const ValueKey('tags-summary'),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      const Text(
        'Частота — это ваши наблюдения, а не диагноз: она помогает заметить, с чем совпадают метки.',
      ),
    ]);
  }

  Widget _tagTile(BuildContext context, TagStat stat, Rhythm rhythm) {
    final lower = stat.label.toLowerCase();
    return Panel([
      ExpansionTile(
        key: ValueKey('tag-$lower'),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Plain(
          stat.label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${stat.count} ${plural(stat.count, _tagForms)} · последний раз ${displayDay(iso(stat.last))}',
        ),
        children: [
          for (final day in stat.days.reversed)
            _dayRow(context, stat, day, rhythm),
        ],
      ),
    ]);
  }

  Widget _dayRow(
    BuildContext context,
    TagStat stat,
    DateTime day,
    Rhythm rhythm,
  ) {
    final c = Theme.of(context).colorScheme;
    final lower = stat.label.toLowerCase();
    final isoDay = iso(day);
    final n = cycleDayOn(day, rhythm);
    final phase = phases[phaseOn(day, rhythm)] ?? phases['unknown'];
    return Row(
      children: [
        Expanded(
          child: InkWell(
            key: ValueKey('tag-day-$lower-$isoDay'),
            onTap: () => openDay(day),
            borderRadius: BorderRadius.circular(12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayDay(isoDay),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (n != null)
                      Text(
                        'День цикла $n · $phase',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: c.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        IconButton(
          key: ValueKey('tag-remove-$lower-$isoDay'),
          tooltip: tr('Снять метку'),
          onPressed: () => removeTag(day, stat.label),
          icon: const Icon(Icons.close_rounded),
        ),
      ],
    );
  }
}
