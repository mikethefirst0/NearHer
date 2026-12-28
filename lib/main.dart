import 'dart:async';
import 'dart:convert';

import 'updater.dart';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';
import 'benchmarks.dart';
import 'discoveries.dart';

import 'calendar.dart';
import 'guard.dart';
import 'report.dart';
import 'care.dart';
import 'idea_library.dart';
import 'conversation.dart';
import 'diary.dart';
import 'today.dart';
import 'planner_ui.dart';
import 'trends.dart';
import 'cycle.dart';
import 'journal.dart';
import 'pair.dart';
import 'snapshot.dart';
import 'style.dart';
import 'feel.dart';
import 'transitions.dart';
import 'preferences.dart';
import 'recovery.dart';
import 'welcome.dart';
import 'backup.dart';
import 'transfer.dart';
import 'sync.dart';
import 'sync_page.dart';
import 'support_data.dart';
import 'support_ui.dart';
import 'app_pin.dart';
import 'ferritin_ui.dart';
import 'weekly_ui.dart';
import 'tag_log_ui.dart';
import 'meds_ui.dart';
import 'symptom_patterns_ui.dart';
import 'visit_prep_ui.dart';
import 'visits_ui.dart';
import 'delight.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = LocalStore();
  Journal? found;
  var source = LoadSource.fresh;
  try {
    (found, source) = await store.open();
  } catch (_) {}
  runApp(Startup(store, found, source));
}

/// Opens the app right away when the diary read cleanly; otherwise offers
/// recovery first, so a damaged diary is never overwritten silently.
class Startup extends StatefulWidget {
  const Startup(this.store, this.found, this.source, {super.key});
  final LocalStore store;
  final Journal? found;
  final LoadSource source;
  @override
  State<Startup> createState() => _StartupState();
}

class _StartupState extends State<Startup> {
  late Journal? j =
      const {LoadSource.fresh, LoadSource.primary}.contains(widget.source)
      ? widget.found
      : null;
  @override
  void initState() {
    super.initState();
    if (j == null) english = resolveEnglish(widget.found?.language ?? 'system');
  }

  @override
  Widget build(BuildContext context) {
    final ready = j;
    if (ready != null) return NearHerApp(ready, widget.store.save);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: Locale(english ? 'en' : 'ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: palette(false, Journal.themes.first, false),
      darkTheme: palette(false, Journal.themes.first, true),
      home: RecoveryPage(
        store: widget.store,
        found: widget.found,
        source: widget.source,
        onOpen: (journal) => setState(() => j = journal),
      ),
    );
  }
}

class NearHerApp extends StatefulWidget {
  const NearHerApp(
    this.j,
    this.save, {
    super.key,
    this.vault,
    this.onDemoExit,
    this.navigatorKey,
  });
  final GlobalKey<NavigatorState>? navigatorKey;
  final VoidCallback? onDemoExit;
  final Vault? vault;
  final Journal j;
  final Future<void> Function(Journal) save;
  @override
  State<NearHerApp> createState() => _NearHerAppState();
}

