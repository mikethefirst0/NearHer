import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'care_collection.dart';
import 'journal.dart';
import 'style.dart';
import 'intimacy.dart';
import 'feel.dart';

class CareHub extends StatelessWidget {
  const CareHub(this.j, this.change, {super.key});
  final Journal j;
  final ValueChanged<VoidCallback> change;
  @override
  Widget build(BuildContext context) {
    final book = j.collection;
    return Panel([
      ListTile(
        key: const ValueKey('open-ideas'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.collections_bookmark_outlined),
        title: const Text('Идеи заботы'),
        subtitle: Text(
          'Открыто: ${book.count} из ${pairIdeas.length} · В избранном: ${book.saved.length}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => IdeaLibrary(j, change)),
        ),
      ),
      if (!j.discreet) ...[
        const Divider(height: 8),
        ListTile(
          key: const ValueKey('open-intimacy'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.favorite_border),
          title: const Text('Секс и близость'),
          subtitle: const Text('Желание, комфорт и защита'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => IntimacyPage(partner: j.partner == true),
            ),
          ),
        ),
      ],
    ], tint: true);
  }
}

class IdeaLibrary extends StatefulWidget {
  const IdeaLibrary(this.j, this.change, {super.key, this.focus});
  final Journal j;
  final ValueChanged<VoidCallback> change;
  final String? focus;
  @override
  State<IdeaLibrary> createState() => _LibraryState();
}

class _LibraryState extends State<IdeaLibrary> {
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  CareCollection get book => widget.j.collection;
  int filter = 0;
  late String? focus = widget.focus;
  List<PairIdea> get pool => book.visible
      .where(
        (item) => switch (filter) {
          1 => book.saved.contains(item.id),
          2 => book.tried.contains(item.id),
          _ => true,
        },
      )
      .toList();
  void choose(int index) {
    final cards = pool;
    if (cards.isEmpty) return;
    setState(() => focus = cards[index % cards.length].id);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void toggle(PairIdea item, bool favorite) {
    final before = book.count;
    widget.change(
      () => book.toggle(
        item.id,
        favorite: favorite,
        practiceCount: widget.j.careCredit,
      ),
    );
    setState(() => focus = item.id);
    if (book.count > before) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            actionOverflowThreshold: 0.22,
            content: const Text('Открылись две новые идеи'),
            action: SnackBarAction(
              label: tr('Открыть'),
              onPressed: () {
                if (mounted) {
                  if (scroll.hasClients) scroll.jumpTo(0);
                  setState(() {
                    filter = 0;
                    focus = pairIdeas[before].id;
                  });
                }
              },
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = pool;
    final index = items
        .indexWhere((item) => item.id == focus)
        .clamp(0, items.length);
    final item = items.isEmpty ? null : items[index];
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        actions: const [HelpButton(HelpSection.care)],
        title: const Text('Идеи заботы'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 24),
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    for (final (i, label) in [
                      'Все',
                      'Избранное',
                      'Пробовали',
                    ].indexed)
                      ChoiceChip(
                        key: ValueKey('ideas-filter-$i'),
                        label: Text(label),
                        selected: filter == i,
                        showCheckmark: false,
                        onSelected: Feel.tick(
                          (_) => setState(() {
                            filter = i;
                            focus = null;
                          }),
                        ),
                      ),
                  ],
                ),
                gap,
                if (item == null)
                  Panel([
                    title(
                      filter == 1
                          ? 'Пока нет избранных идей'
                          : 'Здесь будут ваши отметки',
                    ),
                    Text(
                      filter == 1 ? 'Сохраните идею значком закладки.' : 'Отмечайте только то, что действительно попробовали. Это необязательно.',
                    ),
                    TextButton(
                      onPressed: () => setState(() => filter = 0),
                      child: const Text('Ко всем идеям'),
                    ),
                  ])
                else ...[
                  Panel([
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Идея ${index + 1} из ${items.length}',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('idea-favorite'),
                          tooltip: tr(
                            book.saved.contains(item.id)
                                ? 'Убрать из избранного'
                                : 'В избранное',
                          ),
                          onPressed: () => toggle(item, true),
                          icon: Icon(
                            book.saved.contains(item.id)
                                ? Icons.bookmark
                                : Icons.bookmark_border,
                          ),
                        ),
                      ],
                    ),
                    AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 190),
                      child: Column(
                        key: ValueKey(item.id),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Semantics(liveRegion: true, child: title(item.title)),
                          Text(item.action),
                          gap,
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: c.surface.withValues(alpha: .7),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                '«${item.phrase}»',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    gap,
                    Row(
                      children: [
                        IconButton(
                          tooltip: tr('Предыдущая идея'),
                          onPressed: items.length < 2
                              ? null
                              : () => choose(index - 1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            key: const ValueKey('idea-tried'),
                            onPressed: () => toggle(item, false),
                            icon: Icon(
                              book.tried.contains(item.id)
                                  ? Icons.check_circle
                                  : Icons.circle_outlined,
                            ),
                            label: Text(
                              book.tried.contains(item.id)
                                  ? 'Отмечено'
                                  : 'Попробовали',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: tr('Следующая идея'),
                          onPressed: items.length < 2
                              ? null
                              : () => choose(index + 1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                  ], tint: true),
                ],
                Panel([
                  title(
                    book.count == pairIdeas.length
                        ? 'Вся коллекция доступна'
                        : 'Открыто ${book.count} из ${pairIdeas.length}',
                  ),
                  if (book.count < pairIdeas.length) ...[
                    Text(
                      'Дальше: «${pairIdeas[book.count].title}» и «${pairIdeas[book.count + 1].title}».',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.j.partner == true
                          ? 'Две идеи открываются за новую опробованную карточку, день практики или разобранную ситуацию. Не нужно заниматься каждый день.'
                          : 'Попробуйте любую новую идею и отметьте её. Откроются ещё две. Перерывы ничего не меняют.',
                    ),
                    TextButton(
                      onPressed: () {
                        widget.change(() => book.free = true);
                        setState(() {});
                      },
                      child: const Text('Открыть всё без заданий'),
                    ),
                  ],
                  const Text(
                    'Отметки и избранное не входят в сводку партнёра. Это не оценка отношений.',
                  ),
                ]),
                if (items.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Выбрать по названию'),
                    children: [
                      for (final (i, entry) in items.indexed)
                        ListTile(
                          title: Text(entry.title),
                          selected: index == i,
                          onTap: () {
                            choose(i);
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
