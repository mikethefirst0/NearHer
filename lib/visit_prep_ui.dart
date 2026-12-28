import 'dart:convert';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart' hide Text;

import 'cycle.dart';
import 'diary.dart' show editDay;
import 'journal.dart';
import 'lang.dart';
import 'planner_ui.dart' show chooseDate, sendText;
import 'style.dart';
import 'visit_prep.dart';
import 'visits_ui.dart';
import 'feel.dart';

class VisitPrepPage extends StatefulWidget {
  const VisitPrepPage(this.j, this.today, this.change, {super.key});

  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;

  @override
  State<VisitPrepPage> createState() => _VisitPrepPageState();
}

class _VisitPrepPageState extends State<VisitPrepPage> {
  String? _notice;

  Journal get j => widget.j;
  VisitPrepData get prep => j.visitPrep;

  void _mutate(VoidCallback action, String? notice) {
    setState(() {
      widget.change(action);
      _notice = notice;
    });
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> fillToday() async {
    final key = iso(widget.today);
    final before = jsonEncode(j.entries[key]);
    if (_notice != null) setState(() => _notice = null);
    await editDay(context, j, widget.today, widget.change);
    if (!mounted) return;
    setState(() {
      _notice = jsonEncode(j.entries[key]) != before
          ? 'Запись сохранена'
          : null;
    });
  }

  Future<void> chooseVisitDate() async {
    final current = prep.visitDay == null ? null : date(prep.visitDay!);
    final day = await chooseDate(context, widget.today, current);
    if (day == null || !mounted) return;
    _mutate(() => prep.setVisitDay(iso(day)), 'Дата визита сохранена');
  }

  void clearVisitDate() {
    _mutate(prep.clearVisitDay, 'Дата визита убрана');
  }

  String _summary(VisitBrief brief) => buildVisitSummary(brief, prep, tr);

  Future<void> copySummary(VisitBrief brief) async {
    try {
      await Clipboard.setData(ClipboardData(text: _summary(brief)));
      if (!mounted) return;
      setState(() => _notice = 'Сводка скопирована');
    } catch (_) {
      if (!mounted) return;
      _snack('Не удалось скопировать сводку.');
    }
  }

  void shareSummary(VisitBrief brief) {
    sendText(context, _summary(brief), translate: false);
  }

  void addSuggestion(VisitSuggestion suggestion) {
    VisitQuestion? added;
    setState(() {
      widget.change(() {
        added = prep.addSuggestion(suggestion);
      });
      _notice = added == null ? null : 'Вопрос добавлен в список.';
    });
    if (added == null) {
      _snack('Вопрос не добавлен: он уже есть или достигнут лимит.');
    }
  }

  Future<void> openAddQuestion() async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _AddQuestionDialog(prep),
    );
    if (text == null || !mounted) return;
    VisitQuestion? added;
    setState(() {
      widget.change(() {
        added = prep.addQuestion(text);
      });
      _notice = added == null ? null : 'Вопрос добавлен в список.';
    });
    if (added == null) {
      _snack('Вопрос не добавлен: он уже есть или достигнут лимит.');
    }
  }

  void toggleQuestion(String id) {
    bool? done;
    setState(() {
      widget.change(() {
        done = prep.toggleQuestion(id);
      });
      _notice = done == true
          ? 'Вопрос отмечен как обсуждённый.'
          : done == false
          ? 'Вопрос снова активен.'
          : null;
    });
  }

  void deleteQuestion(VisitQuestion q) {
    (VisitQuestion, int)? removed;
    setState(() {
      widget.change(() {
        removed = prep.removeQuestion(q.id);
      });
      _notice = null;
    });
    if (removed == null) return;
    final (question, index) = removed!;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Вопрос удалён'),
          action: SnackBarAction(
            label: tr('Вернуть'),
            onPressed: () {
              if (!mounted) return;
              var restored = false;
              setState(() {
                widget.change(() {
                  restored = prep.restoreQuestion(question, index);
                });
                _notice = restored ? 'Вопрос возвращён.' : null;
              });
              if (!restored) {
                _snack('Не удалось вернуть вопрос: он уже есть в списке.');
              }
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final brief = VisitBrief(j, widget.today);
    return Scaffold(
      appBar: AppBar(title: const Text('Визит к врачу')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: ListView(
              key: const ValueKey('visit-scroll'),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                _header(context),
                if (_notice != null) _noticeView(context),
                gap,
                if (brief.empty)
                  _emptyState(context)
                else
                  _shareActions(context, brief),
                gap,
                if (!brief.empty) ...[
                  for (final observation in brief.observations)
                    _observationPanel(context, observation),
                  const Text(
                    'Заметки собраны по вашим записям на этом устройстве. Они не являются диагнозом или медицинским заключением и не заменяют консультацию врача.',
                  ),
                  gap,
                ],
                if (brief.suggestions.isNotEmpty) ...[
                  _suggestionsPanel(context, brief.suggestions),
                  gap,
                ],
                _questionsPanel(context, brief),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final day = prep.visitDay;
    return Panel(tint: true, [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.medical_services_outlined, color: c.primary),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Подготовка к приёму',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      const Text(
        'Короткие заметки по вашим записям и вопросы, которые можно обсудить с врачом. Это не диагноз и не медицинское заключение.',
      ),
      if (day != null) ...[
        const SizedBox(height: 12),
        Text(
          'Визит: ${displayDay(day)}',
          key: const ValueKey('visit-date-label'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            key: const ValueKey('visit-date'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            onPressed: chooseVisitDate,
            icon: const Icon(Icons.event_outlined),
            label: const Text('Дата визита'),
          ),
          if (day != null)
            IconButton(
              key: const ValueKey('visit-date-clear'),
              tooltip: tr('Убрать дату визита'),
              onPressed: clearVisitDate,
              icon: const Icon(Icons.close),
            ),
          OutlinedButton.icon(
            key: const ValueKey('visit-open-history'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VisitLogPage(j, widget.today, widget.change),
                ),
              );
              if (mounted) setState(() {});
            },
            icon: const Icon(Icons.history),
            label: const Text('История визитов'),
          ),
        ],
      ),
    ]);
  }

  Widget _noticeView(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle_outline, size: 20, color: c.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _notice!,
                key: const ValueKey('visit-notice'),
                style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shareActions(BuildContext context, VisitBrief brief) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: const ValueKey('visit-share'),
          onPressed: () => shareSummary(brief),
          icon: const Icon(Icons.share_outlined),
          label: const Text('Поделиться сводкой'),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(
              key: const ValueKey('visit-copy'),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () => copySummary(brief),
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Скопировать текст'),
            ),
            TextButton.icon(
              key: const ValueKey('visit-fill'),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: fillToday,
              icon: const Icon(Icons.edit_calendar_outlined),
              label: const Text('Записать сегодняшний день'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _emptyState(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel(tint: true, [
      Center(child: Icon(Icons.notes_outlined, size: 44, color: c.primary)),
      gap,
      title('Пока мало данных для заметок'),
      const Text(
        'Заполняйте дневник, отмечайте менструацию и вносите анализы — здесь появятся короткие заметки с числами для приёма.',
      ),
      gap,
      FilledButton.icon(
        key: const ValueKey('visit-fill'),
        onPressed: fillToday,
        icon: const Icon(Icons.edit_calendar_outlined),
        label: const Text('Заполнить сегодняшний день'),
      ),
    ]);
  }

  Widget _observationPanel(BuildContext context, VisitObservation observation) {
    return Panel([
      title(observation.title),
      for (var i = 0; i < observation.lines.length; i++)
        Padding(
          padding: EdgeInsets.only(
            bottom: i == observation.lines.length - 1 ? 0 : 4,
          ),
          child: Text(observation.lines[i]),
        ),
    ]);
  }

  Widget _suggestionsPanel(
    BuildContext context,
    List<VisitSuggestion> suggestions,
  ) {
    return Panel([
      title('Что спросить у врача'),
      const Text(
        'Выберите вопросы, которые хотите обсудить на приёме. Свои можно добавить ниже.',
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < suggestions.length; i++) ...[
        if (i > 0) const Divider(height: 20),
        _suggestionItem(context, suggestions[i]),
      ],
    ]);
  }

  Widget _suggestionItem(BuildContext context, VisitSuggestion suggestion) {
    final c = Theme.of(context).colorScheme;
    final added = prep.questions.any((q) => q.source == suggestion.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(suggestion.question),
        const SizedBox(height: 4),
        if (added)
          Row(
            key: ValueKey('visit-suggest-${suggestion.id}'),
            children: [
              Icon(Icons.check_circle_outline, size: 20, color: c.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Уже в списке вопросов',
                  style: TextStyle(
                    color: c.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          )
        else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: ValueKey('visit-suggest-${suggestion.id}'),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () => addSuggestion(suggestion),
              icon: const Icon(Icons.add),
              label: const Text('Добавить вопрос'),
            ),
          ),
      ],
    );
  }

  Widget _questionsPanel(BuildContext context, VisitBrief brief) {
    final questions = prep.questions;
    final done = questions.where((q) => q.done).length;
    return Panel([
      title('Вопросы врачу'),
      if (questions.isEmpty)
        const Text(
          'Пока нет вопросов. Добавьте свой или выберите подсказку выше.',
        )
      else ...[
        Text(
          'Обсуждено $done из ${questions.length}.',
          key: const ValueKey('visit-progress'),
        ),
        const SizedBox(height: 4),
        for (final q in questions)
          SwipeDelete(
            key: ValueKey('question-swipe-${q.id}'),
            onDelete: () => deleteQuestion(q),
            child: _questionTile(context, q),
          ),
      ],
      const SizedBox(height: 8),
      OutlinedButton.icon(
        key: const ValueKey('visit-add-custom'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
        onPressed: openAddQuestion,
        icon: const Icon(Icons.add),
        label: const Text('Добавить свой вопрос'),
      ),
      if (brief.empty && questions.isNotEmpty) ...[
        const SizedBox(height: 8),
        TextButton.icon(
          key: const ValueKey('visit-share-questions'),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          onPressed: () => shareSummary(brief),
          icon: const Icon(Icons.share_outlined),
          label: const Text('Поделиться вопросами'),
        ),
      ],
    ]);
  }

  Widget _questionTile(BuildContext context, VisitQuestion q) {
    final c = Theme.of(context).colorScheme;
    final style = q.done
        ? TextStyle(
            decoration: TextDecoration.lineThrough,
            color: c.onSurfaceVariant,
          )
        : null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckboxListTile(
            key: ValueKey('visit-question-${q.id}'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: q.done,
            onChanged: (_) => toggleQuestion(q.id),
            title: q.source == null
                ? Plain(q.text, style: style)
                : Text(q.text, style: style),
            subtitle: q.done ? const Text('Обсуждено') : null,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: ValueKey('visit-delete-${q.id}'),
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () => deleteQuestion(q),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Удалить вопрос'),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddQuestionDialog extends StatefulWidget {
  const _AddQuestionDialog(this.prep);

  final VisitPrepData prep;

  @override
  State<_AddQuestionDialog> createState() => _AddQuestionDialogState();
}

class _AddQuestionDialogState extends State<_AddQuestionDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Введите вопрос');
      return;
    }
    if (text.length > VisitPrepData.maxQuestionLength) {
      setState(() => _error = 'Вопрос слишком длинный.');
      return;
    }
    if (widget.prep.questions.any(
      (q) => q.text.toLowerCase() == text.toLowerCase(),
    )) {
      setState(() => _error = 'Такой вопрос уже есть в списке.');
      return;
    }
    if (widget.prep.questions.length >= VisitPrepData.maxQuestions) {
      setState(
        () => _error =
            'Достигнут лимит: не больше ${VisitPrepData.maxQuestions} вопросов.',
      );
      return;
    }
    Feel.success();
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Свой вопрос'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Сформулируйте так, как хотите спросить на приёме.'),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('visit-question-field'),
              controller: _controller,
              autofocus: true,
              maxLength: VisitPrepData.maxQuestionLength,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: tr('Например: стоит ли проверить ферритин?'),
                errorText: trn(_error),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('visit-question-cancel'),
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          key: const ValueKey('visit-question-save'),
          onPressed: _submit,
          child: const Text('Добавить'),
        ),
      ],
    );
  }
}
