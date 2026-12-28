import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'journal.dart';
import 'planning.dart';
import 'style.dart';
import 'support_data.dart';
import 'feel.dart';

class SupportDeck extends StatefulWidget {
  const SupportDeck(this.items, this.visibility, {super.key});
  final List<SupportIdea> items;
  final void Function(String, bool) visibility;
  @override
  State<SupportDeck> createState() => _DeckState();
}

class _DeckState extends State<SupportDeck> {
  String? current;
  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();
    final item = items.where((e) => e.id == current).firstOrNull ?? items.first;
    final next = items[(items.indexOf(item) + 1) % items.length];
    final color = Theme.of(context).colorScheme.primary;
    return Panel([
      Row(
        children: [
          Icon(Icons.lightbulb_outline, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              item.partner ? 'Идея для поддержки' : 'Идея на сегодня',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: color),
            ),
          ),
          IconButton(
            tooltip: tr('Скрыть эту идею'),
            icon: const Icon(Icons.visibility_off_outlined, size: 20),
            onPressed: () {
              final restore = widget.visibility;
              current = next.id;
              restore(item.id, true);
              ScaffoldMessenger.of(context)
                ..removeCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: const Text('Идея скрыта на этом устройстве'),
                    action: SnackBarAction(
                      label: tr('Вернуть'),
                      onPressed: () {
                        if (mounted) setState(() => current = item.id);
                        restore(item.id, false);
                      },
                    ),
                  ),
                );
            },
          ),
        ],
      ),
      AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        child: Column(
          key: ValueKey(item.id),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [title(item.title), Text(item.body)],
        ),
      ),
      if (items.length > 1)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => current = next.id),
            icon: const Icon(Icons.refresh),
            label: const Text('Другая идея'),
          ),
        ),
    ]);
  }
}

class WarmNote extends StatefulWidget {
  const WarmNote(this.notes, this.day, this.hide, {super.key});
  final List<String> notes;
  final DateTime day;
  final VoidCallback hide;
  @override
  State<WarmNote> createState() => _WarmNoteState();
}

class _WarmNoteState extends State<WarmNote> {
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final list = widget.notes.isEmpty ? messages : widget.notes;
    final i =
        (widget.day.difference(DateTime.utc(1900)).inDays.abs() + offset) %
        list.length;
    return Row(
      children: [
        Expanded(
          child: Text(
            list[i],
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (list.length > 1)
          IconButton(
            tooltip: tr('Другая фраза'),
            onPressed: () => setState(() => offset++),
            icon: const Icon(Icons.refresh),
          ),
        IconButton(
          tooltip: tr('Скрыть до завтра'),
          onPressed: widget.hide,
          icon: const Icon(Icons.close),
        ),
      ],
    );
  }
}

class SupportOptions extends StatefulWidget {
  const SupportOptions(this.j, this.change, {super.key});
  final Journal j;
  final ValueChanged<VoidCallback> change;
  @override
  State<SupportOptions> createState() => _OptionsState();
}

class _OptionsState extends State<SupportOptions> {
  Journal get j => widget.j;
  void apply(VoidCallback action) {
    widget.change(action);
    if (mounted) setState(() {});
  }

  Future<void> edit([String? before]) async {
    var text = before ?? '';
    final form = GlobalKey<FormState>();
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Фраза для себя'),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: TextFormField(
              initialValue: text,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              maxLength: 140,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: tr('Например: «Мне можно не спешить»'),
              ),
              onChanged: (s) => text = s.trim(),
              validator: (_) {
                if (text.isEmpty) return 'Введите фразу';
                if (j.notes.any(
                  (e) => e != before && e.toLowerCase() == text.toLowerCase(),
                )) {
                  return 'Такая фраза уже есть';
                }
                return null;
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, text);
            },
            child: Text(before == null ? 'Добавить' : 'Сохранить'),
          ),
        ],
      ),
    );
    if (!mounted || value == null) return;
    apply(() {
      if (before == null) {
        j.notes.add(value);
      } else {
        final index = j.notes.indexOf(before);
        if (index >= 0) j.notes[index] = value;
      }
    });
  }

  Future<void> remove(String note) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить фразу?'),
        content: Plain(note),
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
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) apply(() => j.notes.remove(note));
  }

  @override
  Widget build(BuildContext context) {
    final partner = j.partner == true;
    final hidden = supportCatalog
        .where((e) => e.partner == partner && j.hiddenIdeas.contains(e.id))
        .toList();
    final key = iso(DateTime.now());
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: const Text('Карточки поддержки'),
      subtitle: Text(
        '${partner ? "Для партнёра" : "Для себя"} · Скрыто: ${hidden.length}',
      ),
      children: [
        const ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.lock_outline),
          title: Text('Личные настройки'),
          subtitle: Text(
            'Выбор карточек и ваши фразы не входят в сводку партнёра.',
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Показывать идеи на сегодня'),
          value: partner ? j.partnerIdeas : j.ownerIdeas,
          onChanged: (v) => apply(() {
            if (partner) {
              j.partnerIdeas = v;
            } else {
              j.ownerIdeas = v;
            }
          }),
        ),
        if (hidden.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text('Скрытые идеи · ${hidden.length}'),
            children: [
              for (final item in hidden)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.title),
                  trailing: IconButton(
                    tooltip: tr('Вернуть идею'),
                    icon: const Icon(Icons.undo),
                    onPressed: () => apply(() => j.hiddenIdeas.remove(item.id)),
                  ),
                ),
              if (hidden.length > 1)
                TextButton(
                  onPressed: () => apply(
                    () => j.hiddenIdeas.removeAll(hidden.map((e) => e.id)),
                  ),
                  child: const Text('Вернуть все идеи'),
                ),
            ],
          ),
        if (!partner) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Подсказки по самочувствию'),
            value: j.guidance,
            onChanged: (v) => apply(() => j.guidance = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Слова для себя'),
            subtitle: const Text(
              'При отметках «Мало сил» или «Болит живот». Без личных фраз используются стандартные.',
            ),
            value: j.warmNotes,
            onChanged: (v) => apply(() => j.warmNotes = v),
          ),
          if (j.hiddenNotes.contains(key))
            TextButton(
              onPressed: () => apply(() => j.hiddenNotes.remove(key)),
              child: const Text('Вернуть фразу на сегодня'),
            ),
          for (final note in j.notes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Plain(note),
              onTap: () => edit(note),
              leading: const Icon(Icons.edit_outlined),
              trailing: IconButton(
                tooltip: tr('Убрать фразу'),
                icon: const Icon(Icons.close),
                onPressed: () => remove(note),
              ),
            ),
          TextButton.icon(
            onPressed: () => edit(),
            icon: const Icon(Icons.favorite_outline),
            label: const Text('Добавить слова поддержки'),
          ),
        ],
      ],
    );
  }
}
