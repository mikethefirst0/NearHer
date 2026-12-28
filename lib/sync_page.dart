import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import 'package:qr_flutter/qr_flutter.dart';

import 'qr_camera.dart';

import 'envelope.dart';
import 'guard.dart';
import 'qr_photo_stub.dart' if (dart.library.io) 'qr_photo.dart';
import 'style.dart';
import 'feel.dart';
import 'partner_summary.dart';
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
      onTap: () => Feel.push(
        context,
        MaterialPageRoute(builder: (_) => ConnectionPage(sync, partner)),
      ),
    ),
  );
}

class ConnectionPage extends StatefulWidget {
  const ConnectionPage(
    this.sync,
    this.partner, {
    super.key,
    this.photo = pickQrPhoto,
  });
  final Future<String?> Function() photo;
  final PairSync sync;
  final bool partner;
  @override
  State<ConnectionPage> createState() => _ConnectionState();
}

class _ConnectionState extends State<ConnectionPage>
    with WidgetsBindingObserver {
  late bool showMethods = widget.sync.journal().advanced;
  Channel channel = Channel.relay;
  final fields = <String>{};
  final address = TextEditingController(),
      user = TextEditingController(),
      pass = TextEditingController(),
      pair = TextEditingController();
  bool working = false, scan = false, consent = false;
  String? identifier;
  int codeRevision = 0;
  Future<void> validatePair(String raw, {bool fill = false}) async {
    final rev = ++codeRevision;
    final value = raw.trim();
    setState(() {
      scan = false;
      consent = false;
      identifier = null;
      error = null;
      if (fill) pair.clear();
    });
    if (value.isEmpty) return;
    try {
      if (value.length > 100) throw const FormatException();
      await readCode(value);
      if (!mounted || codeRevision != rev) return;
      setState(() {
        if (fill) pair.text = value;
        identifier = codeLabel(value);
      });
    } catch (_) {
      if (mounted && codeRevision == rev && (fill || value.length >= 60)) {
        setState(() => error = 'Нужен действующий код пары, не сводка.');
      }
    }
  }

  Future<void> fromPhoto() async {
    if (working) return;
    setState(() {
      scan = false;
      working = true;
      consent = false;
      error = null;
    });
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final value = await widget.photo();
      if (value != null && mounted) await validatePair(value, fill: true);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Нужен снимок с одним QR-кодом до 10 МБ.');
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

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
            onPressed: () {
              Feel.warning();
              Navigator.pop(ctx, true);
            },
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

  Widget preview(Set<String> choice, {bool paused = false}) =>
      PreviewSummaryButton(
        count: choice.length,
        automatic: true,
        paused: paused,
        buildPayload: () =>
            outbound(widget.sync.journal(), choice, widget.sync.clock()),
      );

  Future<void> clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Очистить журнал обмена?'),
        content: const Text(
          'Удалится только список операций на этом телефоне. Время последнего обмена, связь и сводка сохранятся. Уже отправленные данные не отзываются.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Очистить'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final ok = await widget.sync.clearHistory();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Журнал очищен на этом устройстве.'
              : 'Не удалось очистить журнал. Повторите позже.',
        ),
      ),
    );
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
                preview(selected, paused: s.paused),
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
      appBar: AppBar(
        actions: const [HelpButton(HelpSection.sync)],
        title: const Text('Связь телефонов'),
      ),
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
                      preview(s.fields, paused: s.paused),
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
                    if (s.history.isEmpty)
                      Text(
                        widget.partner
                            ? 'В журнале пока нет полученных сводок.'
                            : 'В журнале пока нет отправок. Разовые QR и файлы здесь не учитываются.',
                      ),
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
                          TextButton.icon(
                            onPressed: s.busy || s.editing
                                ? null
                                : clearHistory,
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Очистить журнал'),
                          ),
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
                  if (!showMethods)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        icon: const Icon(Icons.tune_rounded),
                        label: const Text('Другой способ подключения'),
                        onPressed: working
                            ? null
                            : () => setState(() => showMethods = true),
                      ),
                    ),
                  if (showMethods)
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
                            onSelected: Feel.tick(
                              working
                                  ? null
                                  : (_) => setState(() {
                                      channel = value;
                                      consent = false;
                                      error = null;
                                    }),
                            ),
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
                      decoration: InputDecoration(
                        labelText: tr('HTTPS-адрес папки'),
                      ),
                    ),
                    gap,
                    TextField(
                      controller: user,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: tr('Логин WebDAV'),
                      ),
                    ),
                    gap,
                    TextField(
                      controller: pass,
                      enableSuggestions: false,
                      autocorrect: false,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: tr('Пароль приложения'),
                      ),
                    ),
                  ],
                  const Divider(height: 32),
                  if (widget.partner) ...[
                    title('Код с первого телефона'),
                    if (scan && cameraScanAvailable)
                      QrCamera(
                        onRead: (value) {
                          if (mounted && scan && !working) {
                            validatePair(value, fill: true);
                          }
                        },
                      ),
                    if (cameraScanAvailable)
                      OutlinedButton.icon(
                        onPressed: working
                            ? null
                            : () {
                                FocusScope.of(context).unfocus();
                                setState(() {
                                  scan = !scan;
                                  consent = false;
                                  error = null;
                                });
                              },
                        icon: const Icon(Icons.qr_code_scanner),
                        label: Text(
                          scan ? 'Закрыть камеру' : 'Сканировать код',
                        ),
                      ),
                    if (cameraScanAvailable)
                      TextButton.icon(
                        onPressed: working ? null : fromPhoto,
                        icon: const Icon(Icons.image_outlined),
                        label: const Text('QR из изображения'),
                      ),
                    gap,
                    TextField(
                      controller: pair,
                      enabled: !working,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      onChanged: (v) => validatePair(v),
                      decoration: InputDecoration(
                        labelText: tr('Или вставьте код пары'),
                        suffixIcon: pair.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: tr('Очистить код пары'),
                                onPressed: working
                                    ? null
                                    : () => validatePair('', fill: true),
                                icon: const Icon(Icons.clear),
                              ),
                      ),
                    ),
                    if (identifier != null)
                      Text('Сверьте на обоих телефонах: $identifier'),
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
                    preview(fields),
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
                                ? identifier == null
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
  bool copied = false;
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
    if ((state == AppLifecycleState.inactive ||
            state == AppLifecycleState.paused) &&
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
          Text('Идентификатор: ${codeLabel(widget.code)}'),
          ExpansionTile(
            title: const Text('Код текстом'),
            children: [
              SelectableText(widget.code),
              TextButton.icon(
                key: const ValueKey('copy-pair-code'),
                icon: const Icon(Icons.copy_rounded),
                label: Text(copied ? 'Скопировано' : 'Скопировать код'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: widget.code));
                  if (mounted) setState(() => copied = true);
                },
              ),
              if (copied)
                const Text(
                  'Код остаётся в буфере обмена. Вставьте его только партнёру, затем скопируйте любой другой текст.',
                ),
            ],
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
