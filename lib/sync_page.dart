import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'envelope.dart';
import 'guard.dart';
import 'style.dart';
import 'sync.dart';
import 'sync_wire.dart';

String _time(DateTime value) {
  final d = value.toLocal();
  return '${pretty(d)} в ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

class SyncTile extends StatelessWidget {
  const SyncTile(this.sync, this.partner, {super.key});
  final PairSync sync;
  final bool partner;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sync,
    builder: (_, _) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(sync.correctRole ? Icons.sync : Icons.phonelink_outlined),
      title: Text(
        sync.correctRole
            ? sync.paused
                  ? 'Связь на паузе'
                  : 'Автообновление включено'
            : 'Связать телефоны',
      ),
      subtitle: Text(
        sync.busy
            ? 'Обновление…'
            : sync.connected && !sync.correctRole
            ? 'Связь приостановлена: другая роль'
            : sync.message ??
                  (sync.last == null
                      ? 'Зашифрованная сводка по сети'
                      : 'Последний обмен: ${_time(sync.last!)}'),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ConnectionPage(sync, partner)),
      ),
    ),
  );
}

class ConnectionPage extends StatefulWidget {
  const ConnectionPage(this.sync, this.partner, {super.key});
  final PairSync sync;
  final bool partner;
  @override
  State<ConnectionPage> createState() => _ConnectionState();
}

