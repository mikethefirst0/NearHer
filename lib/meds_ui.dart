import 'package:material_ui/material_ui.dart' hide Text;

import 'cycle.dart';
import 'journal.dart';
import 'lang.dart';
import 'meds.dart';
import 'style.dart';
import 'feel.dart';

String _scheduleLabel(Med med) => med.alternate ? 'Через день' : 'Каждый день';

String _intakeLine(Med med) {
  final parts = <String>[
    if (med.dose.isNotEmpty) med.dose,
    med.time,
    _scheduleLabel(med),
  ];
  return parts.join(' · ');
}

String _statusLine(Med med, DateTime today) {
  final d = civil(today);
  if (med.isFinishedOn(d)) return 'Курс завершён';
  if (med.start.isAfter(d)) return 'Курс начнётся ${displayDay(med.startOn)}';
  if (med.endOn != null) return 'Курс до ${displayDay(med.endOn!)}';
  return 'Курс продолжается';
}

class MedsPage extends StatefulWidget {
  const MedsPage(this.j, this.today, this.change, {super.key});

  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;

  @override
  State<MedsPage> createState() => _MedsPageState();
}

class _MedsPageState extends State<MedsPage> {
  String? _notice;

  Journal get j => widget.j;

  void update(VoidCallback action) => setState(() => widget.change(action));

  String _newId() {
    var seed = DateTime.now().microsecondsSinceEpoch;
    while (j.meds.byId('m$seed') != null) {
      seed += 1;
    }
    return 'm$seed';
  }

