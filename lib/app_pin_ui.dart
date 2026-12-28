import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;
import 'package:material_ui/material_ui.dart' hide Text;

import 'app_pin.dart';
import 'journal.dart';
import 'lang.dart';
import 'style.dart';
import 'feel.dart';
import 'delight.dart';

class PinSettingsPage extends StatefulWidget {
  const PinSettingsPage(this.j, this.change, {super.key, this.store});
  final Journal j;
  final ValueChanged<VoidCallback> change;
  final PinStore? store;
  @override
  State<PinSettingsPage> createState() => _PinSettingsPageState();
}

class _PinSettingsPageState extends State<PinSettingsPage> {
  late final PinStore _store = widget.store ?? SecurePinStore();
  final current = TextEditingController();
  final created = TextEditingController();
  final repeated = TextEditingController();
  final changed = TextEditingController();
  final changedRepeat = TextEditingController();
  bool loading = true, loadFailed = false, busy = false, enabled = false;
  String? error, notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!loading) {
      setState(() {
        loading = true;
        loadFailed = false;
      });
    }
    bool has;
    try {
      has = await _store.hasPin();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loading = false;
        loadFailed = true;
        error = null;
        notice = null;
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      loading = false;
      loadFailed = false;
      enabled = has;
    });
    if (widget.j.appPin != has) {
      widget.change(() => widget.j.appPin = has);
    }
  }

  @override
  void dispose() {
    current.dispose();
    created.dispose();
    repeated.dispose();
    changed.dispose();
    changedRepeat.dispose();
    super.dispose();
  }

  void _edited(String _) {
    if (error != null || notice != null) {
      setState(() {
        error = null;
        notice = null;
      });
    }
  }

  void _clearFields() {
    current.clear();
    created.clear();
    repeated.clear();
    changed.clear();
    changedRepeat.clear();
  }

  String? _newPinError(String pin, String repeat, String mismatch) {
    if (!isValidPin(pin)) {
      return 'PIN-код должен состоять из 4–8 цифр.';
    }
    if (pin != repeat) return mismatch;
    return null;
  }

  Future<void> _enable() async {
    if (busy) return;
    final pin = created.text.trim(), repeat = repeated.text.trim();
    final problem = _newPinError(pin, repeat, 'PIN-коды не совпадают.');
    if (problem != null) {
      setState(() {
        error = problem;
        notice = null;
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      await _store.save(pin);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = 'Не удалось сохранить PIN-код. Повторите попытку.';
      });
      return;
    }
    if (!mounted) return;
    widget.change(() => widget.j.appPin = true);
    _clearFields();
    setState(() {
      busy = false;
      enabled = true;
      error = null;
      notice = 'PIN-код включён';
    });
  }

  Future<void> _change() async {
    if (busy) return;
    final oldPin = current.text.trim();
    final pin = changed.text.trim(), repeat = changedRepeat.text.trim();
    if (oldPin.isEmpty) {
      setState(() {
        error = 'Введите текущий PIN-код.';
        notice = null;
      });
      return;
    }
    final problem = _newPinError(pin, repeat, 'PIN-коды не совпадают.');
    if (problem != null) {
      setState(() {
        error = problem;
        notice = null;
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    var ok = false;
    try {
      ok = await _store.verify(oldPin);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      setState(() {
        busy = false;
        error = 'Неверный PIN-код.';
      });
      return;
    }
    try {
      await _store.save(pin);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        busy = false;
        error = 'Не удалось сохранить PIN-код. Повторите попытку.';
      });
      return;
    }
    if (!mounted) return;
    _clearFields();
    setState(() {
      busy = false;
      error = null;
      notice = 'PIN-код изменён';
    });
  }

  Future<void> _requestDisable() async {
    if (busy) return;
    final oldPin = current.text.trim();
    if (oldPin.isEmpty) {
      setState(() {
        error = 'Введите текущий PIN-код.';
        notice = null;
      });
      return;
    }
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    var ok = false;
    try {
      ok = await _store.verify(oldPin);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (!ok) {
      setState(() {
        busy = false;
        error = 'Неверный PIN-код.';
      });
      return;
    }
    setState(() => busy = false);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Отключить PIN-код?'),
        content: const Text('Приложение снова будет открываться без кода.'),
        actions: [
          TextButton(
            key: const ValueKey('pin-disable-cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            key: const ValueKey('pin-disable-confirm'),
            onPressed: () {
              Feel.warning();
              Navigator.pop(ctx, true);
            },
            child: const Text('Отключить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _store.clear();
    } catch (_) {
      if (!mounted) return;
      setState(
        () => error = 'Не удалось отключить PIN-код. Повторите попытку.',
      );
      return;
    }
    if (!mounted) return;
    widget.change(() => widget.j.appPin = false);
    _clearFields();
    setState(() {
      enabled = false;
      error = null;
      notice = 'PIN-код отключён';
    });
  }

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    String? helper,
    TextInputAction action = TextInputAction.next,
    VoidCallback? onSubmitted,
  }) => TextField(
    key: key,
    controller: controller,
    enabled: !busy,
    obscureText: true,
    keyboardType: TextInputType.number,
    textInputAction: action,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(pinMaxLength),
    ],
    decoration: InputDecoration(
      labelText: tr(label),
      helperText: helper == null ? null : tr(helper),
      counterText: '',
    ),
    onChanged: _edited,
    onSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
  );

  Widget? _feedback(BuildContext context) {
    final text = error ?? notice;
    if (text == null) return null;
    final c = Theme.of(context).colorScheme;
    final isError = error != null;
    final color = isError ? c.error : c.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: TextStyle(color: color)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PIN-код приложения')),
      body: SafeArea(
        child: loading
            ? const Align(alignment: Alignment.topCenter, child: Skeleton())
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 590),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (loadFailed)
                          _loadErrorView(context)
                        else if (enabled)
                          _enabledView(context)
                        else
                          _createView(context),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _loadErrorView(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel([
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: c.error),
          const SizedBox(width: 8),
          const Expanded(child: Text('Не удалось проверить PIN-код')),
        ],
      ),
      gap,
      const Text(
        'Хранилище устройства не ответило. Настройка не изменена — повторите попытку.',
      ),
      gap,
      FilledButton(
        key: const ValueKey('pin-retry'),
        onPressed: _load,
        child: const Text('Повторить'),
      ),
    ]);
  }

  Widget _createView(BuildContext context) => Panel([
    title('PIN-код приложения'),
    const Text(
      'PIN-код запрашивается при запуске и возврате в приложение. В защищённом хранилище устройства сохраняется только хеш. PIN-код не входит в резервную копию и не шифрует записи.',
    ),
    gap,
    _field(
      key: const ValueKey('pin-new'),
      controller: created,
      label: 'Новый PIN-код',
      helper: '4–8 цифр',
    ),
    const SizedBox(height: 12),
    _field(
      key: const ValueKey('pin-repeat'),
      controller: repeated,
      label: 'Повторите PIN-код',
      action: TextInputAction.done,
      onSubmitted: _enable,
    ),
    const SizedBox(height: 12),
    ?_feedback(context),
    FilledButton(
      key: const ValueKey('pin-save'),
      onPressed: busy ? null : _enable,
      child: const Text('Включить PIN-код'),
    ),
  ]);

  Widget _enabledView(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final feedback = _feedback(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel([
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.verified_user_outlined, color: c.primary),
              const SizedBox(width: 8),
              const Expanded(child: Text('PIN-код включён')),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'PIN-код запрашивается при запуске и возврате в приложение. Если забыть код, его можно сбросить подтверждением блокировки устройства.',
          ),
        ]),
        ?feedback,
        Panel([
          title('Изменить PIN-код'),
          _field(
            key: const ValueKey('pin-current'),
            controller: current,
            label: 'Текущий PIN-код',
          ),
          const SizedBox(height: 12),
          _field(
            key: const ValueKey('pin-new-change'),
            controller: changed,
            label: 'Новый PIN-код',
            helper: '4–8 цифр',
          ),
          const SizedBox(height: 12),
          _field(
            key: const ValueKey('pin-repeat-change'),
            controller: changedRepeat,
            label: 'Повторите новый PIN-код',
            action: TextInputAction.done,
            onSubmitted: _change,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('pin-change'),
            onPressed: busy ? null : _change,
            child: const Text('Изменить PIN-код'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const ValueKey('pin-disable'),
            onPressed: busy ? null : _requestDisable,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              foregroundColor: c.error,
              side: BorderSide(color: c.error),
            ),
            child: const Text('Отключить PIN-код'),
          ),
        ]),
      ],
    );
  }
}
