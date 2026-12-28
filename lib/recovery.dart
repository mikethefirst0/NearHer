import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'backup.dart';
import 'cycle.dart';
import 'files.dart';
import 'journal.dart';
import 'style.dart';
import 'feel.dart';

/// Shown instead of the app when the stored diary did not open cleanly.
/// Nothing on the phone changes until the user picks an action.
class RecoveryPage extends StatefulWidget {
  const RecoveryPage({
    super.key,
    required this.store,
    required this.onOpen,
    this.found,
    this.source = LoadSource.fresh,
  });
  final LocalStore store;
  final ValueChanged<Journal> onOpen;

  /// What could still be read: a repaired diary or the previous good copy.
  final Journal? found;
  final LoadSource source;
  @override
  State<RecoveryPage> createState() => _RecoveryState();
}

class _RecoveryState extends State<RecoveryPage> {
  late Journal? found = widget.found;
  late LoadSource source = widget.source;
  bool busy = false;
  String? error;

  Future<void> run(Future<void> Function() task, String failure) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } catch (_) {
      error = failure;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> retry() => run(() async {
    final (j, from) = await widget.store.open();
    if (from == LoadSource.primary || from == LoadSource.fresh) {
      return widget.onOpen(j);
    }
    found = j;
    source = from;
  }, 'Записи по-прежнему не открываются.');

  Future<void> export() => run(() async {
    final data = await widget.store.raw();
    if (data == null || data.isEmpty) throw StateError('empty');
    await shareTextFile(data, 'nearher-data-${iso(DateTime.now())}.json');
  }, 'Не удалось сохранить файл. Попробуйте снова.');

  Future<void> startOver() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Начать заново?'),
        content: const Text(
          'Откроется пустой дневник. Прежние данные останутся на телефоне до первой отметки, потом заменятся. Сначала сохраните их в файл.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            key: const ValueKey('recovery-reset-confirm'),
            onPressed: () {
              Feel.warning();
              Navigator.pop(ctx, true);
            },
            child: const Text('Начать заново'),
          ),
        ],
      ),
    );
    if (sure == true) widget.onOpen(Journal());
  }

  @override
  Widget build(BuildContext context) {
    final j = found;
    final skipped = j?.skipped.length ?? 0;
    final (heading, detail) = switch (source) {
      LoadSource.repaired => (
        'Записи открылись не полностью',
        skipped > 0
            ? 'Часть данных повреждена. Не прочитано дней: $skipped. Остальное на месте, на телефоне пока ничего не изменено.'
            : 'Часть настроек повреждена и заменена стандартными. Записи на месте, на телефоне пока ничего не изменено.',
      ),
      LoadSource.spare => (
        'Открыта предыдущая копия записей',
        'Последнее сохранение повреждено, поэтому найдена копия, сделанная раньше. Недавние изменения могли в неё не попасть.',
      ),
      _ => (
        'Не удалось открыть записи',
        'Данные на телефоне не изменены. Выберите, что сделать.',
      ),
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                Icon(
                  Icons.healing_outlined,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
                gap,
                Text(
                  heading,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                gap,
                Text(detail, textAlign: TextAlign.center),
                gap,
                if (j != null)
                  FilledButton(
                    key: const ValueKey('recovery-continue'),
                    onPressed: busy ? null : () => widget.onOpen(j),
                    child: const Text('Продолжить с тем, что открылось'),
                  )
                else
                  FilledButton(
                    key: const ValueKey('recovery-retry'),
                    onPressed: busy ? null : retry,
                    child: const Text('Повторить'),
                  ),
                gap,
                OutlinedButton.icon(
                  key: const ValueKey('recovery-export'),
                  onPressed: busy ? null : export,
                  icon: const Icon(Icons.ios_share_outlined),
                  label: const Text('Сохранить данные в файл'),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Файл не зашифрован. Отправляйте его только себе.',
                    textAlign: TextAlign.center,
                  ),
                ),
                gap,
                OutlinedButton.icon(
                  key: const ValueKey('recovery-backup'),
                  onPressed: busy
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => BackupPage(
                              restore: (copy) async {
                                await widget.store.save(copy);
                                widget.onOpen(copy);
                              },
                            ),
                          ),
                        ),
                  icon: const Icon(Icons.settings_backup_restore),
                  label: const Text('Восстановить из резервной копии'),
                ),
                if (j == null) ...[
                  gap,
                  TextButton(
                    key: const ValueKey('recovery-reset'),
                    onPressed: busy ? null : startOver,
                    child: const Text('Начать заново'),
                  ),
                ],
                if (busy) const LinearProgressIndicator(),
                if (error != null) ...[
                  gap,
                  Text(
                    error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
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
