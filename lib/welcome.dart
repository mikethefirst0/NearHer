import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'style.dart';
import 'feel.dart';
import 'forher_art.dart';
import 'calendar.dart';
import 'cycle.dart';
import 'diary.dart';
import 'journal.dart';
import 'partner_summary.dart';
import 'snapshot.dart';

enum FirstAction { home, history, connection, personal, personalHistory }

class WelcomePage extends StatelessWidget {
  const WelcomePage({
    super.key,
    required this.choose,
    required this.example,
    required this.restore,
  });
  final ValueChanged<bool> choose;
  final VoidCallback example, restore;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget option(bool partner, String label, String hint) {
      final c = palette(
        partner,
        'Система',
        theme.brightness == Brightness.dark,
      ).colorScheme;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: PressScale(
          child: Material(
            color: c.primaryContainer,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey(partner ? 'welcome-partner' : 'welcome-owner'),
              onTap: () {
                Feel.select();
                choose(partner);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
                child: Row(
                  children: [
                    Icon(
                      partner
                          ? Icons.volunteer_activism_outlined
                          : Icons.spa_outlined,
                      size: 30,
                      color: c.onPrimaryContainer,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: c.onPrimaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hint,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: c.onPrimaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: c.onPrimaryContainer),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.spa_outlined, size: 34, color: colors.primary),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'NearHer',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  title('Как вы хотите начать?'),
                  const Text(
                    'Роль можно изменить в настройках. Связь между телефонами включается отдельно.',
                  ),
                  gap,
                  option(
                    false,
                    'Для себя',
                    'Календарь, дневник самочувствия и анализ цикла',
                  ),
                  option(
                    true,
                    'Для партнёра',
                    'Сводка по приглашению и идеи поддержки',
                  ),
                  OutlinedButton.icon(
                    onPressed: example,
                    icon: const Icon(Icons.play_circle_outline),
                    label: const Text('Посмотреть на примере'),
                  ),
                  TextButton.icon(
                    onPressed: restore,
                    icon: const Icon(Icons.restore),
                    label: const Text('Из резервной копии'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Preview · Только для вымышленных данных. Изменения в деморежиме не сохраняются.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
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

const ownerSteps = [
  (
    Icons.calendar_month_outlined,
    'Календарь',
    'Зажмите дату и проведите до последнего дня месячных. Повторный жест по отмеченным дням снимет отметки.',
  ),
  (
    Icons.edit_calendar_outlined,
    'Дневник',
    'Удерживайте дату без движения, чтобы открыть дневник. Кнопка вверху экрана «Сегодня» открывает быстрый ввод.',
  ),
  (
    Icons.insights_outlined,
    'Анализ',
    'Сравните самочувствие за два периода. После трёх завершённых циклов появится оценка регулярности.',
  ),
];
const partnerSteps = [
  (
    Icons.qr_code_scanner,
    'Получение сводки',
    'Нажмите «Получить сводку» на экране «Сегодня». Второй человек сам выбирает, чем поделиться. Личный дневник не передаётся.',
  ),
  (
    Icons.schedule_outlined,
    'Актуальность',
    'Посмотрите на дату сводки. Если она не за сегодня, сначала уточните, как сейчас дела.',
  ),
  (
    Icons.volunteer_activism_outlined,
    'Забота',
    'Откройте «Забота», чтобы выбрать фразу или разобрать ситуацию. Отметки о помощи остаются у вас.',
  ),
];

class IntroGuide extends StatefulWidget {
  const IntroGuide({
    super.key,
    required this.partner,
    this.replay = false,
    this.connectionAvailable = false,
  });
  final bool partner, replay, connectionAvailable;
  @override
  State<IntroGuide> createState() => _IntroGuideState();
}

class _IntroGuideState extends State<IntroGuide> {
  late bool partner = widget.partner;
  bool personal = false;
  bool get replay => widget.replay;
  bool get connectionAvailable => widget.connectionAvailable;
  @override
  Widget build(BuildContext context) {
    final theme = palette(
      partner,
      'Система',
      Theme.of(context).brightness == Brightness.dark,
    );
    final c = theme.colorScheme;
    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          actions: const [HelpButton(HelpSection.start)],
          title: Text(replay ? 'Знакомство' : 'Первый запуск'),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (replay) ...[
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final mode in [false, true])
                            ChoiceChip(
                              key: ValueKey('guide-role-$mode'),
                              selected: mode == partner,
                              label: Text(mode ? 'Для партнёра' : 'Для себя'),
                              onSelected: Feel.tick(
                                (_) => setState(() => partner = mode),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        'Меняется только пример, не ваша роль.',
                        style: theme.textTheme.bodySmall,
                      ),
                      gap,
                    ],
                    Panel([
                      title(
                        partner ? 'Поддержка в паре' : 'Ваш личный календарь',
                      ),
                      Text(
                        partner
                            ? 'Для разовой сводки достаточно QR. Автообмен необязателен.'
                            : 'Можно начать с одной даты. Прогнозы приблизительны, их можно поставить на паузу.',
                      ),
                    ], tint: true),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: OutlinedButton.icon(
                        key: const ValueKey('try-feature'),
                        onPressed: () => showModalBottomSheet<void>(
                          context: context,
                          backgroundColor: theme.scaffoldBackgroundColor,
                          useSafeArea: true,
                          isScrollControlled: true,
                          showDragHandle: true,
                          builder: (_) => Theme(
                            data: theme,
                            child: PracticeSheet(partner: partner),
                          ),
                        ),
                        icon: Icon(
                          partner
                              ? Icons.visibility_outlined
                              : Icons.touch_app_outlined,
                        ),
                        label: Text(
                          partner
                              ? 'Посмотреть пример сводки'
                              : 'Попробовать жест в календаре',
                        ),
                      ),
                    ),
                    for (final item in partner ? partnerSteps : ownerSteps)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(item.$1, color: c.primary, size: 24),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.$2,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(item.$3),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (!replay) ...[
                      const Divider(),
                      if (!partner)
                        SwitchListTile(
                          key: const ValueKey('start-personal'),
                          contentPadding: EdgeInsets.zero,
                          secondary: const CustomPaint(
                            size: Size.square(40),
                            painter: ForHerArt(),
                          ),
                          title: const Text('Только для себя · ForHer'),
                          subtitle: const Text(
                            'Личный календарь без обмена. На Android изменятся название и значок на главном экране.',
                          ),
                          value: personal,
                          onChanged: (v) => setState(() => personal = v),
                        ),
                      Text(
                        partner
                            ? 'Настройка связи не запускает передачу без вашего согласия.'
                            : 'Из других трекеров можно перенести даты месячных. Перед добавлением вы увидите результат проверки файла.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    key: const ValueKey('start-home'),
                    onPressed: () => Navigator.pop(
                      context,
                      personal ? FirstAction.personal : FirstAction.home,
                    ),
                    child: Text(
                      replay
                          ? 'Готово'
                          : partner
                          ? 'Открыть без подключения'
                          : 'Начать с нуля',
                    ),
                  ),
                  if (!replay && (!partner || connectionAvailable))
                    TextButton.icon(
                      key: const ValueKey('start-extra'),
                      onPressed: () => Navigator.pop(
                        context,
                        partner
                            ? FirstAction.connection
                            : personal
                            ? FirstAction.personalHistory
                            : FirstAction.history,
                      ),
                      icon: Icon(
                        partner
                            ? Icons.phonelink_outlined
                            : Icons.file_open_outlined,
                      ),
                      label: Text(
                        partner ? 'Настроить связь' : 'Перенести даты из файла',
                      ),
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

class PracticeSheet extends StatefulWidget {
  const PracticeSheet({super.key, required this.partner});
  final bool partner;
  @override
  State<PracticeSheet> createState() => _PracticeSheetState();
}

class _PracticeSheetState extends State<PracticeSheet> {
  final sample = Journal()
    ..partner = false
    ..paused = true;
  final sunday = DateTime.utc(2026, 12, 13);
  final now = DateTime.now();
  bool status = false;
  void edit(VoidCallback apply) => setState(apply);
  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title(widget.partner ? 'Как выглядит сводка' : 'Учебная неделя'),
            const Text(
              'Вымышленные данные. Ничего не сохранится и не отправится.',
            ),
            gap,
            if (widget.partner) ...[
              const Text(
                'В реальной сводке поля выбирает тот, кто её отправляет. Попробуйте добавить самочувствие к пожеланию.',
              ),
              SwitchListTile(
                key: const ValueKey('practice-status'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Добавить самочувствие'),
                value: status,
                onChanged: (v) => setState(() => status = v),
              ),
              SharedSummary(
                Snapshot.parse(
                  Snapshot.make(
                    Rhythm([], civil(now)),
                    'low_energy',
                    {'careChecklist', if (status) 'dayStatus'},
                    now,
                    requests: ['warm_tea'],
                  ),
                ),
              ),
            ] else ...[
              const Text(
                'Зажмите вторник и проведите до пятницы. Повторите, чтобы снять отметки. Можно также нажимать на дни по одному.',
              ),
              Calendar(
                sunday,
                sample,
                (day) => edit(() {
                  if (!sample.days.remove(iso(day))) sample.days.add(iso(day));
                }),
                practice: true,
                onEdit: (day) => editDay(context, sample, day, edit),
                onSweep: (draft) => edit(() {
                  sample.days
                    ..clear()
                    ..addAll(draft.days);
                }),
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  'Отмечено дней: ${sample.days.length}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const Text(
                'Удерживайте одну дату без движения, чтобы попробовать дневник.',
              ),
              TextButton(
                onPressed: sample.days.isEmpty && sample.entries.isEmpty
                    ? null
                    : () => edit(() {
                        sample.days.clear();
                        sample.entries.clear();
                      }),
                child: const Text('Очистить пример'),
              ),
            ],
            gap,
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Вернуться к знакомству'),
            ),
          ],
        ),
      ),
    );
  }
}
