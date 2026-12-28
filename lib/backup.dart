import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'cycle.dart';
import 'journal.dart';
import 'files.dart';
import 'style.dart';

final _aes = AesGcm.with256bits();
final _header = utf8.encode('nearher-preview:backup:v1');
const _prefix = 'nh-backup-1:';
Future<String> backupCode() async =>
    '$_prefix${base64Url.encode(await (await _aes.newSecretKey()).extractBytes())}';
SecretKey _key(String code) {
  if (!code.startsWith(_prefix) || code.length != _prefix.length + 44) {
    throw const FormatException();
  }
  final b = base64Url.decode(code.substring(_prefix.length));
  if (b.length != 32 || '$_prefix${base64Url.encode(b)}' != code) {
    throw const FormatException();
  }
  return SecretKey(b);
}

Future<String> sealJournal(Journal j, String code) async {
  if (j.partner != false) throw const FormatException();
  final data = j.json()
    ..remove('deviceLock')
    ..remove('appPin')
    ..remove('lastBackup');
  final bytes = utf8.encode(jsonEncode(data));
  if (bytes.length > 740000) throw const FormatException();
  final box = await _aes.encrypt(bytes, secretKey: _key(code), aad: _header);
  return jsonEncode({
    'nearherBackup': 1,
    'box': base64Url.encode(box.concatenation()),
  });
}

Future<Journal> unsealJournal(String input, String code) async {
  if (input.length > 1048576) throw const FormatException();
  final data = jsonDecode(input);
  if (data is! Map ||
      data.length != 2 ||
      data['nearherBackup'] != 1 ||
      data['box'] is! String) {
    throw const FormatException();
  }
  final box = SecretBox.fromConcatenation(
    base64Url.decode(data['box']),
    nonceLength: 12,
    macLength: 16,
  );
  final bytes = await _aes.decrypt(box, secretKey: _key(code), aad: _header);
  final j = Journal.read(utf8.decode(bytes));
  if (j.partner != false ||
      j.deviceLock ||
      j.appPin ||
      j.limit < 2 ||
      j.limit > 13 ||
      j.periodHint < 2 ||
      j.periodHint > 10 ||
      j.fallback < 21 ||
      j.fallback > 45 ||
      j.routines.length > 5 ||
      j.dates.length > 3 ||
      j.partnerDates.length > 3 ||
      j.days.length > 50000) {
    throw const FormatException();
  }
  for (final d in [
    ...j.dates.values,
    ...j.partnerDates.values,
    ...j.feelings.keys,
  ]) {
    date(d);
  }
  for (final entry in j.entries.values) {
    for (final k in ['pain', 'mood', 'desire', 'cervix', 'cervical_mucus']) {
      final v = entry[k];
      if (v != null && (v is! int || v < 1 || v > 5)) {
        throw const FormatException();
      }
    }
    final temp = entry['temperature'];
    if (temp != null && (temp is! num || temp < 35 || temp > 40)) {
      throw const FormatException();
    }
    if (entry['note'] != null && entry['note'] is! String) {
      throw const FormatException();
    }
  }
  return j;
}

class BackupPage extends StatefulWidget {
  const BackupPage({super.key, this.source, this.restore, this.onSaved});

  /// Called after the backup file was handed to the share sheet.
  final VoidCallback? onSaved;
  final Journal? source;
  final Future<void> Function(Journal)? restore;
  @override
  State<BackupPage> createState() => _BackupState();
}

class _BackupState extends State<BackupPage> {
  final input = TextEditingController();
  String? code, error;
  bool kept = false, busy = false;
  Journal? candidate;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } catch (_) {
      error = widget.source != null
          ? 'Не удалось подготовить копию. Попробуйте снова.'
          : 'Не удалось восстановить копию. Проверьте код и файл резервной копии.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.source;
    return Scaffold(
      appBar: AppBar(
        title: Text(j == null ? 'Восстановление' : 'Резервная копия'),
        actions: const [HelpButton(HelpSection.backup)],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (j != null) ...[
                title('Личная резервная копия'),
                Text(
                  'Дней с записями: ${j.entries.length} · Привычек: ${j.routines.length}',
                ),
                gap,
                const Text(
                  'Копия включает личный дневник, календарь, настройки и данные обеих ролей на этом устройстве. Это не сводка партнёру. Блокировка телефона не переносится.',
                ),
                gap,
                if (code == null)
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            code = await backupCode();
                          }),
                    child: const Text('Создать код восстановления'),
                  )
                else ...[
                  Panel([
                    title('Сохраните код отдельно'),
                    const Text(
                      'Без него открыть файл нельзя. Не отправляйте код вместе с копией.',
                    ),
                    gap,
                    SelectableText(code!),
                  ]),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Я сохранила код отдельно'),
                    value: kept,
                    onChanged: (v) => setState(() => kept = v == true),
                  ),
                  FilledButton(
                    onPressed: busy || !kept
                        ? null
                        : () => run(() async {
                            final sealed = await sealJournal(j, code!);
                            if (mounted) {
                              await shareTextFile(
                                sealed,
                                'nearher-backup-${iso(DateTime.now())}.json',
                              );
                              widget.onSaved?.call();
                            }
                          }),
                    child: const Text('Сохранить зашифрованный файл'),
                  ),
                ],
                gap,
                const Text(
                  'Для восстановления выберите «Из резервной копии» при первом запуске на новом устройстве.',
                ),
              ] else if (candidate == null) ...[
                title('Открыть резервную копию'),
                const Text(
                  'Нужны файл резервной копии и соответствующий код. Код пары для этого не подходит.',
                ),
                gap,
                TextField(
                  controller: input,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: tr('Код восстановления'),
                  ),
                ),
                gap,
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final raw = await pickSummary(history: true);
                          if (raw == null || !mounted) return;
                          candidate = await unsealJournal(
                            raw,
                            input.text.trim(),
                          );
                          if (mounted) input.clear();
                        }),
                  child: const Text('Выбрать и проверить файл'),
                ),
              ] else ...[
                title('Копия проверена'),
                Text(
                  'Дней менструации: ${candidate!.days.length}\nЗаписей: ${candidate!.entries.length}\nПривычек: ${candidate!.routines.length}',
                ),
                gap,
                const Text('После восстановления настройте блокировку заново.'),
                gap,
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          await widget.restore!(candidate!);
                          if (context.mounted) Navigator.pop(context);
                        }),
                  child: const Text('Восстановить на этом устройстве'),
                ),
              ],
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
