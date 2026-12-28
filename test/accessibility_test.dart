import 'dart:convert';
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/calendar.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/main.dart';
import 'package:nearher/pair.dart';
import 'package:nearher/preferences.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/today.dart';

void main() {
  final day = DateTime.utc(2026, 12, 25);
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Finder k(String id) => find.byKey(ValueKey(id));
  testWidgets('System reduced motion takes precedence over app preference', (
    t,
  ) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final j = Journal()..partner = false;
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    expect(j.reduceMotion, isFalse);
    expect(
      MediaQuery.disableAnimationsOf(t.element(find.byType(Today))),
      isTrue,
    );
  });
  void compact(WidgetTester t) {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets(
    'Screen reader can open a diary without changing dates; future dates expose only real actions',
    (t) async {
      final j = Journal()..partner = false;
      DateTime? edited, marked;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Calendar(
              day,
              j,
              (d) => marked = d,
              onEdit: (d) => edited = d,
            ),
          ),
        ),
      );
      final now = t.getSemantics(k('date-2026-12-25'));
      final future = t.getSemantics(k('date-2026-12-26'));
      expect(
        now.getSemanticsData().hasAction(SemanticsAction.longPress),
        isTrue,
      );
      expect(future.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
      expect(future.getSemanticsData().flagsCollection.isButton, isFalse);
      final dateNode = find.semantics.byLabel(RegExp('25 декабря, 2026'));
      t.semantics.longPress(dateNode);
      await t.pump();
      expect(edited, day);
      expect(marked, isNull);
      t.semantics.tap(dateNode);
      await t.pump();
      expect(marked, day);
    },
  );
  testWidgets('Reduced motion is local and reversible', (t) async {
    final j = Journal()..partner = false;
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Настройки'));
    await tap(t, k('filter-Вид'));
    await tap(t, k('reduce-motion'));
    expect(Journal.read(jsonEncode(j.json())).reduceMotion, isTrue);
    await tap(t, find.byTooltip('Выйти из настроек'));
    expect(
      MediaQuery.disableAnimationsOf(t.element(find.byType(Today))),
      isTrue,
    );
    await tap(t, find.byTooltip('Настройки'));
    await tap(t, k('filter-Вид'));
    await tap(t, k('reduce-motion'));
    expect(j.reduceMotion, isFalse);
  });
  testWidgets(
    'Reduced motion starts QR paused; explicit frame step still works',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: SharePage(Rhythm([iso(day)], day), 'low_energy'),
          ),
        ),
      );
      for (final label in [
        'Менструация',
        'Мало сил',
        'Следующая менструация',
        'Показать QR-код',
      ]) {
        await tap(t, find.text(label));
      }
      await t.pump(const Duration(seconds: 2));
      expect(find.textContaining('Кадр 1 из'), findsOneWidget);
      expect(find.byTooltip('Воспроизвести'), findsOneWidget);
      await tap(t, find.byTooltip('Следующий кадр'));
      expect(find.textContaining('Кадр 2 из'), findsOneWidget);
    },
  );
  testWidgets('Diary with 200 percent font at 320 logical pixels', (t) async {
    compact(t);
    await t.pumpWidget(
      MaterialApp(
        home: EntryPage(day, {'temperature': 36.5}, onFields: (_) {}),
      ),
    );
    await t.pumpAndSettle();
    await t.drag(find.byType(ListView), const Offset(0, -540));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
  testWidgets('Cycle settings and search at 200 percent font', (t) async {
    compact(t);
    final j = Journal()..partner = false;
    final sync = PairSync(() => j, (_) async {});
    addTearDown(sync.dispose);
    await t.pumpWidget(
      MaterialApp(home: SettingsPage(j, (f) => f(), (_) {}, sync, () {})),
    );
    await t.enterText(k('settings-search'), 'прогноз');
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
  testWidgets('Large text on month calendar with all markers', (t) async {
    compact(t);
    final j = Journal()
      ..partner = false
      ..example(day);
    j.record(iso(day), {
      'flow': 'spot',
      'pms': ['fatigue'],
    });
    j.dates['День'] = iso(day);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Calendar(day, j, (_) {}, month: true, onBatch: (_) {}),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
