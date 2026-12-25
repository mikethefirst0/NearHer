import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'calendar.dart';
import 'guard.dart';
import 'report.dart';
import 'care.dart';
import 'diary.dart';
import 'today.dart';
import 'planner_ui.dart';
import 'trends.dart';
import 'cycle.dart';
import 'journal.dart';
import 'pair.dart';
import 'snapshot.dart';
import 'style.dart';
import 'preferences.dart';
import 'sync.dart';
import 'sync_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = LocalStore();
  try {
    runApp(NearHerApp(await store.load(), store.save));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Не удалось открыть локальные данные. Они не перезаписаны.',
            ),
          ),
        ),
      ),
    );
  }
}

class NearHerApp extends StatefulWidget {
  const NearHerApp(this.j, this.save, {super.key});
  final Journal j;
  final Future<void> Function(Journal) save;
  @override
  State<NearHerApp> createState() => _NearHerAppState();
}

class _NearHerAppState extends State<NearHerApp> {
  late final sync = PairSync(() => j, (data) async {
    final before = j.received;
    final received = Journal.read(jsonEncode(j.json()))..received = data;
    final write = pending.then((_) => widget.save(received));
    pending = write.catchError((Object _) {});
    if (mounted) setState(() => j.received = data);
    try {
      await write;
    } catch (_) {
      if (mounted && j.received == data) setState(() => j.received = before);
      rethrow;
    }
  });
  late Journal j = widget.j;
  Future<void> restore(Journal candidate) async {
    if (j.partner != null || j.days.isNotEmpty || j.entries.isNotEmpty) {
      throw StateError('Not a fresh installation');
    }
    await pending;
    await widget.save(candidate);
    if (mounted) setState(() => j = candidate);
  }

  final messenger = GlobalKey<ScaffoldMessengerState>();
  final homeKey = GlobalKey<ScaffoldState>();
  static const shortcuts = MethodChannel('nearher/shortcuts');
  bool active = false;
  void foreground(bool value) {
    active = value;
    sync.foreground(value);
    if (value) unawaited(takeShortcut());
  }

