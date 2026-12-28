import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:nearher/backup.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/lang.dart' show Text;
import 'package:nearher/main.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/preferences.dart';
import 'package:nearher/style.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/sync_page.dart';
import 'package:nearher/pair.dart';

void main() {
  Finder key(String id) => find.byKey(ValueKey(id));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> open(WidgetTester t, Journal j) async {
    t.view.physicalSize = const Size(360, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Настройки'));
    expect(find.byType(SettingsPage), findsOneWidget);
  }

  testWidgets(
    'Search expands relevant group; pinned privacy and exit work from deep scroll',
    (t) async {
      final j = Journal()..partner = false;
      await open(t, j);
      for (final pair in {
        'ТЕМПЕРАТУРА': 'Температура',
        'фертильное окно': 'Фертильное окно',
        'темная': 'Тёмная',
        'абракадабра': 'Ничего не найдено',
      }.entries) {
        await t.enterText(key('settings-search'), pair.key);
        await t.pumpAndSettle();
        expect(find.text(pair.value), findsOneWidget);
      }
      await t.enterText(key('settings-search'), 'смена роли');
      await t.pumpAndSettle();
      expect(find.text('Перейти в режим партнёра'), findsOneWidget);
      expect(find.text('Ничего не найдено'), findsNothing);
      await tap(t, find.byTooltip('Открыть приватность'));
      expect(key('group-Цикл'), findsNothing);
      expect(find.text('Резервная копия'), findsOneWidget);
      await tap(t, key('filter-Все'));
      await t.ensureVisible(key('group-Забота'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Выйти из настроек'));
      await t.pumpAndSettle();
      expect(find.byType(SettingsPage), findsNothing);
    },
  );
  testWidgets(
    'Advanced preference persists without enabling exchange and can revert',
    (t) async {
      final j = Journal()..partner = false;
      final old = j.json()..remove('advanced');
      expect(Journal.read(jsonEncode(old)).advanced, isFalse);
      await open(t, j);
      await tap(t, key('filter-Вид'));
      await tap(t, key('advanced-mode'));
      expect(Journal.read(jsonEncode(j.json())).advanced, isTrue);
      expect(find.byTooltip('Расширенный режим включён'), findsOneWidget);
      await tap(t, key('filter-Связь'));
      expect(find.textContaining('WebDAV'), findsOneWidget);
      await tap(t, find.byTooltip('Расширенный режим включён'));
      await tap(t, key('advanced-mode'));
      expect(j.advanced, isFalse);
    },
  );
  for (final partner in [true, false]) {
    testWidgets(
      'Settings one-time QR entry never opens a code automatically, partner=$partner',
      (t) async {
        final j = Journal()..partner = partner;
        await open(t, j);
        expect(key('filter-Цикл'), partner ? findsNothing : findsOneWidget);
        if (partner) expect(find.text('Резервная копия'), findsNothing);
        await tap(t, key('filter-Связь'));
        await tap(t, key('settings-qr'));
        expect(find.byType(partner ? Receive : SharePage), findsOneWidget);
        expect(find.byType(SettingsPage), findsNothing);
        expect(j.received, isNull);
      },
    );
  }
  testWidgets('Basic mode keeps WebDAV reachable without a connection', (
    t,
  ) async {
    final j = Journal()..partner = false;
    final s = PairSync(() => j, (_) async {});
    addTearDown(s.dispose);
    await t.pumpWidget(MaterialApp(home: ConnectionPage(s, false)));
    expect(find.text('WebDAV'), findsNothing);
    await tap(t, find.text('Другой способ подключения'));
    expect(find.text('WebDAV'), findsOneWidget);
    expect(j.advanced, isFalse);
    expect(s.connected, isFalse);
  });
  testWidgets('Settings show how old the last backup is', (t) async {
    final j = Journal()..partner = false;
    await open(t, j);
    await tap(t, find.byTooltip('Открыть приватность'));
    expect(
      t.widget<Text>(key('backup-age')).data,
      'Копии ещё нет. Записи хранятся только на этом телефоне.',
    );
    await tap(t, find.byTooltip('Выйти из настроек'));

    final day = DateTime.now().subtract(const Duration(days: 5));
    final saved = Journal()
      ..partner = false
      ..lastBackup = iso(day);
    expect(Journal.read(jsonEncode(saved.json())).lastBackup, iso(day));
    expect(Journal.read(jsonEncode(Journal().json())).lastBackup, isNull);
    expect(
      () => Journal.read(jsonEncode(saved.json()..['lastBackup'] = 'soon')),
      throwsFormatException,
    );
    await t.pumpWidget(
      NearHerApp(saved, (_) async {}, key: const ValueKey('saved')),
    );
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Настройки'));
    await tap(t, find.byTooltip('Открыть приватность'));
    final label = t.widget<Text>(key('backup-age')).data;
    expect(label, startsWith('Последняя копия: ${day.day} '));
    expect(label, endsWith('${day.year} · 5 дней назад'));
  });

  test(
    'A backup file does not carry the date of the previous backup',
    () async {
      final j = Journal()
        ..partner = false
        ..lastBackup = '2026-12-01';
      final code = await backupCode();
      final restored = await unsealJournal(await sealJournal(j, code), code);
      expect(restored.lastBackup, isNull);
    },
  );
  testWidgets('Material You appears only when Android reports an accent', (
    t,
  ) async {
    addTearDown(() => systemAccent = null);
    final j = Journal()..partner = false;
    await open(t, j);
    await tap(t, find.text('Вид'));
    expect(key('theme-Океан'), findsOneWidget);
    expect(key('theme-Material You'), findsNothing);
    await tap(t, find.byTooltip('Выйти из настроек'));

    const channel = MethodChannel('nearher/day');
    final bus = t.binding.defaultBinaryMessenger;
    bus.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'accent' ? 0xFF2E7D32 - 0x100000000 : null,
    );
    addTearDown(() => bus.setMockMethodCallHandler(channel, null));
    await t.pumpWidget(NearHerApp(j, (_) async {}, key: const ValueKey('you')));
    await t.pumpAndSettle();
    expect(systemAccent, const Color(0xFF2E7D32));
    final rose = Theme.of(t.element(find.byType(Scaffold).first)).colorScheme;
    await tap(t, find.byTooltip('Настройки'));
    await tap(t, find.text('Вид'));
    await tap(t, key('theme-Material You'));
    expect(j.theme, Journal.materialYou);
    final green = Theme.of(t.element(find.byType(Scaffold).first)).colorScheme;
    expect(green.primary, isNot(rose.primary));
    expect(
      green.primary,
      ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32)).primary,
    );
    expect(Journal.read(jsonEncode(j.json())).theme, Journal.materialYou);

    // Without a wallpaper accent the saved choice falls back to the base look.
    systemAccent = null;
    expect(
      palette(false, Journal.materialYou, false).colorScheme.primary,
      palette(false, 'Роза', false).colorScheme.primary,
    );
  });
}
