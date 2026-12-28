import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/benchmarks.dart';
import 'package:nearher/calendar.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/handbook.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/sync_page.dart';

class _Linked extends PairSync {
  _Linked(Journal j) : super(() => j, (_) async {});
  @override
  bool get connected => true;
  @override
  bool get correctRole => true;
  @override
  String? get pairingCode => 'test:abcdefghijk:synthetic';
}

void main() {
  final today = DateTime.utc(2026, 12, 25);
  // Newest period ends at `today`; intervals are listed from newest to oldest.
  Journal history(List<int> intervals, {int bleed = 5}) {
    final j = Journal()..partner = false;
    var start = today.subtract(Duration(days: bleed - 1));
    for (final gap in [0, ...intervals]) {
      start = start.subtract(Duration(days: gap));
      for (int i = 0; i < bleed; i++) {
        j.days.add(iso(start.add(Duration(days: i))));
      }
    }
    return j;
  }

  test('Ranges: within, edge where sources differ, outside and unknown', () {
    final empty = Benchmarks(Journal().rhythm(today));
    expect([
      empty.cycleFit,
      empty.periodFit,
      empty.spreadFit,
    ], everyElement(RangeFit.unknown));
    expect(empty.attention, isFalse);

    final regular = Benchmarks(history([28, 29, 28]).rhythm(today));
    expect((regular.count, regular.cycle, regular.period), (3, 28, 5));
    expect(regular.spread, 1);
    expect([
      regular.cycleFit,
      regular.periodFit,
      regular.spreadFit,
    ], everyElement(RangeFit.within));

    final edge = Benchmarks(history([37, 37], bleed: 8).rhythm(today));
    expect(edge.cycleFit, RangeFit.edge);
    expect(edge.periodFit, RangeFit.edge);
    expect(edge.spreadFit, RangeFit.within);
    expect(edge.attention, isFalse);
    expect(
      Benchmarks(history([22, 31]).rhythm(today)).spreadFit,
      RangeFit.edge,
    );

    final wide = Benchmarks(history([40, 55], bleed: 9).rhythm(today));
    expect((wide.cycle, wide.spread), (48, 15));
    expect([
      wide.cycleFit,
      wide.periodFit,
      wide.spreadFit,
    ], everyElement(RangeFit.outside));
    expect(wide.attention, isTrue);

    final single = Benchmarks(history([30]).rhythm(today));
    expect(single.cycleFit, RangeFit.within);
    expect(single.spreadFit, RangeFit.unknown);
  });

  test('Excluded and implausible cycles do not affect the comparison', () {
    final j = history([28, 60, 28]);
    final r = j.rhythm(today);
    expect(Benchmarks(r).cycleFit, RangeFit.outside);
    j.excluded.add(iso(r.periods[2].start));
    final b = Benchmarks(j.rhythm(today));
    expect((b.count, b.cycle, b.spread), (2, 28, 0));
    // A gap longer than 90 days is treated as missing records.
    expect(Benchmarks(history([28, 200, 28]).rhythm(today)).count, 2);
  });

  test('Every inline help link points at an existing handbook topic', () {
    final call = RegExp(
      r"(?:helpTitle\(\s*'[^']*',\s*|HelpLink\(\s*)HelpSection\.(\w+),\s*'([^']+)'",
    );
    var links = 0;
    for (final file in Directory('lib').listSync().whereType<File>()) {
      for (final m in call.allMatches(file.readAsStringSync())) {
        final section = HelpSection.values.byName(m[1]!);
        expect(
          instructions[section]!.map((tip) => tip.$1),
          contains(m[2]),
          reason: '${file.path}: ${m[2]}',
        );
        links++;
      }
    }
    expect(links, greaterThanOrEqualTo(18));
    expect(quickStart.length, 5);
  });

  testWidgets('Card fits a narrow screen with large text and opens its topic', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final j = history([40, 55], bleed: 9)..profile = 'postpartum';
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: BenchmarkCard(j.rhythm(today), profile: j.profile),
          ),
        ),
      ),
    );
    expect(find.text('Средний цикл · 48 дн.'), findsOneWidget);
    expect(find.text('Вне ориентира'), findsNWidgets(3));
    expect(find.textContaining('обсудить с гинекологом'), findsOneWidget);
    expect(find.textContaining('«После родов»'), findsOneWidget);
    await t.ensureVisible(find.text('Когда обратиться к врачу'));
    await t.tap(find.text('Когда обратиться к врачу'));
    await t.pumpAndSettle();
    expect(find.textContaining('каждые 1–2 часа'), findsOneWidget);
    expect(find.textContaining('Срочно:'), findsOneWidget);
    await t.ensureVisible(find.byTooltip('Справка: Ориентиры цикла'));
    await t.tap(find.byTooltip('Справка: Ориентиры цикла'));
    await t.pumpAndSettle();
    expect(find.byType(Handbook), findsOneWidget);
    // The requested topic is first and already expanded.
    expect(find.textContaining('источники расходятся'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets(
    'Empty history explains what is needed; all sections has a start',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: BenchmarkCard(Journal().rhythm(today)),
            ),
          ),
        ),
      );
      expect(find.textContaining('после первого завершённого цикла'), findsOne);
      expect(find.text('Пока мало данных'), findsNWidgets(3));
      await t.pumpWidget(const MaterialApp(home: Handbook(HelpSection.home)));
      await t.tap(find.text('Все разделы'));
      await t.pumpAndSettle();
      expect(find.text('С чего начать'), findsOneWidget);
      expect(find.textContaining('Обмен с партнёром выключен'), findsOneWidget);
    },
  );

  testWidgets('Long history keeps six cycles visible and folds the rest', (
    t,
  ) async {
    final j = history([28, 29, 28, 30, 28, 27, 28]);
    final toggled = <String>[];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Analysis(j.rhythm(today), toggled.add),
          ),
        ),
      ),
    );
    expect(find.byType(CheckboxListTile), findsNWidgets(6));
    await t.ensureVisible(find.text('Ранние циклы · 2'));
    await t.tap(find.text('Ранние циклы · 2'));
    await t.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNWidgets(8));
    await t.ensureVisible(find.byType(CheckboxListTile).last);
    await t.tap(find.byType(CheckboxListTile).last);
    expect(toggled, [iso(j.rhythm(today).periods.last.start)]);
  });

  testWidgets(
    'Pair code is copied only after an explicit tap, with a warning',
    (t) async {
      final copied = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final j = Journal()..partner = false;
      await t.pumpWidget(MaterialApp(home: ConnectionPage(_Linked(j), false)));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Показать код подключения'));
      await t.tap(find.text('Показать код подключения'));
      await t.pumpAndSettle();
      expect(copied, isEmpty);
      await t.tap(find.text('Код текстом'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.byKey(const ValueKey('copy-pair-code')));
      await t.tap(find.byKey(const ValueKey('copy-pair-code')));
      await t.pumpAndSettle();
      expect(copied, ['test:abcdefghijk:synthetic']);
      expect(find.text('Скопировано'), findsOneWidget);
      expect(find.textContaining('остаётся в буфере обмена'), findsOneWidget);
    },
  );
}