  Future<void> takeShortcut() async {
    if (!mounted || !active) return;
    String? action;
    try {
      action = await shortcuts.invokeMethod<String>('take');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
    if (!mounted || !active || action == null || j.partner == null) return;
    final home = homeKey.currentContext;
    if (home == null ||
        !home.mounted ||
        ModalRoute.of(home)?.isCurrent != true) {
      return;
    }
    if (j.partner == true) {
      if (action == 'entry' || action == 'calendar') {
        messenger.currentState?.showSnackBar(
          const SnackBar(
            content: Text(
              'Дневник и календарь доступны только в режиме «Для себя».',
            ),
          ),
        );
      }
      return;
    }
    final now = civil(DateTime.now());
    if (action == 'calendar') {
      setState(() {
        today = now;
        tab = 1;
      });
    } else if (action == 'entry') {
      await editDay(home, j, now, change);
    }
  }

  int tab = 0;
  late final Timer clock;
  DateTime today = civil(DateTime.now());
  Future<void> pending = Future.value();
  @override
  void initState() {
    super.initState();
    if (androidDevice) {
      unawaited(sync.load());
      shortcuts.setMethodCallHandler((call) async {
        if (call.method == 'ready') unawaited(takeShortcut());
      });
    }
    clock = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = civil(DateTime.now());
      if (today != now) setState(() => today = now);
      if (androidDevice && sync.ready) unawaited(sync.run());
    });
  }

  @override
  void dispose() {
    clock.cancel();
    if (androidDevice) shortcuts.setMethodCallHandler(null);
    sync.dispose();
    super.dispose();
  }

  void change(VoidCallback action) {
    setState(action);
    if (androidDevice) sync.changed();
    final snapshot = Journal.read(jsonEncode(j.json()));
    pending = pending.then((_) => widget.save(snapshot)).catchError((Object _) {
      messenger.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Не удалось сохранить изменения на устройстве.'),
        ),
      );
    });
  }

  void mark(DateTime day) {
    final k = iso(day);
    void flip() {
      if (!j.days.remove(k)) j.days.add(k);
    }

    change(flip);
    messenger.currentState
      ?..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${pretty(day)}: ${j.days.contains(k) ? 'отмечено' : 'отметка снята'}',
          ),
          action: SnackBarAction(
            label: 'Отменить',
            onPressed: () => change(flip),
          ),
        ),
      );
  }

  void role(bool partner) {
    messenger.currentState?.removeCurrentSnackBar();
    change(() {
      tab = 0;
      j.partner = partner;
    });
  }

  @override
  Widget build(BuildContext context) {
    final partner = j.partner == true;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messenger,
      builder: (_, child) => PrivacyGate(
        enabled: j.deviceLock && androidDevice,
        onActive: androidDevice ? foreground : null,
        child: child!,
      ),
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: palette(partner, j.theme, false),
      darkTheme: palette(partner, j.theme, true),
      themeMode: switch (j.theme) {
        'Система' => ThemeMode.system,
        'Тёмная' || 'AMOLED' => ThemeMode.dark,
        _ => ThemeMode.light,
      },
      home: Builder(
        builder: (context) {
          if (j.partner == null) {
            return startPage(context, role, () => j.example(today), restore);
          }
          final r = j.rhythm(today);
          final key = iso(today);
          final names = partner
              ? ['Сегодня', 'Забота']
              : ['Сегодня', 'Календарь', 'Анализ', 'Пара'];
          final icons = partner
              ? [Icons.home_outlined, Icons.spa_outlined]
              : [
                  Icons.home_outlined,
                  Icons.calendar_month_outlined,
                  Icons.bar_chart_rounded,
                  Icons.favorite_border,
                ];
          Future<void> receive() async {
            final data = await Navigator.push<String>(
              context,
              MaterialPageRoute(builder: (_) => const Receive()),
            );
            if (data == null || !context.mounted) return;
            if (j.received != null &&
                !DateTime.parse(Snapshot.parse(data).published).isAfter(
                  DateTime.parse(Snapshot.parse(j.received!).published),
                )) {
              messenger.currentState?.showSnackBar(
                const SnackBar(
                  content: Text(
                    'У вас уже есть такая же или более новая сводка.',
                  ),
                ),
              );
              return;
            }
            change(() => j.received = data);
          }

          return PopScope(
            canPop: tab == 0,
            onPopInvokedWithResult: (popped, _) {
              if (!popped) setState(() => tab = 0);
            },
            child: Scaffold(
              key: homeKey,
              appBar: AppBar(
                title: Text(
                  j.discreet
                      ? 'Мой день'
                      : j.demo
                      ? 'NearHer · Демо'
                      : 'NearHer',
                ),
                actions: [
                  IconButton(
                    tooltip: 'Настройки',
                    icon: const Icon(Icons.tune_rounded),
                    onPressed: () => settings(context, j, change, role),
                  ),
                ],
              ),
              body: SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 590),
                    child: ListView(
                      key: ValueKey((partner, tab)),
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                      children: [
                        title(
                          tab == 0 ? 'Сегодня, ${pretty(today)}' : names[tab],
                        ),
                        if (partner && tab == 0) ...[
                          if (androidDevice) SyncTile(sync, true),
                          PartnerView(
                            j.received == null
                                ? null
                                : Snapshot.parse(j.received!),
                            receive,
                          ),
                          const Replies(),
                          DateBook(j.partnerDates, today, change),
                        ] else if (partner) ...[
                          CarePath(
                            key,
                            j.practice,
                            j.chapters,
                            (id) => change(() => j.practice.add(id)),
                            (id) => change(() => j.chapters.add(id)),
                          ),
                          if (!j.discreet)
                            Guide(
                              j.received == null
                                  ? 'unknown'
                                  : Snapshot.parse(j.received!).phase ??
                                        'unknown',
                            ),
                        ] else if (tab == 0) ...[
                          Today(
                            j,
                            r,
                            mark,
                            change,
                            (i) => setState(() => tab = i),
                          ),
                        ] else if (tab == 1) ...[
                          Calendar(
                            today,
                            j,
                            mark,
                            month: true,
                            onPlan: (d) => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    TripPage(r, d, j.packed, change),
                              ),
                            ),
                          ),
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.luggage_outlined),
                            title: const Text('План поездки'),
                            subtitle: const Text('Фаза и список вещей на дату'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TripPage(
                                  r,
                                  today.add(const Duration(days: 1)),
                                  j.packed,
                                  change,
                                ),
                              ),
                            ),
                          ),
                          Panel([
                            title('Отметки менструации'),
                            const Text(
                              'Коснитесь даты, чтобы добавить или снять отметку. При расчёте один день пропуска внутри периода объединяется с соседними днями.',
                            ),
                          ]),
                          DiaryHistory(j, today, change),
                        ] else if (tab == 2) ...[
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.description_outlined),
                            title: const Text('Отчёт для врача'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ReportPage(j, today),
                              ),
                            ),
                          ),
                          ForecastDetails(r),
                          Analysis(
                            r,
                            (k) => change(() {
                              if (!j.excluded.remove(k)) j.excluded.add(k);
                            }),
                          ),
                          Trends(j, today, change: change),
                        ] else ...[
                          if (androidDevice) SyncTile(sync, false),
                          Panel([
                            title('Только по вашему выбору'),
                            const Text(
                              'Выберите, что показать. Автоматической отправки нет.',
                            ),
                          ], tint: true),
                          FilledButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SharePage(
                                  r,
                                  j.feelings[key],
                                  requests: j.requestDay == key
                                      ? j.requests
                                      : const {},
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.qr_code),
                            label: const Text('Выбрать данные'),
                          ),
                          gap,
                          RequestList(
                            j.requestDay == key ? j.requests : const {},
                            (id) => change(() {
                              if (j.requestDay != key) {
                                j.requests.clear();
                                j.requestDay = key;
                              }
                              if (!j.requests.remove(id)) j.requests.add(id);
                            }),
                          ),
                          DateBook(j.dates, today, change),
                          if (!j.discreet) Guide(r.phase),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              bottomNavigationBar: NavigationBar(
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() => tab = i),
                destinations: [
                  for (int i = 0; i < names.length; i++)
                    NavigationDestination(
                      icon: Icon(icons[i]),
                      label: names[i],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