class _ConnectionState extends State<ConnectionPage>
    with WidgetsBindingObserver {
  Channel channel = Channel.relay;
  final fields = <String>{};
  final address = TextEditingController(),
      user = TextEditingController(),
      pass = TextEditingController(),
      pair = TextEditingController();
  bool working = false, scan = false, consent = false;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final t in [address, user, pass, pair]) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && scan) setState(() => scan = false);
  }

  Future<void> connect() async {
    if (working || !consent || widget.sync.connected) return;
    setState(() {
      error = null;
      working = true;
    });
    try {
      final relay = channel == Channel.relay;
      final code = widget.partner ? pair.text.trim() : await newCode();
      final c = LinkConfig(
        partner: widget.partner,
        channel: channel,
        code: code,
        endpoint: relay ? '' : address.text.trim(),
        user: relay ? '' : user.text.trim(),
        password: relay ? '' : pass.text,
        fields: fields,
      );
      await c.validate();
      if (!mounted) return;
      if (!await widget.sync.configure(c)) throw LinkProblem.storage;
      if (!mounted) return;
      for (final t in [address, user, pass, pair]) {
        t.clear();
      }
      if (!widget.partner && mounted) await _showKey();
    } on LinkProblem catch (e) {
      error = hints[e];
    } catch (_) {
      error = 'Проверьте код пары. Нужен код подключения, не сводка.';
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> _showKey() async {
    final key = widget.sync.pairingCode;
    if (key == null) return;
    await showDialog<void>(context: context, builder: (_) => _KeyDialog(key));
  }

  Future<void> disconnect() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Отключить связь?'),
        content: const Text(
          'Новые данные не будут передаваться. Уже отправленные копии не удалятся. Для новой пары создайте новый код и используйте другую папку WebDAV.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Отключить'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await widget.sync.configure(null);
      if (mounted) {
        setState(() {
          consent = false;
          fields.clear();
        });
      }
    }
  }

  Future<void> selectFields() async {
    final s = widget.sync;
    final selected = {...s.fields};
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (_, refresh) => AlertDialog(
          title: const Text('Доступ партнёра'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in sharedLabels.entries)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.value),
                    value: selected.contains(item.key),
                    onChanged: (v) => refresh(() {
                      if (v == true) {
                        selected.add(item.key);
                      } else {
                        selected.remove(item.key);
                      }
                    }),
                  ),
                const Text(
                  'Изменения действуют для новых сводок. Чтобы не передавать ничего, включите паузу.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: selected.isEmpty
                  ? null
                  : () => Navigator.pop(dialog, true),
              child: const Text('Применить'),
            ),
          ],
        ),
      ),
    );
    if (accepted == true && mounted) await s.setOptions(selected: selected);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sync;
    return Scaffold(
      appBar: AppBar(title: const Text('Связь телефонов')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 550),
          child: ListenableBuilder(
            listenable: s,
            builder: (_, _) => ListView(
              padding: const EdgeInsets.all(18),
              children: [
                if (s.connected) ...[
                  Panel([
                    title(
                      s.correctRole && !s.paused
                          ? 'Связь включена'
                          : 'Передача на паузе',
                    ),
                    Text(
                      s.channel == Channel.relay
                          ? 'Публичный сервис ntfy.sh'
                          : 'Свой WebDAV',
                    ),
                    gap,
                    Text(
                      s.correctRole
                          ? s.paused
                                ? 'Передача остановлена. Код пары сохранён.'
                                : s.message ?? 'Ожидание обновления'
                          : 'Вернитесь в исходную роль или отключите связь.',
                    ),
                    if (s.last != null)
                      Text('Последняя успешная операция: ${_time(s.last!)}'),
                    if (s.busy) ...[gap, const LinearProgressIndicator()],
                  ], tint: true),
                  if (s.correctRole) ...[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Автообновление'),
                      subtitle: const Text(
                        'При открытии и каждую минуту, пока приложение активно.',
                      ),
                      value: !s.paused,
                      onChanged: s.editing
                          ? null
                          : (v) => s.setOptions(pause: !v),
                    ),
                    if (!widget.partner) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Разрешено передавать'),
                        subtitle: Text(
                          s.fields.map((k) => sharedLabels[k]).join(' · '),
                        ),
                        trailing: const Icon(Icons.edit_outlined),
                        onTap: s.editing ? null : selectFields,
                      ),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.qr_code),
                        onPressed: _showKey,
                        label: const Text('Показать код подключения'),
                      ),
                    ],
                    FilledButton.icon(
                      icon: const Icon(Icons.sync),
                      onPressed: s.busy || s.editing || s.paused
                          ? null
                          : () => s.run(manual: true),
                      label: Text(
                        widget.partner
                            ? 'Проверить сейчас'
                            : 'Отправить сейчас',
                      ),
                    ),
                    gap,
                    if (s.history.isNotEmpty)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text(
                          widget.partner
                              ? 'Полученные сводки'
                              : 'История отправок',
                        ),
                        subtitle: const Text('До 20 операций, без значений'),
                        children: [
                          for (final event in s.history)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(_time(event.time)),
                              subtitle: Text(
                                event.keys
                                    .map((k) => sharedLabels[k])
                                    .join(' · '),
                              ),
                            ),
                        ],
                      ),
                  ],
                  gap,
                  OutlinedButton(
                    onPressed: s.editing ? null : disconnect,
                    child: const Text('Отключить связь'),
                  ),
                ] else ...[
                  title(
                    widget.partner
                        ? 'Получать сводки'
                        : 'Передавать автоматически',
                  ),
                  const Text(
                    'Оба телефона должны использовать один способ подключения. Это отдельно от разового QR.',
                  ),
                  gap,
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final value in Channel.values)
                        ChoiceChip(
                          label: Text(
                            value == Channel.relay
                                ? 'Без своего сервера'
                                : 'WebDAV',
                          ),
                          selected: value == channel,
                          onSelected: working
                              ? null
                              : (_) => setState(() {
                                  channel = value;
                                  consent = false;
                                  error = null;
                                }),
                        ),
                    ],
                  ),
                  gap,
                  if (channel == Channel.relay)
                    const Text(
                      'Через ntfy.sh. Сервис видит сетевые адреса, время, размер и название канала. Содержимое зашифровано. Хранение временное.',
                    )
                  else ...[
                    const Text(
                      'Укажите отдельную папку для пары. Файл snapshot.enc.json будет перезаписываться. Партнёру достаточно прав на чтение.',
                    ),
                    gap,
                    TextField(
                      controller: address,
                      autocorrect: false,
                      enableSuggestions: false,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'HTTPS-адрес папки',
                      ),
                    ),
                    gap,
                    TextField(
                      controller: user,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Логин WebDAV',
                      ),
                    ),
                    gap,
                    TextField(
                      controller: pass,
                      enableSuggestions: false,
                      autocorrect: false,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Пароль приложения',
                      ),
                    ),
                  ],
                  const Divider(height: 32),
                  if (widget.partner) ...[
                    title('Код с первого телефона'),
                    if (scan && cameraScanAvailable)
                      SizedBox(
                        height: 240,
                        child: MobileScanner(
                          onDetect: (capture) {
                            if (!mounted || !scan) return;
                            final value =
                                capture.barcodes.firstOrNull?.rawValue;
                            if (value == null) return;
                            setState(() {
                              scan = false;
                              if (value.startsWith('cpair1:') &&
                                  value.length < 100) {
                                pair.text = value;
                                error = null;
                              } else {
                                error =
                                    'Нужен QR подключения, не разовая сводка.';
                              }
                            });
                          },
                          errorBuilder: (_, _) => const Center(
                            child: Text(
                              'Камера недоступна. Вставьте код вручную.',
                            ),
                          ),
                        ),
                      ),
                    if (cameraScanAvailable)
                      OutlinedButton.icon(
                        onPressed: () => setState(() => scan = !scan),
                        icon: const Icon(Icons.qr_code_scanner),
                        label: Text(scan ? 'Закрыть камеру' : 'Сканировать код'),
                      ),
                    gap,
                    TextField(
                      controller: pair,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Или вставьте код пары',
                      ),
                    ),
                  ] else ...[
                    title('Что увидит партнёр?'),
                    for (final field in sharedLabels.entries)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(field.value),
                        value: fields.contains(field.key),
                        onChanged: working
                            ? null
                            : (v) => setState(() {
                                if (v == true) {
                                  fields.add(field.key);
                                } else {
                                  fields.remove(field.key);
                                }
                                consent = false;
                              }),
                      ),
                    const Text(
                      'История, симптомы, заметки и привычки остаются здесь. Изменения разрешённых полей отправляются без отдельного подтверждения.',
                    ),
                  ],
                  gap,
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      widget.partner
                          ? 'Разрешаю автоматическое получение'
                          : 'Разрешаю автоматическую отправку',
                    ),
                    subtitle: const Text(
                      'При открытии и пока приложение активно. Ключ хранится на устройстве.',
                    ),
                    value: consent,
                    onChanged: working
                        ? null
                        : (v) => setState(() => consent = v == true),
                  ),
                  if (error != null || s.message != null)
                    Text(
                      error ?? s.message!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  gap,
                  FilledButton(
                    onPressed:
                        working ||
                            s.editing ||
                            !consent ||
                            (widget.partner
                                ? pair.text.trim().isEmpty
                                : fields.isEmpty)
                        ? null
                        : connect,
                    child: Text(
                      widget.partner
                          ? 'Подключиться'
                          : 'Создать связь и показать QR',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyDialog extends StatefulWidget {
  const _KeyDialog(this.code);
  final String code;
  @override
  State<_KeyDialog> createState() => _KeyState();
}

class _KeyState extends State<_KeyDialog> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused &&
        mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Код подключения'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'На втором телефоне: «Для партнёра» → «Связать телефоны». Показывайте код только партнёру: это ключ ко всем будущим сводкам.',
          ),
          gap,
          SizedBox.square(
            dimension: 215,
            child: QrImageView(
              data: widget.code,
              backgroundColor: Colors.white,
              padding: const EdgeInsets.all(16),
            ),
          ),
          ExpansionTile(
            title: const Text('Код текстом'),
            children: [SelectableText(widget.code)],
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Скрыть'),
      ),
    ],
  );
}