class _NearHerAppState extends State<NearHerApp> with WidgetsBindingObserver {
  bool get trial => widget.onDemoExit != null;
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
  }, vault: widget.vault);
  late Journal j = widget.j;
  Future<void> restore(Journal candidate) async {
    if (j.partner != null || j.days.isNotEmpty || j.entries.isNotEmpty) {
      throw StateError('Not a fresh installation');
    }
    await pending;
    await widget.save(candidate);
    if (mounted) {
      setState(() => j = candidate);
      applyLanguage();
    }
    if (mounted && candidate.personalOnly) await selectLauncher(true);
  }

  Future<void> selectLauncher(bool personal) async {
    if (!androidDevice || trial) return;
    try {
      final ok = await const MethodChannel('nearher/launcher')
          .invokeMethod<bool>('select', personal);
      if (ok == true) return;
    } on MissingPluginException {
      return;
    } on PlatformException {
      // The local privacy setting remains in effect if the launcher refuses the change.
    }
    if (mounted) {
      messenger.currentState?.showSnackBar(
        SnackBar(
          content: const Text('Режим сохранён, но значок не обновился.'),
          action: SnackBarAction(
            label: tr('Повторить'),
            onPressed: () => selectLauncher(j.personalOnly),
          ),
        ),
      );
    }
  }

  final pinStore = SecurePinStore();
  final messenger = GlobalKey<ScaffoldMessengerState>();
  final homeKey = GlobalKey<ScaffoldState>();
  static const shortcuts = MethodChannel('nearher/shortcuts');
  bool active = false;
  void foreground(bool value) {
    active = value;
    sync.foreground(value);
    if (value) unawaited(takeShortcut());
    if (value) unawaited(loadAccent());
    if (value) unawaited(offerUpdate(messenger, () => homeKey.currentContext));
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
        monthFocus = null;
        tab = 1;
      });
    } else if (action == 'entry') {
      await editDay(home, j, now, change);
    }
  }

  int tab = 0;
  DateTime? monthFocus;
  String? forecastSent = '';
  // Android keeps only forecast dates for the optional neutral reminder, a
  // few cycles ahead so it keeps working while the app stays closed.
  Future<void> pushForecast() async {
    if (!androidDevice || trial) return;
    final dates = j.partner == false
        ? j.rhythm(today).upcoming()
        : const <DateTime>[];
    final value = dates.isEmpty ? null : dates.map(iso).join(',');
    if (value == forecastSent) return;
    forecastSent = value;
    try {
      await const MethodChannel('nearher/day')
          .invokeMethod<void>('forecast', value);
    } catch (_) {
      forecastSent = '';
    }
  }

  // Chosen or system language. The demo keeps the language of its host.
  void applyLanguage({bool first = false}) {
    if (trial) return;
    final next = resolveEnglish(j.language);
    if (!first && next == english) return;
    english = next;
    if (!first) {
      setState(() {});
      refreshLanguage();
    }
    if (androidDevice) unawaited(pushLanguage(next));
  }

  Future<void> pushLanguage(bool value) async {
    try {
      await const MethodChannel('nearher/day')
          .invokeMethod<void>('language', value);
    } catch (_) {}
  }

  // Wallpaper accent for the Material You theme; absent before Android 12.
  Future<void> loadAccent() async {
    if (!androidDevice) return;
    try {
      final argb = await const MethodChannel('nearher/day')
          .invokeMethod<int>('accent');
      final next = argb == null ? null : Color(argb & 0xFFFFFFFF);
      if (next != systemAccent && mounted) setState(() => systemAccent = next);
    } catch (_) {}
  }

  // The device lock also hides the app in the switcher and blocks screenshots.
  bool? shieldSent;
  Future<void> pushShield() async {
    final wanted = j.deviceLock || j.appPin;
    if (!androidDevice || trial || shieldSent == wanted) return;
    final value = shieldSent = wanted;
    try {
      await const MethodChannel('nearher/day')
          .invokeMethod<void>('shield', value);
    } catch (_) {
      shieldSent = null;
    }
  }

  @override
  void didChangeLocales(List<Locale>? locales) => applyLanguage();

  late final Timer clock;
  DateTime today = civil(DateTime.now());
  Future<void> pending = Future.value();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    applyLanguage(first: true);
    if (androidDevice && !trial) {
      unawaited(sync.load());
      shortcuts.setMethodCallHandler((call) async {
        if (call.method == 'ready') unawaited(takeShortcut());
      });
    }
    unawaited(pushForecast());
    unawaited(pushShield());
    unawaited(loadAccent());
    clock = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = civil(DateTime.now());
      if (today != now ||
          (j.partner == true && tab == 0 && j.received != null)) {
        setState(() => today = now);
        unawaited(pushForecast());
      }
      if (androidDevice && sync.ready) unawaited(sync.run());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    clock.cancel();
    if (androidDevice && !trial) shortcuts.setMethodCallHandler(null);
    sync.dispose();
    super.dispose();
  }

  void careAction(VoidCallback action) {
    final before = j.collection.count;
    change(() => j.updateCare(action));
    if (j.collection.count > before) {
      final first = j.collection.visible[before].id;
      messenger.currentState
        ?..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            actionOverflowThreshold: 0.22,
            content: const Text('Открылись две новые идеи заботы'),
            action: SnackBarAction(
              label: tr('Открыть'),
              onPressed: () {
                final ctx = homeKey.currentContext;
                if (ctx != null && mounted && j.partner == true) {
                  Navigator.push(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => IdeaLibrary(j, change, focus: first),
                    ),
                  );
                }
              },
            ),
          ),
        );
    }
  }

  void change(VoidCallback action) {
    final wasPersonal = j.personalOnly;
    setState(() {
      action();
      if (tab == 3 && !j.pairTabVisible) tab = 0;
    });
    applyLanguage();
    if (trial) return;
    unawaited(pushForecast());
    unawaited(pushShield());
    if (androidDevice) sync.changed();
    final snapshot = Journal.read(jsonEncode(j.json()));
    pending = pending
        .then((_) async {
          await widget.save(snapshot);
          if (mounted &&
              wasPersonal != snapshot.personalOnly &&
              snapshot.personalOnly == j.personalOnly) {
            await selectLauncher(snapshot.personalOnly);
          }
        })
        .catchError((Object _) {
          messenger.currentState?.showSnackBar(
            const SnackBar(
              content: Text('Не удалось сохранить изменения на устройстве.'),
            ),
          );
        });
  }

  Future<void> editPeriods(BuildContext ctx, DateTime focus) async {
    if (j.partner != false) return;
    final draft = await Navigator.push<PeriodDraft>(
      ctx,
      MaterialPageRoute(builder: (_) => PeriodEditor(j, today, focus)),
    );
    if (!mounted || draft == null || j.partner != false) return;
    applyPeriodDraft(draft);
  }

  void applyPeriodDraft(PeriodDraft draft) {
    if (!mounted || j.partner != false) return;
    final add = draft.added, remove = draft.removed;
    if (add.isEmpty && remove.isEmpty) return;
    void apply(Set<String> plus, Set<String> minus) {
      if (!mounted || j.partner != false) return;
      change(() {
        j.days
          ..removeAll(minus)
          ..addAll(plus);
      });
    }

    Feel.success();
    apply(add, remove);
    if (add.isNotEmpty) bloom();
    messenger.currentState
      ?..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Добавлено: ${add.length} · Снято: ${remove.length}'),
          action: SnackBarAction(
            label: tr('Отменить'),
            onPressed: () => apply(remove, add),
          ),
        ),
      );
  }

  /// Success mark for a newly logged period day.
  void bloom() {
    final home = homeKey.currentContext;
    if (home == null) return;
    final dark = Theme.of(home).brightness == Brightness.dark;
    celebrate(home, color: PhaseColors.menstrual(dark));
  }

  void mark(DateTime day) {
    final k = iso(day);
    void flip() {
      if (!j.days.remove(k)) j.days.add(k);
    }

    Feel.success();
    change(flip);
    if (j.days.contains(k)) bloom();
    messenger.currentState
      ?..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${pretty(day)}: ${j.days.contains(k) ? 'отмечено' : 'отметка снята'}',
          ),
          action: SnackBarAction(
            label: tr('Отменить'),
            onPressed: () => change(flip),
          ),
        ),
      );
  }

  void role(bool partner, {bool personal = false}) {
    messenger.currentState?.removeCurrentSnackBar();
    change(() {
      tab = 0;
      monthFocus = null;
      j.partner = partner;
      j.personalOnly = !partner && personal;
    });
  }

  @override
  Widget build(BuildContext context) {
    final partner = j.partner == true;
    Feel.enabled = j.haptics;
    return MaterialApp(
      navigatorKey: widget.navigatorKey,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messenger,
      builder: (ctx, child) => PrivacyGate(
        enabled: (j.deviceLock && androidDevice) || j.appPin,
        pinEnabled: j.appPin,
        pinStore: pinStore,
        deviceEnabled: j.deviceLock && androidDevice,
        onPinReset: () async {
          change(() => j.appPin = false);
        },
        onActive: androidDevice && !trial ? foreground : null,
        child: MediaQuery(
          data: MediaQuery.of(ctx).copyWith(
            disableAnimations:
                j.reduceMotion || MediaQuery.disableAnimationsOf(ctx),
          ),
          child: child!,
        ),
      ),
      locale: Locale(english ? 'en' : 'ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: palette(partner, j.theme, false),
      darkTheme: palette(partner, j.theme, true),
      themeMode: switch (j.theme) {
        'Система' || Journal.materialYou => ThemeMode.system,
        'Тёмная' || 'AMOLED' => ThemeMode.dark,
        _ => ThemeMode.light,
      },
      home: Builder(
        builder: (context) {
          if (j.partner == null) {
            return WelcomePage(
              choose: (asPartner) async {
                final action = await Navigator.push<FirstAction>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => IntroGuide(
                      partner: asPartner,
                      connectionAvailable: androidDevice,
                    ),
                  ),
                );
                if (action == null || !context.mounted || j.partner != null) {
                  return;
                }
                role(
                  asPartner,
                  personal:
                      action == FirstAction.personal ||
                      action == FirstAction.personalHistory,
                );
                if ((action == FirstAction.history ||
                        action == FirstAction.personalHistory) &&
                    !asPartner) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => TransferPage(j, change)),
                  );
                } else if (action == FirstAction.connection &&
                    asPartner &&
                    androidDevice) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ConnectionPage(sync, true),
                    ),
                  );
                }
              },
              example: () {
                final demoNav = GlobalKey<NavigatorState>();
                var handlingBack = false;
                final sample = Journal()
                  ..theme = j.theme
                  ..reduceMotion = j.reduceMotion
                  ..haptics = j.haptics
                  ..example(civil(DateTime.now()))
                  ..partner = false;
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (route) => PopScope<void>(
                      canPop: false,
                      onPopInvokedWithResult: (popped, _) async {
                        if (popped || handlingBack) return;
                        final nav = demoNav.currentState;
                        if (nav == null) return;
                        handlingBack = true;
                        try {
                          final handled = await nav.maybePop();
                          if (!handled &&
                              route.mounted &&
                              ModalRoute.of(route)?.isCurrent == true) {
                            Navigator.pop(route);
                          }
                        } finally {
                          handlingBack = false;
                        }
                      },
                      child: NearHerApp(
                        sample,
                        (_) async {},
                        navigatorKey: demoNav,
                        onDemoExit: () => Navigator.pop(route),
                      ),
                    ),
                  ),
                );
              },
              restore: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => BackupPage(restore: restore)),
              ),
            );
          }
          final r = j.rhythm(today);
          final key = iso(today);
          final shared = partner && j.received != null
              ? Snapshot.parse(j.received!)
              : null;
          final names = partner
              ? ['Сегодня', 'Забота']
              : [
                  'Сегодня',
                  'Календарь',
                  'Анализ',
                  if (j.pairTabVisible) 'Пара',
                ];
          final icons = partner
              ? [Icons.home_outlined, Icons.spa_outlined]
              : [
                  Icons.home_outlined,
                  Icons.calendar_month_outlined,
                  Icons.bar_chart_rounded,
                  if (j.pairTabVisible) Icons.favorite_border,
                ];
          void shareOnce() {
            final current = civil(DateTime.now());
            final stamp = iso(current);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SharePage(
                  j.rhythm(current),
                  j.feelings[stamp],
                  requests: j.requestDay == stamp ? j.requests : const {},
                ),
              ),
            );
          }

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

          void plan(DateTime d) => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => TripPage(r, d, j.packed, change)),
          );
          final pending = discoveries(j, r).any((d) => !d.open);
          void go(int i) => setState(() {
            if (i != tab) Feel.select();
            monthFocus = null;
            tab = i;
          });
          final wide = MediaQuery.sizeOf(context).width >= 640;
          final rail = LayoutBuilder(
            builder: (_, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: NavigationRail(
                    key: const ValueKey('side-navigation'),
                    selectedIndex: tab,
                    onDestinationSelected: go,
                    labelType: NavigationRailLabelType.all,
                    destinations: [
                      for (int i = 0; i < names.length; i++)
                        NavigationRailDestination(
                          icon: Icon(icons[i]),
                          label: Text(names[i]),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          );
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
                      : j.personalOnly
                      ? 'ForHer'
                      : j.demo
                      ? 'NearHer · Демо'
                      : 'NearHer',
                ),
                actions: [
                  HelpButton(
                    partner && tab == 0
                        ? HelpSection.sync
                        : switch (names[tab]) {
                            'Сегодня' => HelpSection.home,
                            'Календарь' => HelpSection.calendar,
                            'Анализ' => HelpSection.stats,
                            'Пара' => HelpSection.sync,
                            _ => HelpSection.care,
                          },
                  ),
                  if (!partner && tab == 0 && !j.discreet)
                    IconButton(
                      tooltip: tr('Быстрая запись за сегодня'),
                      icon: const Icon(Icons.edit_calendar_outlined),
                      onPressed: () => editDay(
                        context,
                        j,
                        civil(DateTime.now()),
                        change,
                        quick: true,
                      ),
                    ),
                  if (trial)
                    IconButton(
                      tooltip: tr('Выйти из деморежима'),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: widget.onDemoExit,
                    )
                  else
                    IconButton(
                      tooltip: tr('Настройки'),
                      icon: const Icon(Icons.tune_rounded),
                      onPressed: () => settings(
                        context,
                        j,
                        change,
                        role,
                        sync,
                        partner ? receive : shareOnce,
                        pinStore: pinStore,
                      ),
                    ),
                ],
              ),
              body: SafeArea(
                child: Row(
                  children: [
                    if (wide) rail,
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 590),
                          child: ListView(
                            key: ValueKey((partner, tab)),
                            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                            children: [
                              if (tab == 0)
                                DayHeading(
                                  today,
                                  partner: partner,
                                  discreet: j.discreet,
                                )
                              else
                                title(names[tab]),
                              if (partner && tab == 0) ...[
                                if (androidDevice) SyncTile(sync, true),
                                PartnerView(shared, receive),
                                if (j.partnerIdeas)
                                  SupportDeck(
                                    ideasForDay(
                                      today,
                                      partner: true,
                                      hidden: j.hiddenIdeas,
                                      shared: shared,
                                    ),
                                    (id, hide) => change(() {
                                      if (hide) {
                                        j.hiddenIdeas.add(id);
                                      } else {
                                        j.hiddenIdeas.remove(id);
                                      }
                                    }),
                                    key: ValueKey('partner-$key'),
                                  ),
                                const Replies(),
                                DateBook(j.partnerDates, today, change),
                              ] else if (partner) ...[
                                CareHub(j, change),
                                CarePath(
                                  key,
                                  j.practice,
                                  j.chapters,
                                  (id) => careAction(() {
                                    if (!j.practice.remove(id)) {
                                      j.practice.add(id);
                                    }
                                  }),
                                  (id) => careAction(() => j.chapters.add(id)),
                                  reset: () => careAction(() {
                                    j.practice.clear();
                                    j.chapters.clear();
                                  }),
                                ),
                                if (!j.discreet)
                                  Guide(
                                    shared != null && shared.isForDay(today)
                                        ? shared.phase ?? 'unknown'
                                        : 'unknown',
                                    partner: true,
                                  ),
                                if (!j.discreet)
                                  const ConversationGuide(partner: true),
                              ] else if (tab == 0) ...[
                                Today(
                                  j,
                                  r,
                                  mark,
                                  change,
                                  (i) {
                                    if (i == 3 && !j.pairTabVisible) {
                                      settings(
                                        context,
                                        j,
                                        change,
                                        role,
                                        sync,
                                        shareOnce,
                                        connection: true,
                                        pinStore: pinStore,
                                      );
                                      return;
                                    }
                                    setState(() => tab = i);
                                  },
                                  sync: sync,
                                  onSweep: applyPeriodDraft,
                                  onPlan: plan,
                                  onMonth: (d) => setState(() {
                                    monthFocus = d;
                                    tab = 1;
                                  }),
                                  onBatch: (d) => editPeriods(context, d),
                                ),
                              ] else if (tab == 1) ...[
                                Calendar(
                                  today,
                                  j,
                                  mark,
                                  month: true,
                                  onSweep: applyPeriodDraft,
                                  focus: monthFocus,
                                  onBatch: (d) => editPeriods(context, d),
                                  onEdit: (d) => editDay(context, j, d, change),
                                  onPlan: plan,
                                ),
                                if (!j.pairTabVisible)
                                  DateBook(
                                    j.dates,
                                    today,
                                    change,
                                    allowShare: !j.personalOnly && !trial,
                                  ),
                                OpenCard(
                                  page: (_) => TripPage(
                                    r,
                                    today.add(const Duration(days: 1)),
                                    j.packed,
                                    change,
                                  ),
                                  builder: (open) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.luggage_outlined),
                                    title: const Text('План поездки'),
                                    subtitle: const Text(
                                      'Фаза и список вещей на дату',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                Panel([
                                  helpTitle(
                                    'Отметки менструации',
                                    HelpSection.calendar,
                                    'Отметить несколько дней',
                                  ),
                                  const Text(
                                    'Зажмите дату и проведите до последнего дня. Если все выбранные дни уже отмечены, жест снимет отметки. До 14 дней за раз. Удержание без движения открывает дневник.',
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Цвета фаз и будущих месячных — расчётные ориентиры, не способ контрацепции.',
                                  ),
                                  TextButton.icon(
                                    onPressed: () => showPhaseGuide(
                                      context,
                                      r,
                                      j.discreet,
                                      openPms: true,
                                    ),
                                    icon: const Icon(Icons.info_outline),
                                    label: const Text('О ПМС и фазах цикла'),
                                  ),
                                ]),
                                DiaryHistory(j, today, change),
                              ] else if (tab == 2) ...[
                                if (pending) DiscoveryCard(j, r),
                                OpenCard(
                                  page: (_) => FerritinPage(j, today, change),
                                  builder: (open) => ListTile(
                                    key: const ValueKey('open-ferritin'),
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.water_drop_outlined,
                                    ),
                                    title: const Text('Ферритин'),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Запасы железа, приём и напоминания',
                                        ),
                                        if (!j.discreet &&
                                            j.ferritin.latestReading != null)
                                          FerritinValue(
                                            j.ferritin.latestReading!.value,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                      ],
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                OpenCard(
                                  page: (_) => MedsPage(j, today, change),
                                  builder: (open) => ListTile(
                                    key: const ValueKey('open-meds'),
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.medication_outlined,
                                    ),
                                    title: const Text('Лекарства и добавки'),
                                    subtitle: const Text(
                                      'Курсы, приём и история',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                OpenCard(
                                  page: (_) => WeeklyPage(j, today, change),
                                  builder: (open) => ListTile(
                                    key: const ValueKey('open-weekly'),
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.calendar_view_week_outlined,
                                    ),
                                    title: const Text('Недельный обзор'),
                                    subtitle: const Text(
                                      'Спокойные итоги семи дней',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                OpenCard(
                                  page: (_) => TagsPage(j, today, change),
                                  builder: (open) => ListTile(
                                    key: const ValueKey('open-tags'),
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.label_outline),
                                    title: const Text('Мои метки'),
                                    subtitle: const Text(
                                      'Частота и даты ваших отметок',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                OpenCard(
                                  page: (_) =>
                                      SymptomPatternsPage(j, today, change),
                                  builder: (open) => ListTile(
                                    key: const ValueKey(
                                      'open-symptom-patterns',
                                    ),
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.insights_outlined,
                                    ),
                                    title: const Text('Паттерны симптомов'),
                                    subtitle: const Text(
                                      'Как отметки связаны с фазами цикла',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                OpenCard(
                                  page: (_) => VisitPrepPage(j, today, change),
                                  builder: (open) => ListTile(
                                    key: const ValueKey('open-visit-prep'),
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.medical_services_outlined,
                                    ),
                                    title: const Text('Визит к врачу'),
                                    subtitle: const Text(
                                      'Заметки о цикле и вопросы для приёма',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                OpenCard(
                                  page: (_) => VisitLogPage(j, today, change),
                                  builder: (open) => ListTile(
                                    key: const ValueKey('open-visits'),
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.history),
                                    title: const Text('История визитов'),
                                    subtitle: const Text(
                                      'Итоги приёмов и следующие шаги',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                OpenCard(
                                  page: (_) =>
                                      ReportPage(j, today, allowShare: !trial),
                                  builder: (open) => ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.description_outlined,
                                    ),
                                    title: const Text('Отчёт для врача'),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: open,
                                  ),
                                ),
                                ForecastDetails(r),
                                Analysis(
                                  r,
                                  (k) => change(() {
                                    if (!j.excluded.remove(k)) {
                                      j.excluded.add(k);
                                    }
                                  }),
                                ),
                                BenchmarkCard(r, profile: j.profile),
                                Trends(j, today, change: change),
                                if (!pending) DiscoveryCard(j, r),
                              ] else ...[
                                CareHub(j, change),
                                if (androidDevice && !trial)
                                  SyncTile(sync, false),
                                Panel([
                                  helpTitle(
                                    'Разовая сводка',
                                    HelpSection.qr,
                                    'Выбор полей и предпросмотр',
                                  ),
                                  Text(
                                    trial
                                        ? 'В деморежиме передача сводки отключена. Можно попробовать выбрать пожелания ниже.'
                                        : 'Выберите поля для QR или файла. Этот выбор не меняет настройки автоматического обмена.',
                                  ),
                                ], tint: true),
                                FilledButton.icon(
                                  onPressed: trial ? null : shareOnce,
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
                                    if (!j.requests.remove(id)) {
                                      j.requests.add(id);
                                    }
                                  }),
                                ),
                                DateBook(
                                  j.dates,
                                  today,
                                  change,
                                  allowShare: !trial,
                                ),
                                if (!j.discreet) Guide(r.phase),
                                if (!j.discreet)
                                  const ConversationGuide(partner: false),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              bottomNavigationBar: wide
                  ? null
                  : NavigationBar(
                      selectedIndex: tab,
                      onDestinationSelected: go,
                      destinations: [
                        for (int i = 0; i < names.length; i++)
                          NavigationDestination(
                            icon: Icon(icons[i]),
                            label: tr(names[i]),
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
