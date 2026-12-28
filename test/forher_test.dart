import 'dart:convert';

import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/main.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/intimacy.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/sync_page.dart';
import 'package:nearher/today.dart';
import 'package:nearher/preferences.dart';

class _Active extends PairSync {
  _Active(Journal j) : super(() => j, (_) async {});
  @override
  bool get connected => true;
  @override
  bool get correctRole => true;
}

void main() {
  Finder k(String s) => find.byKey(ValueKey(s));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  test('ForHer suppresses even explicitly selected outgoing fields; default stays paired UI', () {
    final now = DateTime(2026, 12, 25, 12);
    final j = Journal()..partner = false;
    j.feelings[iso(now)] = 'low_energy';
    final map = j.json()..remove('personalOnly');
    expect(Journal.read(jsonEncode(map)).pairTabVisible, isTrue);
    expect(outbound(j, {'dayStatus'}, now), isNotNull);
    j.personalOnly = true;
    final restored = Journal.read(jsonEncode(j.json()));
    expect(restored.personalOnly, isTrue);
    expect(restored.pairTabVisible, isFalse);
    expect(outbound(restored, {'dayStatus'}, now), isNull);
    expect(restored.feelings, j.feelings);
  });
  testWidgets(
    'ForHer selected on onboarding, reversed from settings, no launcher change on mere tab hiding',
    (t) async {
      final changes = <Object?>[];
      const channel = MethodChannel('nearher/launcher');
      final bus = t.binding.defaultBinaryMessenger;
      bus.setMockMethodCallHandler(channel, (call) async {
        changes.add(call.arguments);
        return true;
      });
      addTearDown(() => bus.setMockMethodCallHandler(channel, null));
      final j = Journal();
      final saves = <Journal>[];
      await t.pumpWidget(
        NearHerApp(j, (v) async {
          saves.add(v);
        }),
      );
      await tap(t, k('welcome-owner'));
      await tap(t, k('start-personal'));
      expect(changes, isEmpty);
      await tap(t, k('start-home'));
      expect(changes, [true]);
      expect(saves.single.personalOnly, isTrue);
      expect(find.text('ForHer'), findsOneWidget);
      expect(find.text('Пара'), findsNothing);
      expect(find.byType(StatusPrivacy), findsNothing);
      await tap(t, find.byTooltip('Настройки'));
      await tap(t, k('filter-Связь'));
      expect(k('settings-qr'), findsNothing);
      expect(find.byType(SyncTile), findsNothing);
      await tap(t, k('personal-mode'));
      expect(changes, [true, false]);
      await tap(t, k('pair-tab-toggle'));
      expect(changes, [true, false]);
      expect(j.personalOnly, isFalse);
      expect(j.showPairTab, isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
  testWidgets('Active exchange must be paused before selecting personal mode', (
    t,
  ) async {
    final j = Journal()..partner = false;
    final s = _Active(j);
    addTearDown(s.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: SettingsPage(j, (f) => f(), (_) {}, s, () {}, connection: true),
      ),
    );
    expect(t.widget<SwitchListTile>(k('personal-mode')).onChanged, isNull);
    expect(j.personalOnly, isFalse);
  });
  testWidgets('Personal mode retains access to ungated health guidance', (
    t,
  ) async {
    final j = Journal()
      ..partner = false
      ..personalOnly = true;
    final before = jsonEncode(j.json());
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Настройки'));
    await tap(t, k('filter-Забота'));
    await tap(t, find.text('Секс и близость'));
    await tap(t, k('topic-group-true'));
    await tap(t, find.text(oralTopics.first.$1));
    expect(find.text(oralTopics.first.$2), findsOneWidget);
    expect(oralTopics.length, 7);
    expect(jsonEncode(j.json()), before);
  });
}
