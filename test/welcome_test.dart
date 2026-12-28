import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/main.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/transfer.dart';
import 'package:nearher/welcome.dart';
import 'package:nearher/sync_page.dart';
import 'package:nearher/backup.dart';

void main() {
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Finder key(String s) => find.byKey(ValueKey(s));
  testWidgets(
    'Back from intro leaves role unset and backup restore available',
    (t) async {
      final j = Journal();
      await t.pumpWidget(NearHerApp(j, (_) async => fail('unexpected save')));
      await tap(t, key('welcome-owner'));
      expect(find.byType(IntroGuide), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(j.partner, isNull);
      await tap(t, find.text('Из резервной копии'));
      expect(find.byType(BackupPage), findsOneWidget);
    },
  );
  for (final partner in [false, true]) {
    testWidgets('Practice is isolated, repeatable and not required: $partner', (
      t,
    ) async {
      final j = Journal();
      await t.pumpWidget(NearHerApp(j, (_) async => fail('unexpected save')));
      await tap(t, key(partner ? 'welcome-partner' : 'welcome-owner'));
      await tap(t, key('try-feature'));
      if (partner) {
        expect(find.text('Мало сил'), findsNothing);
        await tap(t, key('practice-status'));
        expect(find.text('Мало сил'), findsOneWidget);
        expect(find.text('Тёплый чай'), findsOneWidget);
      } else {
        for (final count in [4, 0]) {
          final gesture = await t.startGesture(
            t.getCenter(key('date-2026-12-08')),
          );
          await t.pump(const Duration(milliseconds: 600));
          await gesture.moveTo(t.getCenter(key('date-2026-12-11')));
          await gesture.up();
          await t.pumpAndSettle();
          expect(find.text('Отмечено дней: $count'), findsOneWidget);
        }
        await tap(t, key('date-2026-12-09'));
        expect(find.text('Отмечено дней: 1'), findsOneWidget);
      }
      await tap(t, find.text('Вернуться к знакомству'));
      await tap(t, key('try-feature'));
      expect(
        find.text(partner ? 'Мало сил' : 'Отмечено дней: 1'),
        findsNothing,
      );
      expect(j.days, isEmpty);
      expect(j.partner, isNull);
      expect(j.received, isNull);
    });
    testWidgets(
      'Role handoff opens setup without choosing files or connecting: $partner',
      (t) async {
        final j = Journal();
        final saves = <Journal>[];
        await t.pumpWidget(
          NearHerApp(j, (value) async {
            saves.add(value);
          }),
        );
        await tap(t, key(partner ? 'welcome-partner' : 'welcome-owner'));
        expect(saves, isEmpty);
        await tap(t, key('start-extra'));
        expect(saves.single.partner, partner);
        expect(j.days, isEmpty);
        if (partner) {
          final page = t.widget<ConnectionPage>(find.byType(ConnectionPage));
          expect(page.sync.connected, isFalse);
          expect(page.sync.history, isEmpty);
        } else {
          expect(find.byType(TransferPage), findsOneWidget);
          expect(find.text('Выбрать файл'), findsOneWidget);
        }
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );
    testWidgets('Start offline and replay without new writes: $partner', (
      t,
    ) async {
      final j = Journal();
      var saves = 0;
      await t.pumpWidget(
        NearHerApp(j, (_) async {
          saves++;
        }),
      );
      await tap(t, key(partner ? 'welcome-partner' : 'welcome-owner'));
      await tap(t, key('start-home'));
      expect(j.partner, partner);
      await tap(t, find.byTooltip('Настройки'));
      await tap(t, key('intro-replay'));
      expect(t.widget<IntroGuide>(find.byType(IntroGuide)).partner, partner);
      expect(key('start-extra'), findsNothing);
      await tap(t, key('guide-role-${!partner}'));
      expect(
        find.text(partner ? 'Ваш личный календарь' : 'Поддержка в паре'),
        findsOneWidget,
      );
      expect(j.partner, partner);
      expect(key('start-extra'), findsNothing);
      await tap(t, find.text('Готово'));
      expect(saves, 1);
    });
  }
  testWidgets(
    'Temporary demo can be edited and dismissed without touching the fresh journal',
    (t) async {
      final j = Journal();
      final original = jsonEncode(j.json());
      var saves = 0;
      await t.pumpWidget(
        NearHerApp(j, (_) async {
          saves++;
        }),
      );
      await tap(t, find.text('Посмотреть на примере'));
      await tap(t, find.text('Отметить день месячных'));
      expect(find.text('Снять отметку за сегодня'), findsOneWidget);
      await tap(t, find.text('Пара').last);
      expect(find.byType(SyncTile), findsNothing);
      expect(
        t
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Выбрать данные'),
            )
            .onPressed,
        isNull,
      );
      await tap(t, find.byTooltip('Выйти из деморежима'));
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(jsonEncode(j.json()), original);
      expect(saves, 0);
    },
  );
  testWidgets('Demo back after rotation closes help, then tab, then example', (
    t,
  ) async {
    final journal = Journal();
    final original = jsonEncode(journal.json());
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(360, 740);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(NearHerApp(journal, (_) async => fail('demo saved')));
    await tap(t, find.text('Посмотреть на примере'));
    await tap(t, find.text('Календарь').last);
    await tap(t, find.byTooltip('Справка по экрану'));
    t.view.physicalSize = const Size(740, 360);
    await t.pumpAndSettle();
    expect(find.text('Справочник'), findsOneWidget);
    Future<void> back() async {
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
    }

    await back();
    expect(find.text('Справочник'), findsNothing);
    expect(find.byTooltip('Выйти из деморежима'), findsOneWidget);
    // Landscape is wide enough for the side rail.
    int? selected() =>
        t.widget<NavigationRail>(find.byType(NavigationRail)).selectedIndex;
    expect(selected(), 1);
    await back();
    expect(selected(), 0);
    t.view.physicalSize = const Size(360, 740);
    await t.pumpAndSettle();
    await back();
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(jsonEncode(journal.json()), original);
  });
  testWidgets('Narrow display with large font keeps choices reachable', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.7;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(NearHerApp(Journal(), (_) async {}));
    await tap(t, key('welcome-partner'));
    expect(t.takeException(), isNull);
    await tap(t, key('start-home'));
    expect(find.byType(WelcomePage), findsNothing);
  });
}
