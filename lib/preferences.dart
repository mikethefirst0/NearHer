import 'package:material_ui/material_ui.dart';

import 'style.dart';
import 'journal.dart';
import 'guard.dart';
import 'diary.dart';
import 'transfer.dart';
import 'backup.dart';
import 'daily.dart';

Widget startPage(
  BuildContext context,
  ValueChanged<bool> role,
  VoidCallback example,
  Future<void> Function(Journal) restore,
) {
  return Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    Icons.spa_outlined,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                gap,
                Text(
                  'NearHer',
                  style: Theme.of(context).textTheme.displayMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                gap,
                title('Как вы хотите начать?'),
                const Text(
                  'Тестовая версия. Используйте только вымышленные данные. Основное приложение останется без изменений.',
                ),
                gap,
                FilledButton(
                  onPressed: () => role(false),
                  child: const Text('Для себя'),
                ),
                gap,
                OutlinedButton(
                  onPressed: () => role(true),
                  child: const Text('Для партнёра'),
                ),
                gap,
                TextButton(
                  onPressed: () {
                    example();
                    role(false);
                  },
                  child: const Text('Посмотреть на примере'),
                ),
                TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BackupPage(restore: restore),
                    ),
                  ),
                  child: const Text('Из резервной копии'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void settings(
  BuildContext context,
  Journal j,
  ValueChanged<VoidCallback> change,
  ValueChanged<bool> role,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => StatefulBuilder(
      builder: (ctx, update) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: title('Настройки')),
                CloseButton(onPressed: () => Navigator.pop(sheet)),
              ],
            ),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(sheet);
                role(!j.partner!);
              },
              child: Text(
                j.partner!
                    ? 'Перейти в режим «Для себя»'
                    : 'Перейти в режим партнёра',
              ),
            ),
            gap,
            if (androidDevice) const DailyTile(),
            const Text('Оформление'),
            Wrap(
              spacing: 8,
              children: [
                for (final name in [
                  'Система',
                  'Роза',
                  'Океан',
                  'Тёмная',
                  'AMOLED',
                ])
                  ChoiceChip(
                    label: Text(name),
                    selected: j.theme == name,
                    onSelected: (_) {
                      change(() => j.theme = name);
                      update(() {});
                    },
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Нейтральный заголовок'),
              subtitle: const Text(
                'Заменяет заголовок на «Мой день» и скрывает справочник близости. Не блокирует приложение.',
              ),
              value: j.discreet,
              onChanged: (v) {
                change(() => j.discreet = v);
                update(() {});
              },
            ),
            if (androidDevice)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Блокировка при выходе'),
                subtitle: const Text(
                  'Вход по биометрии или коду телефона. Не шифрует локальные записи.',
                ),
                value: j.deviceLock,
                onChanged: (v) async {
                  final ok = await confirmDevice();
                  if (!ctx.mounted) return;
                  if (!ok) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Подтвердите вход с помощью блокировки телефона.',
                        ),
                      ),
                    );
                    return;
                  }
                  change(() => j.deviceLock = v);
                  update(() {});
                },
              ),
            if (j.partner == false) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline),
                title: const Text('Резервная копия'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  ctx,
                  MaterialPageRoute(builder: (_) => BackupPage(source: j)),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.import_export_rounded),
                title: const Text('Импорт и экспорт циклов'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  ctx,
                  MaterialPageRoute(builder: (_) => TransferPage(j, change)),
                ),
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Мой дневник'),
                subtitle: Text(
                  'Показателей: ${labels.length - j.disabledFields.length} из ${labels.length}',
                ),
                children: [
                  const Text(
                    'Скрытые поля останутся в истории. Изменяется только форма ввода.',
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final e in labels.entries)
                        FilterChip(
                          label: Text(e.value),
                          selected: !j.disabledFields.contains(e.key),
                          onSelected: (v) {
                            if (!v &&
                                j.disabledFields.length == labels.length - 1) {
                              return;
                            }
                            change(() {
                              if (v) {
                                j.disabledFields.remove(e.key);
                              } else {
                                j.disabledFields.add(e.key);
                              }
                            });
                            update(() {});
                          },
                        ),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Подсказки по самочувствию'),
                    value: j.guidance,
                    onChanged: (v) {
                      change(() => j.guidance = v);
                      update(() {});
                    },
                  ),
                  for (final note in j.notes)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(note),
                      trailing: IconButton(
                        tooltip: 'Убрать фразу',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          change(() => j.notes.remove(note));
                          update(() {});
                        },
                      ),
                    ),
                  TextButton.icon(
                    icon: const Icon(Icons.favorite_outline),
                    label: const Text('Добавить слова поддержки'),
                    onPressed: () async {
                      String text = '';
                      final result = await showDialog<String>(
                        context: ctx,
                        builder: (d) => AlertDialog(
                          title: const Text('Фраза для себя'),
                          content: TextField(
                            maxLength: 140,
                            maxLines: 3,
                            onChanged: (v) => text = v.trim(),
                            decoration: const InputDecoration(
                              hintText: 'Появится в дни усталости или боли',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(d),
                              child: const Text('Отмена'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(d, text),
                              child: const Text('Добавить'),
                            ),
                          ],
                        ),
                      );
                      if (ctx.mounted &&
                          result != null &&
                          result.isNotEmpty &&
                          !j.notes.contains(result)) {
                        change(() => j.notes.add(result));
                        update(() {});
                      }
                    },
                  ),
                ],
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Расчёт цикла'),
                children: [
                  const Text(
                    'Если есть только начало первого цикла, используем вашу оценку. Затем прогноз строится по средней длине из истории.',
                  ),
                  const Text(
                    'Пока нет завершённых циклов, для планирования используется начальная длительность менструации.',
                  ),
                  for (final field in [true, false, null])
                    Builder(
                      builder: (_) {
                        final n = field == null
                            ? j.periodHint
                            : field
                            ? j.fallback
                            : j.limit;
                        final min = field == true ? 21 : 2,
                            max = field == null
                                ? 10
                                : field
                                ? 45
                                : 13;
                        void step(int d) {
                          change(() {
                            if (field == null) {
                              j.periodHint = n + d;
                            } else if (field) {
                              j.fallback = n + d;
                            } else {
                              j.limit = n + d;
                            }
                          });
                          update(() {});
                        }

                        return Column(
                          children: [
                            gap,
                            Text(
                              field == null
                                  ? 'Менструация, дней'
                                  : field
                                  ? 'Начальная длина, дней'
                                  : 'Циклов в истории с текущим',
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton.filledTonal(
                                  tooltip: 'Уменьшить',
                                  onPressed: n > min ? () => step(-1) : null,
                                  icon: const Icon(Icons.remove),
                                ),
                                SizedBox(
                                  width: 70,
                                  child: Text(
                                    '$n',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(ctx).textTheme.titleLarge,
                                  ),
                                ),
                                IconButton.filledTonal(
                                  tooltip: 'Увеличить',
                                  onPressed: n < max ? () => step(1) : null,
                                  icon: const Icon(Icons.add),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Приостановить прогнозы'),
                value: j.paused,
                onChanged: (v) {
                  change(() => j.paused = v);
                  update(() {});
                },
              ),
            ],
            gap,
            gap,
            const Text(
              'NearHer 1.0.0 · Локальные записи не шифруются. Смена роли не защищает данные.',
            ),
          ],
        ),
      ),
    ),
  );
}