  Future<void> _openForm({Med? existing}) async {
    if (existing == null && j.meds.meds.length >= maxMeds) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'В списке уже 30 препаратов. Удалите ненужный, чтобы добавить новый.',
            ),
          ),
        );
      return;
    }
    if (_notice != null) setState(() => _notice = null);
    final med = await showModalBottomSheet<Med>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _MedForm(
        data: j.meds,
        today: widget.today,
        id: existing?.id ?? _newId(),
        existing: existing,
      ),
    );
    if (med == null || !mounted) return;
    var saved = false;
    setState(() {
      widget.change(() {
        saved = existing == null ? j.meds.add(med) : j.meds.update(med);
      });
      if (saved && existing == null) _notice = 'Препарат добавлен';
    });
    if (!saved) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить препарат.')),
        );
    } else if (existing != null) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Препарат сохранён')));
    }
  }

  void _toggleToday(Med med, bool? value) {
    final taken = value ?? false;
    setState(() {
      widget.change(() => j.meds.setTaken(med.id, widget.today, taken));
      _notice = taken ? 'Приём отмечен' : 'Отметка снята';
    });
  }

  void _delete(Med med) {
    ({Med med, int index})? removed;
    setState(() {
      widget.change(() {
        removed = j.meds.remove(med.id);
      });
      if (removed != null) _notice = null;
    });
    final snapshot = removed;
    if (snapshot == null) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Препарат удалён'),
          action: SnackBarAction(
            label: tr('Вернуть'),
            onPressed: () {
              var restored = false;
              setState(() {
                widget.change(() {
                  restored = j.meds.restoreMed(
                    snapshot.med,
                    index: snapshot.index,
                  );
                });
                _notice = restored ? 'Препарат восстановлен' : null;
              });
              if (!restored) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context)
                    ..removeCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text('Не удалось вернуть препарат.'),
                      ),
                    );
                });
              }
            },
          ),
        ),
      );
  }

  List<Med> _orderedMeds() {
    final list = List<Med>.from(j.meds.meds);
    int rank(Med med) {
      if (med.isFinishedOn(widget.today)) return 2;
      if (med.start.isAfter(civil(widget.today))) return 1;
      return 0;
    }

    list.sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      final byTime = a.time.compareTo(b.time);
      if (byTime != 0) return byTime;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final empty = j.meds.meds.isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Лекарства и добавки')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: ListView(
              key: const ValueKey('meds-scroll'),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                if (empty)
                  _empty(context)
                else ...[
                  FilledButton.icon(
                    key: const ValueKey('meds-add'),
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add),
                    label: const Text('Добавить препарат'),
                  ),
                  if (_notice != null) _noticeView(context, _notice!),
                  gap,
                  _todayPanel(context),
                  for (final med in _orderedMeds())
                    SwipeDelete(
                      key: ValueKey('med-swipe-${med.id}'),
                      onDelete: () => _delete(med),
                      margin: const EdgeInsets.only(bottom: Space.m),
                      child: _medTile(context, med),
                    ),
                  const Text(
                    'Дневник хранится только на этом устройстве. Он не заменяет назначения врача и не проверяет сочетания лекарств.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _noticeView(BuildContext context, String text) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        liveRegion: true,
        child: Row(
          children: [
            Icon(Icons.check_circle_outline, size: 20, color: c.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                key: const ValueKey('meds-notice'),
                style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel(tint: true, [
      Center(
        child: Icon(Icons.medication_outlined, size: 44, color: c.primary),
      ),
      gap,
      title('Пока нет лекарств и добавок'),
      const Text(
        'Добавьте препарат или добавку — название, дозу и время приёма. Здесь можно отмечать приём, видеть историю и подготовить список к визиту к врачу.',
      ),
      gap,
      FilledButton.icon(
        key: const ValueKey('meds-add'),
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Добавить препарат'),
      ),
      if (_notice != null) _noticeView(context, _notice!),
    ]);
  }

  Widget _todayPanel(BuildContext context) {
    final scheduled = j.meds.scheduledOn(widget.today);
    final taken = scheduled.where((m) => m.takenOn(widget.today)).length;
    final active = j.meds.activeOn(widget.today);
    return Panel(tint: true, [
      title('Сегодня'),
      Text(
        displayDay(iso(widget.today)),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      gap,
      if (scheduled.isEmpty) ...[
        const Text('На сегодня приёмов нет.'),
        if (active.isNotEmpty) ...[
          const SizedBox(height: 4),
          const Text('Сегодня день без приёма по схеме «через день».'),
        ] else if (j.meds.meds.isNotEmpty) ...[
          const SizedBox(height: 4),
          const Text(
            'Активных курсов на эту дату нет. Отметки и история доступны в списке ниже.',
          ),
        ],
      ] else ...[
        Text(
          'Принято $taken из ${scheduled.length}',
          key: const ValueKey('meds-today-summary'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        for (final med in scheduled) _todayRow(context, med),
      ],
    ]);
  }

  Widget _todayRow(BuildContext context, Med med) {
    return CheckboxListTile(
      key: ValueKey('med-today-${med.id}'),
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value: med.takenOn(widget.today),
      onChanged: (value) => _toggleToday(med, value),
      title: Plain(
        med.name,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(_intakeLine(med)),
    );
  }

  Widget _medTile(BuildContext context, Med med) {
    final c = Theme.of(context).colorScheme;
    final stats = med.adherence(widget.today);
    final adherenceText = stats.scheduled == 0
        ? 'В последние 30 дней приёмов по схеме не было.'
        : 'За 30 дней: ${stats.taken} из ${stats.scheduled}';
    final days = med.taken.toList()..sort((a, b) => b.compareTo(a));
    final recent = days.take(7).map(displayDay).join(', ');
    final historyText = days.isEmpty
        ? 'Отметок о приёме пока нет.'
        : 'Отмечено дней: ${days.length}. Последние: $recent';
    return Panel([
      ExpansionTile(
        key: ValueKey('med-${med.id}'),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Plain(
          med.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${_intakeLine(med)} · ${_statusLine(med, widget.today)}',
        ),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          Text(
            adherenceText,
            key: ValueKey('med-adherence-${med.id}'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(historyText, key: ValueKey('med-history-${med.id}')),
          if (med.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Заметка',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Plain(med.note),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: ValueKey('med-edit-${med.id}'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => _openForm(existing: med),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Изменить'),
              ),
              IconButton(
                key: ValueKey('med-delete-${med.id}'),
                tooltip: tr('Удалить препарат'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _delete(med),
                icon: Icon(Icons.delete_outline, color: c.error),
              ),
            ],
          ),
        ],
      ),
    ]);
  }
}

class _MedForm extends StatefulWidget {
  const _MedForm({
    required this.data,
    required this.today,
    required this.id,
    this.existing,
  });

  final MedData data;
  final DateTime today;
  final String id;
  final Med? existing;

  @override
  State<_MedForm> createState() => _MedFormState();
}

class _MedFormState extends State<_MedForm> {
  final _name = TextEditingController();
  final _dose = TextEditingController();
  final _time = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _note = TextEditingController();
  bool _alternate = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name.text = e?.name ?? '';
    _dose.text = e?.dose ?? '';
    _time.text = e?.time ?? '09:00';
    _start.text = e?.startOn ?? iso(widget.today);
    _end.text = e?.endOn ?? '';
    _note.text = e?.note ?? '';
    _alternate = e?.alternate ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    _time.dispose();
    _start.dispose();
    _end.dispose();
    _note.dispose();
    super.dispose();
  }

  void _clearError() {
    if (_error != null) setState(() => _error = null);
  }

  InputDecoration _field(String label, {String? hint}) => InputDecoration(
    labelText: tr(label),
    hintText: hint == null ? null : tr(hint),
  );

  void _submit() {
    final name = _name.text.trim();
    String? error;
    if (name.isEmpty) {
      error = 'Введите название препарата.';
    } else if (name.length > maxMedNameLength) {
      error = 'Название — до 64 символов.';
    } else if (_dose.text.trim().length > maxMedDoseLength) {
      error = 'Доза или форма — до 48 символов.';
    } else if (!isValidMedTime(_time.text.trim())) {
      error = 'Время в формате ЧЧ:ММ, например 09:00.';
    } else if (!isValidMedDate(_start.text.trim())) {
      error = 'Дата начала в формате ГГГГ-ММ-ДД.';
    } else if (_end.text.trim().isNotEmpty &&
        !isValidMedDate(_end.text.trim())) {
      error = 'Дата окончания в формате ГГГГ-ММ-ДД или пустое поле.';
    } else if (_end.text.trim().isNotEmpty &&
        date(_end.text.trim()).isBefore(date(_start.text.trim()))) {
      error = 'Окончание курса не может быть раньше начала.';
    } else if (_note.text.trim().length > maxMedNoteLength) {
      error = 'Заметка — до 160 символов.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final Med med;
    try {
      med = Med(
        id: widget.id,
        name: name,
        dose: _dose.text,
        time: _time.text.trim(),
        alternate: _alternate,
        startOn: _start.text.trim(),
        endOn: _end.text.trim().isEmpty ? null : _end.text.trim(),
        note: _note.text,
        taken: widget.existing?.taken ?? const [],
      );
    } on FormatException {
      setState(() => _error = 'Проверьте поля препарата.');
      return;
    }
    final duplicate = widget.data.meds.any(
      (m) => m.id != med.id && m.name.toLowerCase() == med.name.toLowerCase(),
    );
    if (duplicate) {
      setState(() => _error = 'Препарат с таким названием уже есть в списке.');
      return;
    }
    Feel.success();
    Navigator.pop(context, med);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title(
              widget.existing == null ? 'Новый препарат' : 'Изменить препарат',
            ),
            TextField(
              key: const ValueKey('meds-name'),
              controller: _name,
              maxLength: maxMedNameLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: _field('Название', hint: 'Например, Железо'),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('meds-dose'),
              controller: _dose,
              maxLength: maxMedDoseLength,
              decoration: _field('Доза или форма', hint: 'Например, 50 мг'),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('meds-time'),
              controller: _time,
              maxLength: 5,
              keyboardType: TextInputType.datetime,
              decoration: _field('Время приёма, ЧЧ:ММ'),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('meds-start'),
              controller: _start,
              maxLength: 10,
              keyboardType: TextInputType.datetime,
              decoration: _field('Начало курса, ГГГГ-ММ-ДД'),
              onChanged: (_) => _clearError(),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('meds-start-today'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => setState(() {
                  _start.text = iso(widget.today);
                  _error = null;
                }),
                icon: const Icon(Icons.today_outlined),
                label: const Text('Сегодня'),
              ),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('meds-end'),
              controller: _end,
              maxLength: 10,
              keyboardType: TextInputType.datetime,
              decoration: _field(
                'Окончание курса, ГГГГ-ММ-ДД (необязательно)',
                hint: 'Пусто — курс продолжается',
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              key: const ValueKey('meds-alternate'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Через день'),
              subtitle: const Text(
                'Принимать через день, начиная с даты начала курса',
              ),
              value: _alternate,
              onChanged: (value) => setState(() {
                _alternate = value;
                _error = null;
              }),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('meds-note'),
              controller: _note,
              maxLength: maxMedNoteLength,
              maxLines: 3,
              decoration: _field(
                'Заметка (необязательно)',
                hint: 'Например, назначение врача',
              ),
              onChanged: (_) => _clearError(),
            ),
            if (_error != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const ValueKey('meds-error'),
                  style: TextStyle(color: c.error, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              key: const ValueKey('meds-save'),
              onPressed: _submit,
              child: const Text('Сохранить'),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey('meds-cancel'),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена'),
            ),
          ],
        ),
      ),
    );
  }
}
