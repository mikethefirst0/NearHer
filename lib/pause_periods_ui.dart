import 'package:material_ui/material_ui.dart' hide Text;

import 'cycle.dart';
import 'journal.dart';
import 'lang.dart';
import 'style.dart';
import 'feel.dart';

class PausePeriodsPage extends StatefulWidget {
  PausePeriodsPage(this.j, this.change, {super.key, DateTime? today})
    : today = civil(today ?? DateTime.now());

  final Journal j;
  final ValueChanged<VoidCallback> change;
  final DateTime today;

  @override
  State<PausePeriodsPage> createState() => _PausePeriodsPageState();
}

class _PausePeriodsPageState extends State<PausePeriodsPage> {
  final _start = TextEditingController();
  final _end = TextEditingController();
  String? _error;
  bool _added = false;

  @override
  void initState() {
    super.initState();
    final now = iso(widget.today);
    _start.text = now;
    _end.text = now;
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  void _clearFeedback() {
    if (_error == null && !_added) return;
    setState(() {
      _error = null;
      _added = false;
    });
  }

  void _useToday() {
    final now = iso(widget.today);
    _start.text = now;
    _end.text = now;
    setState(() {
      _error = null;
      _added = false;
    });
  }

  void _add() {
    final DateTime start, end;
    try {
      start = date(_start.text.trim());
      end = date(_end.text.trim());
    } on FormatException {
      setState(() {
        _error = 'Укажите даты в формате ГГГГ-ММ-ДД';
        _added = false;
      });
      return;
    }
    if (end.isBefore(start)) {
      setState(() {
        _error = 'Конец периода не может быть раньше начала';
        _added = false;
      });
      return;
    }
    if (widget.j.pauseRanges.length >= maxPauseRanges) {
      setState(() {
        _error = 'Можно добавить не более 24 периодов';
        _added = false;
      });
      return;
    }
    final range = PauseRange(start, end);
    if (widget.j.pauseRanges.any((existing) => existing.overlaps(range))) {
      setState(() {
        _error = 'Этот период пересекается с уже добавленным';
        _added = false;
      });
      return;
    }
    var added = false;
    widget.change(() {
      added = widget.j.addPauseRange(range);
    });
    // A new period invalidates the undo snapshot of an earlier removal.
    if (added) ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() {
      _error = added ? null : 'Не удалось добавить период';
      _added = added;
    });
  }

  void _remove(int index) {
    final snapshot = List<PauseRange>.of(widget.j.pauseRanges);
    widget.change(() => widget.j.pauseRanges.removeAt(index));
    setState(() {
      _error = null;
      _added = false;
    });
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Период паузы удалён'),
          action: SnackBarAction(
            label: tr('Вернуть'),
            onPressed: () {
              if (!mounted) return;
              widget.change(() {
                widget.j.pauseRanges
                  ..clear()
                  ..addAll(snapshot);
              });
              setState(() {});
            },
          ),
        ),
      );
  }

  String _status(PauseRange range) {
    if (range.covers(widget.today)) return 'Действует сейчас';
    if (range.end.isBefore(widget.today)) return 'Завершён';
    return 'Впереди';
  }

  String _rangeLabel(PauseRange range) {
    final start = displayDay(iso(range.start));
    if (range.start == range.end) return start;
    return '$start — ${displayDay(iso(range.end))}';
  }

  Widget _feedback({
    required Color color,
    required IconData icon,
    required String message,
    required Key key,
  }) {
    return Semantics(
      liveRegion: true,
      child: Row(
        key: key,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rangeRow(PauseRange range, int index) {
    final c = Theme.of(context).colorScheme;
    final startKey = iso(range.start);
    final active = range.covers(widget.today);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Plain(
                  _rangeLabel(range),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  _status(range),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: active ? c.primary : c.onSurfaceVariant,
                    fontWeight: active ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('pause-remove-$startKey'),
            tooltip: tr('Удалить период'),
            onPressed: () => _remove(index),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final ranges = widget.j.pauseRanges;
    return Scaffold(
      appBar: AppBar(title: const Text('Периоды паузы')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Panel([
                    Center(
                      child: Icon(
                        Icons.event_busy_outlined,
                        size: 44,
                        color: c.primary,
                      ),
                    ),
                    gap,
                    title('Периоды паузы'),
                    const Text(
                      'Внутри выбранных дат прогноз месячных, фазы, фертильного окна и напоминаний скрывается. Отметки, история и исключённые циклы не меняются. Партнёр не получает сами даты.',
                    ),
                  ], tint: true),
                  Panel([
                    title('Добавить период'),
                    const Text(
                      'Даты вводятся как ГГГГ-ММ-ДД. Начало и конец входят в период.',
                    ),
                    gap,
                    TextField(
                      key: const ValueKey('pause-start'),
                      controller: _start,
                      keyboardType: TextInputType.datetime,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: tr('Начало периода'),
                        hintText: tr('ГГГГ-ММ-ДД'),
                      ),
                      onChanged: (_) => _clearFeedback(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey('pause-end'),
                      controller: _end,
                      keyboardType: TextInputType.datetime,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _add(),
                      decoration: InputDecoration(
                        labelText: tr('Конец периода'),
                        hintText: tr('ГГГГ-ММ-ДД'),
                      ),
                      onChanged: (_) => _clearFeedback(),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        key: const ValueKey('pause-today'),
                        onPressed: _useToday,
                        child: const Text('Сегодня'),
                      ),
                    ),
                    if (_error != null) ...[
                      _feedback(
                        key: const ValueKey('pause-error'),
                        color: c.error,
                        icon: Icons.error_outline,
                        message: _error!,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (_added) ...[
                      _feedback(
                        key: const ValueKey('pause-added'),
                        color: c.primary,
                        icon: Icons.check_circle_outline,
                        message: 'Период паузы добавлен',
                      ),
                      const SizedBox(height: 8),
                    ],
                    FilledButton.icon(
                      key: const ValueKey('pause-add'),
                      onPressed: _add,
                      icon: const Icon(Icons.add),
                      label: const Text('Добавить период'),
                    ),
                  ]),
                  Panel([
                    title('Добавленные периоды'),
                    if (ranges.isEmpty) ...[
                      const SizedBox(height: 4),
                      Icon(
                        Icons.event_available_outlined,
                        size: 36,
                        color: c.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      const Text('Периодов паузы пока нет'),
                      const SizedBox(height: 4),
                      const Text(
                        'Добавьте даты выше, если на их время прогнозы и напоминания не нужны.',
                      ),
                    ] else ...[
                      for (final (index, range) in ranges.indexed)
                        SwipeDelete(
                          key: ValueKey('pause-swipe-${iso(range.start)}'),
                          onDelete: () => _remove(index),
                          child: _rangeRow(range, index),
                        ),
                    ],
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
