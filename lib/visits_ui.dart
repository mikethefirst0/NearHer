import 'package:material_ui/material_ui.dart' hide Text;

import 'cycle.dart';
import 'journal.dart';
import 'lang.dart';
import 'style.dart';
import 'visits.dart';
import 'feel.dart';

class VisitLogPage extends StatefulWidget {
  const VisitLogPage(this.j, this.today, this.change, {super.key});

  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;

  @override
  State<VisitLogPage> createState() => _VisitLogPageState();
}

class _VisitLogPageState extends State<VisitLogPage> {
  String? _notice;

  Journal get j => widget.j;

  String _newId() {
    var seed = DateTime.now().microsecondsSinceEpoch;
    while (j.visits.byId('v$seed') != null) {
      seed += 1;
    }
    return 'v$seed';
  }

  Future<void> _openForm({VisitRecord? existing}) async {
    if (existing == null && j.visits.records.length >= maxVisits) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'В истории уже 100 визитов. Удалите ненужную запись, чтобы добавить новый.',
            ),
          ),
        );
      return;
    }
    if (_notice != null) setState(() => _notice = null);
    final prepDay = j.visitPrep.visitDay;
    final initialDay = prepDay != null && isValidVisitDate(prepDay)
        ? prepDay
        : iso(widget.today);
    final record = await showModalBottomSheet<VisitRecord>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _VisitForm(
        today: widget.today,
        id: existing?.id ?? _newId(),
        initialDay: existing?.day ?? initialDay,
        existing: existing,
      ),
    );
    if (record == null || !mounted) return;
    var saved = false;
    setState(() {
      widget.change(() {
        saved = existing == null
            ? j.visits.add(record)
            : j.visits.update(record);
      });
      if (saved && existing == null) _notice = 'Визит добавлен';
    });
    if (!saved) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Не удалось сохранить визит.')),
        );
    } else if (existing != null) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Визит сохранён')));
    }
  }

  void _delete(VisitRecord record) {
    ({VisitRecord record, int index})? removed;
    setState(() {
      widget.change(() {
        removed = j.visits.remove(record.id);
      });
      if (removed != null) _notice = null;
    });
    final snapshot = removed;
    if (snapshot == null) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Визит удалён'),
          action: SnackBarAction(
            label: tr('Вернуть'),
            onPressed: () {
              var restored = false;
              setState(() {
                widget.change(() {
                  restored = j.visits.restoreRecord(
                    snapshot.record,
                    index: snapshot.index,
                  );
                });
                _notice = restored ? 'Визит восстановлен' : null;
              });
              if (!restored) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context)
                    ..removeCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text('Не удалось вернуть визит.'),
                      ),
                    );
                });
              }
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final records = j.visits.ordered();
    final empty = records.isEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('История визитов')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: ListView(
              key: const ValueKey('visits-scroll'),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                if (empty)
                  _empty(context)
                else ...[
                  FilledButton.icon(
                    key: const ValueKey('visits-add'),
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add),
                    label: const Text('Добавить визит'),
                  ),
                  if (_notice != null) _noticeView(context, _notice!),
                  gap,
                  _nextPanel(context, records),
                  for (final record in records)
                    SwipeDelete(
                      key: ValueKey('visit-swipe-${record.id}'),
                      onDelete: () => _delete(record),
                      margin: const EdgeInsets.only(bottom: Space.m),
                      child: _visitTile(context, record),
                    ),
                  const Text(
                    'История визитов хранится только на этом устройстве. Записи не заменяют медицинские документы и выписки.',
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
                key: const ValueKey('visits-notice'),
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
      Center(child: Icon(Icons.history, size: 44, color: c.primary)),
      gap,
      title('Пока нет записанных визитов'),
      const Text(
        'Сохраните дату приёма, врача, повод и итоги — назначения, рекомендации и дату следующего визита. Так план лечения останется под рукой, а к следующему приёму будет проще подготовиться.',
      ),
      gap,
      FilledButton.icon(
        key: const ValueKey('visits-add'),
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Добавить визит'),
      ),
      if (_notice != null) _noticeView(context, _notice!),
    ]);
  }

  Widget _nextPanel(BuildContext context, List<VisitRecord> records) {
    final limit = civil(widget.today);
    final fromRecord = j.visits.nextVisitOn(limit);
    String? day;
    VisitRecord? source;
    var fromPrep = false;
    if (fromRecord != null) {
      day = fromRecord.nextOn;
      source = fromRecord;
    }
    final prepDay = j.visitPrep.visitDay;
    if (prepDay != null &&
        isValidVisitDate(prepDay) &&
        !date(prepDay).isBefore(limit) &&
        (day == null || prepDay.compareTo(day) < 0)) {
      day = prepDay;
      fromPrep = true;
    }
    return Panel(tint: true, [
      title('Следующий визит'),
      if (day == null)
        const Text(
          'Дата следующего визита не указана. Её можно добавить в записи о приёме или в подготовке к визиту.',
        )
      else ...[
        Text(
          displayDay(day),
          key: const ValueKey('visits-next-day'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        if (fromPrep)
          const Text('Из подготовки к визиту')
        else
          Plain(source!.doctor, key: const ValueKey('visits-next-doctor')),
      ],
    ]);
  }

  Widget _visitTile(BuildContext context, VisitRecord record) {
    final c = Theme.of(context).colorScheme;
    final subtitle = [
      displayDay(record.day),
      if (record.clinic.isNotEmpty) record.clinic,
    ].join(' · ');
    final details = record.reason.isEmpty && record.outcome.isEmpty;
    return Panel([
      ExpansionTile(
        key: ValueKey('visit-card-${record.id}'),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Plain(
          record.doctor,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Plain(subtitle),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          if (details)
            const Text('Подробности не записаны.')
          else ...[
            if (record.reason.isNotEmpty) ...[
              const Text(
                'Повод',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Plain(record.reason),
              const SizedBox(height: 8),
            ],
            if (record.outcome.isNotEmpty) ...[
              const Text(
                'Итоги и назначения',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Plain(record.outcome),
              const SizedBox(height: 8),
            ],
          ],
          if (record.nextOn != null) ...[
            Text(
              'Следующий визит: ${displayDay(record.nextOn!)}',
              key: ValueKey('visit-next-${record.id}'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: ValueKey('visit-edit-${record.id}'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => _openForm(existing: record),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Изменить'),
              ),
              IconButton(
                key: ValueKey('visit-delete-${record.id}'),
                tooltip: tr('Удалить визит'),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => _delete(record),
                icon: Icon(Icons.delete_outline, color: c.error),
              ),
            ],
          ),
        ],
      ),
    ]);
  }
}

class _VisitForm extends StatefulWidget {
  const _VisitForm({
    required this.today,
    required this.id,
    required this.initialDay,
    this.existing,
  });

  final DateTime today;
  final String id;
  final String initialDay;
  final VisitRecord? existing;

  @override
  State<_VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends State<_VisitForm> {
  final _day = TextEditingController();
  final _doctor = TextEditingController();
  final _clinic = TextEditingController();
  final _reason = TextEditingController();
  final _outcome = TextEditingController();
  final _next = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _day.text = e?.day ?? widget.initialDay;
    _doctor.text = e?.doctor ?? '';
    _clinic.text = e?.clinic ?? '';
    _reason.text = e?.reason ?? '';
    _outcome.text = e?.outcome ?? '';
    _next.text = e?.nextOn ?? '';
  }

  @override
  void dispose() {
    _day.dispose();
    _doctor.dispose();
    _clinic.dispose();
    _reason.dispose();
    _outcome.dispose();
    _next.dispose();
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
    final day = _day.text.trim();
    final doctor = _doctor.text.trim();
    final next = _next.text.trim();
    String? error;
    if (!isValidVisitDate(day)) {
      error = 'Дата визита в формате ГГГГ-ММ-ДД.';
    } else if (doctor.isEmpty) {
      error = 'Введите врача или специальность.';
    } else if (doctor.length > maxVisitDoctorLength) {
      error = 'Врач или специальность — до 80 символов.';
    } else if (_clinic.text.trim().length > maxVisitClinicLength) {
      error = 'Клиника или место — до 80 символов.';
    } else if (_reason.text.trim().length > maxVisitReasonLength) {
      error = 'Повод — до 160 символов.';
    } else if (_outcome.text.trim().length > maxVisitOutcomeLength) {
      error = 'Итоги и назначения — до 600 символов.';
    } else if (next.isNotEmpty && !isValidVisitDate(next)) {
      error = 'Дата следующего визита в формате ГГГГ-ММ-ДД или пустое поле.';
    } else if (next.isNotEmpty && date(next).isBefore(date(day))) {
      error = 'Дата следующего визита не может быть раньше даты визита.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final VisitRecord record;
    try {
      record = VisitRecord(
        id: widget.existing?.id ?? widget.id,
        day: day,
        doctor: doctor,
        clinic: _clinic.text,
        reason: _reason.text,
        outcome: _outcome.text,
        nextOn: next.isEmpty ? null : next,
      );
    } on FormatException {
      setState(() => _error = 'Проверьте поля визита.');
      return;
    }
    Feel.success();
    Navigator.pop(context, record);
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
            title(widget.existing == null ? 'Новый визит' : 'Изменить визит'),
            TextField(
              key: const ValueKey('visits-day'),
              controller: _day,
              maxLength: 10,
              keyboardType: TextInputType.datetime,
              decoration: _field('Дата визита, ГГГГ-ММ-ДД'),
              onChanged: (_) => _clearError(),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('visits-day-today'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => setState(() {
                  _day.text = iso(widget.today);
                  _error = null;
                }),
                icon: const Icon(Icons.today_outlined),
                label: const Text('Сегодня'),
              ),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('visits-doctor'),
              controller: _doctor,
              maxLength: maxVisitDoctorLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: _field(
                'Врач или специальность',
                hint: 'Например, гинеколог',
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('visits-clinic'),
              controller: _clinic,
              maxLength: maxVisitClinicLength,
              decoration: _field(
                'Клиника или место (необязательно)',
                hint: 'Например, женская консультация',
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('visits-reason'),
              controller: _reason,
              maxLength: maxVisitReasonLength,
              decoration: _field(
                'Повод или жалоба (необязательно)',
                hint: 'Например, обильные менструации',
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('visits-outcome'),
              controller: _outcome,
              maxLength: maxVisitOutcomeLength,
              maxLines: 4,
              decoration: _field(
                'Итоги и назначения (необязательно)',
                hint: 'Что сказал врач и что делать дальше',
              ),
              onChanged: (_) => _clearError(),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const ValueKey('visits-next'),
              controller: _next,
              maxLength: 10,
              keyboardType: TextInputType.datetime,
              decoration: _field(
                'Следующий визит, ГГГГ-ММ-ДД (необязательно)',
                hint: 'Пусто — не запланирован',
              ),
              onChanged: (_) => _clearError(),
            ),
            if (_error != null) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: const ValueKey('visits-error'),
                  style: TextStyle(color: c.error, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              key: const ValueKey('visits-save'),
              onPressed: _submit,
              child: const Text('Сохранить'),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey('visits-cancel'),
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
