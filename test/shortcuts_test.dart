import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/main.dart';
import 'package:nearher/diary.dart';
import 'package:nearher/guard.dart';
import 'package:nearher/journal.dart';

void main() {
  void resume(WidgetTester t) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
  }

  const channel = MethodChannel('nearher/shortcuts');
  for (final action in ['entry', 'calendar', 'unknown', 'partner', 'locked']) {
    testWidgets('Widget shortcut: $action', (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(androidDevice, isTrue);
      final bus = t.binding.defaultBinaryMessenger;
      int reads = 0;
      bus.setMockMethodCallHandler(channel, (call) async {
        reads++;
        return action == 'partner' ? 'entry' : action;
      });
      addTearDown(() => bus.setMockMethodCallHandler(channel, null));
      final j = Journal()
        ..partner = action == 'partner'
        ..deviceLock = action == 'locked';
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      expect(reads, action == 'locked' ? 0 : 1);
      expect(
        find.byType(EntryPage),
        action == 'entry' ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('План поездки'),
        action == 'calendar' ? findsOneWidget : findsNothing,
      );
      if (action == 'entry') {
        await t.tap(find.byKey(const ValueKey('pain3')));
        await t.pumpAndSettle();
        resume(t);
        await t.pumpAndSettle();
        expect(find.byType(EntryPage, skipOffstage: false), findsOneWidget);
        expect(find.text('3 из 5'), findsOneWidget);
      }
      expect(j.entries, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }
  testWidgets('Unlock result cannot survive background transition', (t) async {
    final result = Completer<bool>();
    await t.pumpWidget(
      MaterialApp(
        home: PrivacyGate(
          enabled: true,
          verify: () => result.future,
          child: const Text('Private'),
        ),
      ),
    );
    await t.tap(find.text('Разблокировать'));
    resume(t);
    result.complete(true);
    await t.pumpAndSettle();
    expect(find.text('Private'), findsNothing);
    expect(find.text('Разблокировать'), findsOneWidget);
  });
}
