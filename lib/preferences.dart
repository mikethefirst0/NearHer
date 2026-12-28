import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;

import 'sync.dart';
import 'sync_page.dart';

import 'style.dart';
import 'feel.dart';
import 'cycle.dart';
import 'cycle_profile.dart';
import 'planning.dart';
import 'journal.dart';
import 'guard.dart';
import 'diary.dart';
import 'transfer.dart';
import 'backup.dart';
import 'data_center_ui.dart';
import 'updater.dart';
import 'app_pin.dart';
import 'app_pin_ui.dart';
import 'pause_periods_ui.dart';
import 'daily.dart';
import 'support_ui.dart';
import 'welcome.dart';
import 'forher_art.dart';
import 'intimacy.dart';

void settings(
  BuildContext context,
  Journal j,
  ValueChanged<VoidCallback> change,
  ValueChanged<bool> role,
  PairSync sync,
  VoidCallback once, {
  bool connection = false,
  PinStore? pinStore,
}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SettingsPage(
        j,
        change,
        role,
        sync,
        once,
        connection: connection,
        pinStore: pinStore,
      ),
    ),
  );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage(
    this.j,
    this.change,
    this.role,
    this.sync,
    this.once, {
    this.connection = false,
    this.pinStore,
    super.key,
  });
  final bool connection;
  final PinStore? pinStore;
  final Journal j;
  final ValueChanged<VoidCallback> change;
  final ValueChanged<bool> role;
  final PairSync sync;
  final VoidCallback once;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final search = TextEditingController();
  final scroll = ScrollController();
  late String selected = widget.connection ? 'Связь' : 'Все';
  String? version;
  @override
  void initState() {
    super.initState();
    if (androidDevice) readVersion();
  }

  Future<void> readVersion() async {
    try {
      final value = await const MethodChannel('nearher/about')
          .invokeMethod<String>('version');
      if (mounted) setState(() => version = value);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  void select(String name) {
    FocusScope.of(context).unfocus();
    search.clear();
    setState(() => selected = name);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext ctx) {
    final j = widget.j;
    final change = widget.change;
    final role = widget.role;
    final partner = j.partner == true;
    final color = Theme.of(ctx).colorScheme;
    String norm(String value) => value.toLowerCase().replaceAll('ё', 'е');
    final query = norm(search.text.trim());
    bool matches(String terms) =>
        query.isNotEmpty &&
        query.split(RegExp(r'\s+')).every(norm(tr(terms)).contains);
    final diary =
        'мой дневник показатели симптомы поля ${labels.values.map(tr).join(' ')}';
    const forecast =
        'месячные менструация расчёт цикла прогноз пауза паузы приостановить датированные периоды отпуск болезнь лактация скрыть даты длина регулярность фертильное окно овуляция контрацепция роды после родов перименопауза нерегулярный';
    final groups = <String, (IconData, String, List<Widget>)>{
      if (!partner)
        'Цикл': (
          Icons.calendar_month_outlined,
          '$diary $forecast',
          [
            ExpansionTile(
              key: ValueKey(('diary', matches(diary))),
              initiallyExpanded: matches(diary),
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
                        onSelected: Feel.tick((v) {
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
                          if (mounted) setState(() {});
                        }),
                      ),
                  ],
                ),
              ],
            ),
            ExpansionTile(
              key: ValueKey(('forecast', matches(forecast))),
              initiallyExpanded: matches(forecast),
              tilePadding: EdgeInsets.zero,
              title: const Text('Расчёт цикла'),
              subtitle: Text(
                j.autoLengths
                    ? 'По истории'
                    : 'Вручную: ${j.fallback} и ${j.periodHint} дн.',
              ),
              children: [
                CycleProfile(j, (edit) {
                  change(edit);
                  if (mounted) setState(() {});
                }),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Приостановить прогнозы'),
              value: j.paused,
              onChanged: (v) {
                change(() => j.paused = v);
                if (mounted) setState(() {});
              },
            ),
            ListTile(
              key: const ValueKey('open-pause-ranges'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_busy_outlined),
              title: const Text('Периоды паузы'),
              subtitle: Text(
                j.pauseRanges.isEmpty
                    ? 'Скрыть прогноз в выбранные даты'
                    : 'Периодов: ${j.pauseRanges.length}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PausePeriodsPage(j, change),
                  ),
                );
                if (mounted) setState(() {});
              },
            ),
          ],
        ),
      'Вид': (
        Icons.palette_outlined,
        'оформление тема светлая тёмная роза океан система amoled язык language english русский уведомления напоминания время расширенный режим дополнительные параметры меньше движения анимация анимации доступность qr',
        [
          if (androidDevice) DailyTile(forecast: !partner, paused: j.paused),
          const Text('Оформление'),
          Wrap(
            spacing: 8,
            children: [
              for (final name in Journal.themes)
                if (name != Journal.materialYou ||
                    systemAccent != null ||
                    j.theme == name)
                  ChoiceChip(
                    key: ValueKey('theme-$name'),
                    label: Text(name),
                    selected: j.theme == name,
                    onSelected: Feel.tick((_) {
                      change(() => j.theme = name);
                      if (mounted) setState(() {});
                    }),
                  ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Язык'),
          Wrap(
            spacing: 8,
            children: [
              for (final e in languages.entries)
                ChoiceChip(
                  key: ValueKey('language-${e.key}'),
                  label: Text(e.value),
                  selected: j.language == e.key,
                  onSelected: Feel.tick((_) {
                    change(() => j.language = e.key);
                    if (mounted) setState(() {});
                  }),
                ),
            ],
          ),
          const Divider(height: 24),
          SwitchListTile(
            key: const ValueKey('haptics'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Вибрация'),
            subtitle: const Text('Тактильный отклик на касания и сохранения.'),
            value: j.haptics,
            onChanged: (v) {
              change(() => j.haptics = v);
              Feel.enabled = v;
              Feel.select();
              setState(() {});
            },
          ),
          SwitchListTile(
            key: const ValueKey('reduce-motion'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Меньше движения'),
            subtitle: const Text(
              'Без анимации графиков и автопрокрутки QR. Системное ограничение действует всегда.',
            ),
            value: j.reduceMotion,
            onChanged: (v) {
              change(() => j.reduceMotion = v);
              setState(() {});
            },
          ),
          SwitchListTile(
            key: const ValueKey('advanced-mode'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Расширенный режим'),
            subtitle: const Text(
              'Показывает варианты подключения и технические сведения. Не меняет обмен и защиту данных.',
            ),
            value: j.advanced,
            onChanged: (v) {
              change(() => j.advanced = v);
              setState(() {});
            },
          ),
        ],
      ),
      'Связь': (
        Icons.phonelink_outlined,
        'телефоны синхронизация обмен автообновление партнёр сводка qr код сканировать передача webdav ntfy подключение вкладка пара вкладку скрыть только для себя личный режим forher значок иконка',
        [
          if (!partner)
            ListenableBuilder(
              listenable: widget.sync,
              builder: (_, _) {
                final s = widget.sync;
                final blocked =
                    s.loading ||
                    s.editing ||
                    s.busy ||
                    s.connected && !s.paused;
                return SwitchListTile(
                  key: const ValueKey('personal-mode'),
                  contentPadding: EdgeInsets.zero,
                  secondary: const CustomPaint(
                    size: Size.square(40),
                    painter: ForHerArt(),
                  ),
                  title: const Text('Только для себя · ForHer'),
                  subtitle: Text(
                    blocked
                        ? 'Сначала приостановите обмен в настройках связи.'
                        : j.personalOnly
                        ? 'Обмен выключен. Отключите этот режим, чтобы вернуть значок NearHer и настройки пары.'
                        : 'На Android появится значок с женским силуэтом. Вкладка «Пара» и обмен будут недоступны. Записи сохранятся.',
                  ),
                  value: j.personalOnly,
                  onChanged: blocked
                      ? null
                      : (v) {
                          change(() => j.personalOnly = v);
                          setState(() {});
                        },
                );
              },
            ),
          if (!partner && !j.personalOnly)
            SwitchListTile(
              key: const ValueKey('pair-tab-toggle'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Показывать вкладку «Пара»'),
              subtitle: const Text(
                'Скрытие вкладки не останавливает обмен. Важные даты останутся в календаре.',
              ),
              value: j.showPairTab,
              onChanged: (v) {
                change(() => j.showPairTab = v);
                setState(() {});
              },
            ),
          if (androidDevice && !j.personalOnly) SyncTile(widget.sync, partner),
          if (androidDevice && j.personalOnly)
            ListenableBuilder(
              listenable: widget.sync,
              builder: (_, _) => widget.sync.connected && !widget.sync.paused
                  ? SyncTile(widget.sync, partner)
                  : const SizedBox.shrink(),
            ),
          if (!j.personalOnly)
            ListTile(
              key: const ValueKey('settings-qr'),
              contentPadding: EdgeInsets.zero,
              leading: Icon(partner ? Icons.qr_code_scanner : Icons.qr_code),
              title: Text(partner ? 'Получить сводку' : 'Разовая сводка'),
              subtitle: Text(
                partner
                    ? 'Сканировать QR или открыть файл'
                    : 'Выбрать данные для QR или файла',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(ctx);
                widget.once();
              },
            ),
          if (j.advanced && !j.personalOnly)
            const Text(
              'Автообмен: ntfy.sh или WebDAV. Одноразовый QR работает отдельно. Для него шифрование выбирается при создании сводки.',
            ),
        ],
      ),
      'Приватность': (
        Icons.lock_outline,
        'блокировка безопасность нейтральный заголовок биометрия пароль защита выход отпечаток скрыть данные резервная копия импорт экспорт csv перенос шифрование flo фло clue клю drip json peri центр управления данными удаление очистить выборочно история пин pin код цифры',
        [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Нейтральный заголовок'),
            subtitle: const Text(
              'Заменяет заголовок на «Мой день», скрывает справочник близости и фертильное окно. Не блокирует приложение.',
            ),
            value: j.discreet,
            onChanged: (v) {
              change(() => j.discreet = v);
              if (mounted) setState(() {});
            },
          ),
          if (androidDevice)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Блокировка при выходе'),
              subtitle: const Text(
                'Вход по биометрии или коду телефона. Скрывает экран в списке недавних приложений и на снимках. Не шифрует локальные записи.',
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
                if (mounted) setState(() {});
              },
            ),
          ListTile(
            key: const ValueKey('open-pin'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.dialpad),
            title: const Text('PIN-код приложения'),
            subtitle: Text(
              j.appPin
                  ? 'Включён · запрашивается при запуске'
                  : 'Необязательный код из 4–8 цифр',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Feel.push(
              ctx,
              MaterialPageRoute(
                builder: (_) =>
                    PinSettingsPage(j, widget.change, store: widget.pinStore),
              ),
            ),
          ),
          if (!partner) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lock_outline),
              title: const Text('Резервная копия'),
              subtitle: Text(
                key: const ValueKey('backup-age'),
                j.lastBackup == null
                    ? 'Копии ещё нет. Записи хранятся только на этом телефоне.'
                    : 'Последняя копия: ${pretty(date(j.lastBackup!))} ${date(j.lastBackup!).year} · ${relativeDay(date(j.lastBackup!), DateTime.now())}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Feel.push(
                ctx,
                MaterialPageRoute(
                  builder: (_) => BackupPage(
                    source: j,
                    onSaved: () =>
                        change(() => j.lastBackup = iso(DateTime.now())),
                  ),
                ),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.import_export_rounded),
              title: const Text('Импорт и экспорт циклов'),
              subtitle: const Text('Flo, Clue, Drip · JSON и CSV'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Feel.push(
                ctx,
                MaterialPageRoute(builder: (_) => TransferPage(j, change)),
              ),
            ),
          ],
          ListTile(
            key: const ValueKey('open-data-center'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.inventory_2_outlined),
            title: const Text('Центр управления данными'),
            subtitle: const Text('Состав, предпросмотр и удаление записей'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Feel.push(
              ctx,
              MaterialPageRoute(
                builder: (_) =>
                    DataCenterPage(j, civil(DateTime.now()), change),
              ),
            ),
          ),
          const UpdateTile(),
          const Divider(height: 24),
          const Text(
            'Локальные записи не зашифрованы. Смена роли не ограничивает доступ к ним.',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.help_outline_rounded),
            title: const Text('Как работает шифрование'),
            subtitle: const Text('Сводки, коды и резервные копии'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Feel.push(
              ctx,
              MaterialPageRoute(
                builder: (_) => const Handbook(HelpSection.privacy),
              ),
            ),
          ),
          if (j.advanced && !partner)
            const Text(
              'Экспорт CSV содержит даты, но не дневник. Для переноса личных записей используйте резервную копию.',
            ),
        ],
      ),
      'Забота': (
        Icons.volunteer_activism_outlined,
        'поддержка карточки идеи слова подсказки фразы скрытые секс близость оральный защита',
        [
          SupportOptions(j, change),
          if (!j.discreet)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.favorite_border),
              title: const Text('Секс и близость'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Feel.push(
                ctx,
                MaterialPageRoute(
                  builder: (_) => IntimacyPage(partner: partner),
                ),
              ),
            ),
        ],
      ),
    };
    final showRole = query.isEmpty
        ? selected == 'Все'
        : matches('смена роли роль перейти режим партнёра для себя');
    final showHelp = query.isEmpty
        ? selected == 'Все'
        : matches(
            'знакомство первый запуск возможности помощь подсказки как пользоваться',
          );
    final visible = groups.entries.where((e) {
      return query.isEmpty
          ? selected == 'Все' || e.key == selected
          : matches('${tr(e.key)} ${tr(e.value.$2)}');
    }).toList();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: tr('Выйти из настроек'),
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(ctx),
        ),
        title: const Text('Настройки'),
        actions: [
          HelpButton(switch (selected) {
            'Приватность' => HelpSection.privacy,
            'Забота' => HelpSection.care,
            'Цикл' => HelpSection.stats,
            'Связь' => j.personalOnly ? HelpSection.settings : HelpSection.sync,
            _ => HelpSection.settings,
          }),
          if (j.advanced)
            IconButton(
              tooltip: tr('Расширенный режим включён'),
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => select('Вид'),
            ),
          IconButton(
            tooltip: tr('Открыть приватность'),
            icon: const Icon(Icons.lock_outline),
            onPressed: () => select('Приватность'),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: SingleChildScrollView(
              controller: scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const ValueKey('settings-search'),
                    enableSuggestions: false,
                    autocorrect: false,
                    controller: search,
                    textInputAction: TextInputAction.search,
                    onChanged: (_) => setState(() => selected = 'Все'),
                    decoration: InputDecoration(
                      hintText: tr('Поиск по настройкам'),
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: color.surfaceContainerHigh,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none,
                      ),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: tr('Очистить поиск'),
                              onPressed: () => select('Все'),
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (query.isEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        for (final name in ['Все', ...groups.keys])
                          ChoiceChip(
                            key: ValueKey('filter-$name'),
                            label: Text(name),
                            selected: selected == name,
                            showCheckmark: false,
                            onSelected: Feel.tick((_) => select(name)),
                          ),
                      ],
                    ),
                  if (showRole && !j.personalOnly) ...[
                    gap,
                    OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        role(!j.partner!);
                      },
                      child: Text(
                        j.partner!
                            ? 'Перейти в режим «Для себя»'
                            : 'Перейти в режим партнёра',
                      ),
                    ),
                  ],
                  gap,
                  if (showHelp)
                    ListTile(
                      key: const ValueKey('intro-replay'),
                      leading: const Icon(Icons.explore_outlined),
                      title: Text(
                        j.personalOnly
                            ? 'Знакомство с ForHer'
                            : 'Знакомство с NearHer',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Feel.push(
                        ctx,
                        MaterialPageRoute<FirstAction>(
                          builder: (_) =>
                              IntroGuide(partner: partner, replay: true),
                        ),
                      ),
                    ),
                  if (visible.isEmpty &&
                      (!showRole || j.personalOnly) &&
                      !showHelp)
                    Panel([
                      title('Ничего не найдено'),
                      const Text(
                        'Попробуйте другое слово или откройте все разделы.',
                      ),
                      TextButton(
                        onPressed: () => select('Все'),
                        child: const Text('Все настройки'),
                      ),
                    ]),
                  for (final e in visible)
                    Panel([
                      Row(
                        children: [
                          Icon(e.value.$1, color: color.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              e.key == 'Вид' ? 'Вид и напоминания' : e.key,
                              style: Theme.of(ctx).textTheme.titleLarge,
                            ),
                          ),
                        ],
                      ),
                      gap,
                      ...e.value.$3,
                    ], key: ValueKey('group-${e.key}')),
                  Text(
                    [
                      j.personalOnly ? 'ForHer' : 'NearHer',
                      ?version,
                    ].join(' · '),
                    textAlign: TextAlign.center,
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
