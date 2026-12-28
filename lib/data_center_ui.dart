import 'package:material_ui/material_ui.dart' hide Text;

import 'cycle.dart';
import 'data_center.dart';
import 'discoveries.dart' show Forms, plural;
import 'journal.dart';
import 'lang.dart';
import 'style.dart';
import 'feel.dart';

enum _PeriodPreset { last30, last90, all, custom }

const _presetLabels = {
  _PeriodPreset.last30: 'За 30 дней',
  _PeriodPreset.last90: 'За 90 дней',
  _PeriodPreset.all: 'Всё время',
  _PeriodPreset.custom: 'Свой диапазон',
};

const _units = <DataKind, Forms>{
  DataKind.diary: ('день с записью', 'дня с записями', 'дней с записями'),
  DataKind.cycle: ('отметка', 'отметки', 'отметок'),
  DataKind.mood: ('день', 'дня', 'дней'),
  DataKind.habits: ('отметка', 'отметки', 'отметок'),
  DataKind.plans: ('событие', 'события', 'событий'),
  DataKind.ferritin: ('запись', 'записи', 'записей'),
  DataKind.meds: ('запись', 'записи', 'записей'),
  DataKind.pair: ('запись', 'записи', 'записей'),
  DataKind.visit: ('запись', 'записи', 'записей'),
};
const _records = ('запись', 'записи', 'записей');

class DataCenterPage extends StatefulWidget {
  const DataCenterPage(this.j, this.today, this.change, {super.key});

  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;

  @override
  State<DataCenterPage> createState() => _DataCenterPageState();
}

