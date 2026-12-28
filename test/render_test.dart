import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' show english;
import 'package:nearher/transfer.dart';
import 'package:nearher/report.dart';
import 'package:nearher/benchmarks.dart';
import 'package:nearher/discoveries.dart';
import 'package:nearher/handbook.dart';
import 'package:nearher/main.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/cycle_profile.dart';
import 'package:nearher/daily.dart';
import 'package:nearher/conversation.dart';
import 'package:nearher/welcome.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/preferences.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/style.dart';
import 'package:nearher/calendar.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/sync_page.dart';
import 'package:nearher/trends.dart';
import 'package:nearher/pair.dart';
import 'package:nearher/support_data.dart';
import 'package:nearher/support_ui.dart';

class _EmptyVault implements Vault {
  @override
  Future<String?> load() async => null;
  @override
  Future<void> write(String? value) async =>
      throw StateError('No writes in renders');
}

void main() {
  testWidgets('Synthetic device captures', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.runAsync(() async {
      final font = FontLoader('Roboto')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File('${Platform.environment['SystemRoot']}/Fonts/segoeui.ttf')
                  .readAsBytesSync(),
            ),
          ),
        );
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf')
                  .readAsBytesSync(),
            ),
          ),
        );
      await icons.load();
    });
    final key = GlobalKey();
    final j = Journal()
      ..example(civil(DateTime.now()))
      ..partner = false;
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: NearHerApp(j, (_) async {})),
    );
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final img = await boundary.toImage();
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('build/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        img.dispose();
      });
    }

    await capture('today');
    final abroad = Journal()
      ..example(civil(DateTime.now()))
      ..partner = false
      ..language = 'en';
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: NearHerApp(abroad, (_) async {}, key: const ValueKey('en')),
      ),
    );
    await capture('en-today');
    await tester.tap(find.text('Analysis').last);
    await capture('en-analysis');
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const ValueKey('language-en'))),
      alignment: 0.5,
    );
    await capture('en-settings');
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: NearHerApp(j, (_) async {})),
    );
    await tester.pumpAndSettle();
    expect(english, isFalse);
    await tester.drag(find.text('Эта неделя'), const Offset(110, 0));
    await capture('next-week');
    await tester.tap(find.text('К сегодняшней дате'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Справка по экрану'));
    await capture('handbook');
    await tester.tap(find.text('Шифрование'));
    await capture('encryption-guide');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('phase-guide')));
    await capture('phase-guide');
    await tester.tap(find.text('ПМС'));
    await capture('pms');
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Выбрать несколько дат'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Диапазон'));
    await tester.pumpAndSettle();
    final now = civil(DateTime.now());
    for (final n in [3, 0]) {
      final d = now.subtract(Duration(days: n));
      if (d.month == now.month) {
        await tester.tap(find.byKey(ValueKey('date-${iso(d)}')));
        await tester.pumpAndSettle();
      }
    }
    await capture('multi');
    await tester.tap(find.byTooltip('Отмена'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Дневник за ${pretty(civil(DateTime.now()))}'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_note_rounded));
    await capture('entry');
    await tester.tap(find.byKey(const ValueKey('diary-mode')));
    await capture('entry-quick');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Анализ'));
    await capture('stats');
    await tester.tap(find.text('Календарь').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('План поездки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('План поездки'));
    await capture('trip');
    final partner = Journal()
      ..partner = true
      ..received = Snapshot.make(
        j.rhythm(civil(DateTime.now())),
        'low_energy',
        {'dayStatus', 'careChecklist'},
        DateTime.now(),
        requests: ['warm_tea', 'walk'],
      );
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: NearHerApp(
          partner,
          (_) async {},
          key: const ValueKey('partner-home'),
          vault: _EmptyVault(),
        ),
      ),
    );
    await capture('partner-home');
    await tester.tap(find.text('Забота'));
    await capture('care-hub');
    await tester.tap(find.byKey(const ValueKey('open-ideas')));
    await capture('ideas-book');
    await tester.tap(find.byKey(const ValueKey('idea-tried')));
    await tester.pump(const Duration(milliseconds: 550));
    await capture('ideas-open');
    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-intimacy')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Когда желания не совпадают'));
    await capture('intimacy-guide');
    await tester.tap(find.byKey(const ValueKey('topic-group-true')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Оральный секс во время месячных'));
    await capture('oral-guide');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сегодня'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Не удалось сохранить подключение'),
      findsNothing,
    );
    final sync = PairSync(() => j, (_) async {});
    addTearDown(sync.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ConnectionPage(sync, false),
          theme: palette(false, 'Роза', false),
        ),
      ),
    );
    await capture('connect');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: SettingsPage(j, (edit) => edit(), (_) {}, sync, () {}),
        ),
      ),
    );
    await capture('settings-home');
    await tester.tap(find.byTooltip('Открыть приватность'));
    await capture('settings-privacy');
    const dayApi = MethodChannel('nearher/day');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      dayApi,
      (call) async => call.method == 'read'
          ? {'minute': 480, 'allowed': true, 'lead': 2}
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        dayApi,
        null,
      ),
    );
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: Scaffold(
            appBar: AppBar(title: const Text('Настройки · Вид')),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: const [DailyTile(forecast: true)],
            ),
          ),
        ),
      ),
    );
    await capture('period-reminder');
    final solo = Journal()
      ..partner = false
      ..personalOnly = true;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: SettingsPage(
            solo,
            (edit) => edit(),
            (_) {},
            sync,
            () {},
            key: const ValueKey('solo-settings'),
            connection: true,
          ),
        ),
      ),
    );
    await capture('forher-settings');
    expect(find.byKey(const ValueKey('personal-mode')), findsOneWidget);
    final day = DateTime.utc(2026, 12, 25);
    final sample = Journal();
    for (var i = 0; i < 60; i++) {
      sample.record(iso(day.subtract(Duration(days: i))), {
        if (i % 5 != 0) 'pain': i % (i < 30 ? 6 : 3) == 0 ? 4 : 2,
        if (i % 4 != 0) 'mood': i % (i < 30 ? 3 : 5) == 0 ? 2 : 4,
      });
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [Trends(sample, day, change: (f) => f())],
            ),
          ),
        ),
      ),
    );
    await capture('compare');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(true, 'Океан', false),
          home: const Receive(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'cpair-qr:v1:1/5:test\ncpair-qr:v1:3/5:example',
    );
    await tester.tap(find.text('Прочитать'));
    await tester.pumpAndSettle();
    await capture('qr-progress');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: SharePage(
            j.rhythm(civil(DateTime.now())),
            'low_energy',
            requests: const {'warm_tea', 'walk'},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final label in ['Самочувствие', 'Как помочь', 'Как увидит партнёр']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    await capture('partner-preview');
    await tester.tap(find.text('Вернуться к выбору'));
    await tester.pumpAndSettle();
    expect(find.text('Предпросмотр'), findsNothing);
    final example = Journal()
      ..partner = false
      ..notes.add('Можно сделать паузу. Я уже многое успела.');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                SupportDeck(
                  ideasForDay(day, partner: false, hidden: {}, phase: 'luteal'),
                  (_, _) {},
                ),
                SupportOptions(example, (f) => f()),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Карточки поддержки'));
    await tester.pumpAndSettle();
    expect(find.text('Слова для себя'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 350));
    await capture('support');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: Scaffold(
            appBar: AppBar(title: const Text('Расчёт цикла')),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: CycleProfile(j, (f) => f()),
            ),
          ),
        ),
      ),
    );
    await capture('cycle-profile');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: const ConversationPage(partner: false),
        ),
      ),
    );
    await capture('conversation');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: const IntroGuide(partner: false, replay: true),
        ),
      ),
    );
    await capture('intro-replay');
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: NearHerApp(
          Journal(),
          (_) async {},
          key: const ValueKey('fresh'),
        ),
      ),
    );
    await capture('welcome');
    for (final partner in [false, true]) {
      await tester.tap(
        find.byKey(ValueKey(partner ? 'welcome-partner' : 'welcome-owner')),
      );
      await capture(partner ? 'intro-partner' : 'intro-owner');
      await tester.tap(find.byKey(const ValueKey('try-feature')));
      await tester.pumpAndSettle();
      if (partner) {
        await tester.tap(find.byKey(const ValueKey('practice-status')));
      } else {
        final gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('date-2026-12-08'))),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await gesture.moveTo(
          tester.getCenter(find.byKey(const ValueKey('date-2026-12-11'))),
        );
        await gesture.up();
      }
      await capture(partner ? 'practice-summary' : 'practice-week');
      await tester.tap(find.text('Вернуться к знакомству'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
    final demo = Journal()..partner = false;
    for (final start in [
      DateTime.utc(2026, 11, 3),
      DateTime.utc(2026, 12, 1),
    ]) {
      for (int i = 0; i < 5; i++) {
        demo.days.add(iso(start.add(Duration(days: i))));
      }
    }
    demo.record('2026-12-24', {
      'pms': ['fatigue', 'cramps'],
    });
    demo.record('2026-12-04', {'flow': 'medium'});
    demo.record('2026-12-17', {'mood': 4});
    demo.dates['Встреча'] = '2026-12-27';
    demo.days.add('2026-10-06');
    demo.estimateFertileWindow = true;
    for (final dark in [false, true]) {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            key: ValueKey(dark),
            debugShowCheckedModeBanner: false,
            theme: palette(false, 'Роза', dark),
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  title('Календарь'),
                  Calendar(day, demo, (_) {}, month: true, onBatch: (_) {}),
                  const Text(
                    'Удерживайте дату и проведите по дням месячных. Удержание без движения открывает дневник.',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await capture(dark ? 'fertile-night' : 'fertile-calendar');
    }
    tester.view.physicalSize = const Size(320, 860);
    for (final diary in [true, false]) {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            key: ValueKey('large-$diary'),
            debugShowCheckedModeBanner: false,
            theme: palette(false, 'Роза', false),
            builder: (ctx, child) => MediaQuery(
              data: MediaQuery.of(ctx).copyWith(
                textScaler: const TextScaler.linear(1.8),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: diary
                ? EntryPage(
                    day,
                    const {'pain': 2, 'mood': 4},
                    onFields: (_) {},
                    quick: true,
                  )
                : Scaffold(
                    body: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Calendar(
                          day,
                          demo,
                          (_) {},
                          month: true,
                          onBatch: (_) {},
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      );
      await capture(diary ? 'large-entry' : 'large-month');
    }
    for (final history in [true, false]) {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: palette(false, 'Роза', false),
            debugShowCheckedModeBanner: false,
            home: history
                ? TransferPage(
                    Journal(),
                    (edit) => edit(),
                    pick: () async => '{"operationalData":{"cycles":[{"period_start_date":"2026-01-08","period_end_date":"2026-01-12","period_intensity":{"0":1,"1":3,"2":2}},{"period_start_date":"2026-02-05","period_end_date":"2026-02-09"}]}}',
                  )
                : ReportPage(j, now, allowShare: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (history) {
        await tester.tap(find.text('Выбрать файл'));
      }
      await capture(history ? 'import-preview' : 'cycle-report');
      if (history) {
        final flow = find.byKey(const ValueKey('import-flow'));
        await tester.ensureVisible(flow);
        await tester.pumpAndSettle();
        await tester.tap(flow);
        await tester.pumpAndSettle();
        final preview = find.text('Проверить отметки · 3');
        await tester.ensureVisible(preview);
        await tester.pumpAndSettle();
        await tester.tap(preview);
        await tester.pumpAndSettle();
        await Scrollable.ensureVisible(tester.element(flow), alignment: 0.05);
        await capture('import-flow');
      }
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: palette(false, 'Роза', false),
          debugShowCheckedModeBanner: false,
          home: TransferPage(
            Journal(),
            (edit) => edit(),
            key: const ValueKey('drip'),
            pick: () async =>
                'date,temperature.value,temperature.exclude,bleeding.value,bleeding.exclude\n'
                '2026-03-06,36.7,false,,\n2026-03-05,36.6,false,,\n'
                '2026-03-04,36.4,false,1,false\n2026-03-03,36.4,false,3,false\n'
                '2026-03-02,36.5,false,2,false\n',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выбрать файл'));
    await tester.pumpAndSettle();
    final warm = find.byKey(const ValueKey('import-temperature'));
    await tester.ensureVisible(warm);
    await tester.pumpAndSettle();
    await tester.tap(warm);
    await tester.pumpAndSettle();
    await Scrollable.ensureVisible(tester.element(warm), alignment: 0.45);
    await capture('import-temperature');
    for (final guide in [false, true]) {
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: palette(false, 'Роза', false),
            debugShowCheckedModeBanner: false,
            home: guide
                ? const Handbook(HelpSection.home, key: ValueKey('start'))
                : Scaffold(
                    body: SafeArea(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: BenchmarkCard(j.rhythm(now)),
                      ),
                    ),
                  ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (guide) await tester.tap(find.text('Все разделы'));
      await capture(guide ? 'quick-start' : 'benchmarks');
    }
    final early = Journal()..partner = false;
    for (final offset in [0, 1, 2, 28, 29, 30]) {
      early.days.add(iso(now.subtract(Duration(days: offset))));
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          theme: palette(false, 'Роза', false),
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: DiscoveryCard(early, early.rhythm(now)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Все открытия'));
    await capture('discoveries');
    tester.view.physicalSize = const Size(740, 360);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: NearHerApp(Journal(), (_) async => fail('demo wrote data')),
      ),
    );
    await tester.pumpAndSettle();
    final demoButton = find.text('Посмотреть на примере');
    await tester.ensureVisible(demoButton);
    await tester.pumpAndSettle();
    await tester.tap(demoButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Календарь').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Справка по экрану'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await capture('demo-landscape-back');
    expect(find.byTooltip('Выйти из деморежима'), findsOneWidget);
  }, skip: !Platform.isWindows || !const bool.fromEnvironment('CAPTURE'));
}