class _DataCenterPageState extends State<DataCenterPage> {
  _PeriodPreset _preset = _PeriodPreset.last30;
  late final TextEditingController _from;
  late final TextEditingController _to;
  final ScrollController _scroll = ScrollController();
  final Set<DataKind> _selected = {};
  DataUndo? _undo;
  int? _removedCount;
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    final start = iso(civil(widget.today).subtract(const Duration(days: 29)));
    _from = TextEditingController(text: start);
    _to = TextEditingController(text: iso(widget.today));
  }

  @override
  void dispose() {
    _scroll.dispose();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  (DataPeriod?, String?) _resolvePeriod() {
    switch (_preset) {
      case _PeriodPreset.last30:
        return (DataPeriod.lastDays(widget.today, 30), null);
      case _PeriodPreset.last90:
        return (DataPeriod.lastDays(widget.today, 90), null);
      case _PeriodPreset.all:
        return (const DataPeriod(), null);
      case _PeriodPreset.custom:
        try {
          final from = date(_from.text.trim());
          final to = date(_to.text.trim());
          if (from.isAfter(to)) {
            return (null, 'Начало диапазона позже конца');
          }
          return (DataPeriod(from: from, to: to), null);
        } on FormatException {
          return (null, 'Укажите даты в формате ГГГГ-ММ-ДД');
        }
    }
  }

  void _resetRange() {
    setState(() {
      _preset = _PeriodPreset.last30;
      _from.text = iso(civil(widget.today).subtract(const Duration(days: 29)));
      _to.text = iso(widget.today);
    });
  }

  String _countText(DataKind kind, int count) =>
      '$count ${plural(count, _units[kind]!)}';

  String _recordCount(int count) => '$count ${plural(count, _records)}';

  String _sizeLabel(int bytes) {
    if (bytes < 1024) return '$bytes ${tr('Б')}';
    return '${comma((bytes / 1024).toStringAsFixed(1))} ${tr('КБ')}';
  }

  Future<void> _confirmDelete(DataPeriod period, DataPreview preview) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить выбранные данные?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final item in preview.items)
                _fact(
                  dataKindLabels[item.kind]!,
                  _countText(item.kind, item.count),
                ),
              gap,
              const Text(
                'Остальные данные и настройки останутся. Пока экран открыт, удаление можно вернуть кнопкой «Вернуть».',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            key: const ValueKey('data-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () {
              Feel.warning();
              Navigator.pop(ctx, true);
            },
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final kinds = Set<DataKind>.from(preview.items.map((item) => item.kind));
    final undo = DataUndo.capture(widget.j, kinds);
    var removed = 0;
    widget.change(() {
      removed = deleteData(widget.j, kinds, period);
    });
    if (!mounted) return;
    setState(() {
      _undo = undo;
      _removedCount = removed;
      _restored = false;
      _selected.clear();
    });
    // The result panel is added at the top, while the delete button sits at
    // the bottom of a long page; return to the top so success stays visible.
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _undoLast() {
    final undo = _undo;
    if (undo == null) return;
    widget.change(() => undo.restore(widget.j));
    setState(() {
      _undo = null;
      _removedCount = null;
      _restored = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.j;
    final (period, error) = _resolvePeriod();
    final all = previewData(j, DataKind.values.toSet(), const DataPeriod());
    final preview = period == null || _selected.isEmpty
        ? const DataPreview([])
        : previewData(j, _selected, period);
    return Scaffold(
      appBar: AppBar(title: const Text('Центр управления данными')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: SingleChildScrollView(
              key: const ValueKey('data-scroll'),
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_removedCount != null || _restored) _resultPanel(context),
                  if (all.empty)
                    _noDataPanel(context)
                  else ...[
                    _overview(context, all),
                    _selection(context, period, error),
                    _previewPanel(context, period, error, preview),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fact(String label, String value, {Key? key}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 2,
        children: [
          Text(label),
          Text(
            value,
            key: key,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  Widget _resultPanel(BuildContext context) {
    final restored = _restored;
    return Panel([
      title(restored ? 'Данные восстановлены' : 'Удаление завершено'),
      if (restored)
        const Text('Удалённые записи вернулись на место.')
      else ...[
        _fact(
          'Удалено',
          _recordCount(_removedCount!),
          key: const ValueKey('data-removed'),
        ),
        const Text('Остальные данные и настройки не изменились.'),
      ],
      if (_undo != null) ...[
        gap,
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('data-undo'),
            onPressed: _undoLast,
            icon: const Icon(Icons.undo_rounded),
            label: const Text('Вернуть'),
          ),
        ),
      ],
    ], tint: true);
  }

  Widget _noDataPanel(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    if (_undo != null) {
      return Panel([
        title('Записей не осталось'),
        const Text(
          'Все записи из отмеченных категорий удалены. Их можно вернуть кнопкой выше, пока экран открыт.',
        ),
      ]);
    }
    return Panel([
      Center(
        child: Icon(Icons.inventory_2_outlined, size: 44, color: c.primary),
      ),
      gap,
      title('Пока нечего удалять'),
      const Text(
        'Когда появятся записи в дневнике, календаре, ферритине или разделе «Пара», здесь можно будет посмотреть их состав и выборочно удалить.',
      ),
      gap,
      FilledButton.icon(
        key: const ValueKey('data-back'),
        onPressed: () => Navigator.maybePop(context),
        icon: const Icon(Icons.arrow_back_rounded),
        label: const Text('Вернуться в настройки'),
      ),
    ], tint: true);
  }

  Widget _overview(BuildContext context, DataPreview all) {
    return Panel([
      title('Что хранится на устройстве'),
      for (final item in all.items)
        _fact(dataKindLabels[item.kind]!, _countText(item.kind, item.count)),
      _fact(
        'Размер журнала',
        _sizeLabel(dataSizeBytes(widget.j)),
        key: const ValueKey('data-size'),
      ),
      const SizedBox(height: 8),
      const Text(
        'Здесь удаляются только записи наблюдений. Настройки и тексты поддержки остаются.',
      ),
    ], tint: true);
  }

  Widget _selection(BuildContext context, DataPeriod? period, String? error) {
    final c = Theme.of(context).colorScheme;
    return Panel([
      title('Что удалить'),
      const Text(
        'Отметьте категории и период. До удаления покажем точный состав.',
      ),
      gap,
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final preset in _PeriodPreset.values)
            ChoiceChip(
              key: ValueKey('data-period-${preset.name}'),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              label: Text(_presetLabels[preset]!),
              selected: _preset == preset,
              onSelected: Feel.tick((_) => setState(() => _preset = preset)),
            ),
        ],
      ),
      if (_preset == _PeriodPreset.custom) ...[
        gap,
        TextField(
          key: const ValueKey('data-range-from'),
          controller: _from,
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            labelText: tr('С даты'),
            hintText: tr('ГГГГ-ММ-ДД'),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('data-range-to'),
          controller: _to,
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            labelText: tr('По дату'),
            hintText: tr('ГГГГ-ММ-ДД'),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
      if (error != null) ...[
        gap,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: c.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                error,
                key: const ValueKey('data-range-error'),
                style: TextStyle(color: c.error),
              ),
            ),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('data-range-reset'),
            onPressed: _resetRange,
            child: const Text('Сбросить диапазон'),
          ),
        ),
      ],
      const Divider(height: 24),
      for (final kind in DataKind.values)
        CheckboxListTile(
          key: ValueKey('data-kind-${kind.name}'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          isThreeLine: true,
          title: Text(dataKindLabels[kind]!),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(dataKindHints[kind]!),
              if (period != null)
                Text(_countText(kind, dataKindCount(widget.j, kind, period))),
            ],
          ),
          value: _selected.contains(kind),
          onChanged: (value) => setState(() {
            if (value == true) {
              _selected.add(kind);
            } else {
              _selected.remove(kind);
            }
          }),
        ),
    ]);
  }

  Widget _previewPanel(
    BuildContext context,
    DataPeriod? period,
    String? error,
    DataPreview preview,
  ) {
    final c = Theme.of(context).colorScheme;
    if (error != null) {
      return Panel([
        title('Предпросмотр'),
        const Text('Исправьте диапазон, чтобы увидеть точный состав удаления.'),
      ]);
    }
    if (_selected.isEmpty) {
      return Panel([
        title('Предпросмотр'),
        const Text('Отметьте хотя бы одну категорию.'),
      ]);
    }
    if (preview.empty) {
      return Panel([
        title('Предпросмотр'),
        const Text('В выбранном периоде нет подходящих записей.'),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('data-choose-all'),
            onPressed: () => setState(() => _preset = _PeriodPreset.all),
            child: const Text('Выбрать всё время'),
          ),
        ),
      ]);
    }
    return Panel([
      title('Предпросмотр'),
      for (final item in preview.items)
        _fact(
          dataKindLabels[item.kind]!,
          _countText(item.kind, item.count),
          key: ValueKey('data-preview-${item.kind.name}'),
        ),
      const Divider(height: 20),
      _fact(
        'Всего',
        _recordCount(preview.total),
        key: const ValueKey('data-preview-total'),
      ),
      gap,
      const Text(
        'Будут удалены только отмеченные данные. Остальные записи и настройки останутся.',
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        key: const ValueKey('data-delete'),
        style: FilledButton.styleFrom(
          backgroundColor: c.error,
          foregroundColor: c.onError,
        ),
        onPressed: period == null
            ? null
            : () => _confirmDelete(period, preview),
        icon: const Icon(Icons.delete_outline),
        label: const Text('Удалить выбранное'),
      ),
    ]);
  }
}
