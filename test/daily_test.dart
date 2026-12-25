import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/daily.dart';

void main() {
  test('Local time boundaries', () {
    expect([0, 65, 1439].map(dailyLabel), ['00:00', '01:05', '23:59']);
  });
  for (final mode in ['off', 'cancel', 'deny', 'enable', 'disable']) {
    testWidgets('Reminder: $mode', (tester) async {
      final bus = tester.binding.defaultBinaryMessenger;
      const channel = MethodChannel('nearher/day');
      var minute = mode == 'disable' ? 65 : -1;
      var granted = mode == 'disable';
      final calls = <String>[];
      bus.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'read':
            return {'minute': minute, 'allowed': granted};
          case 'save':
            minute = call.arguments as int;
            return null;
          case 'permission':
            granted = mode == 'enable';
            return granted;
          default:
            throw StateError(call.method);
        }
      });
      addTearDown(() => bus.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: DailyTile())),
      );
      await tester.pumpAndSettle();
      expect(calls, ['read']);
      if (mode == 'off') return;
      await tester.tap(find.text('Минута для себя'));
      await tester.pumpAndSettle();
      if (mode == 'disable') {
        expect(minute, -1);
        expect(calls, ['read', 'save', 'read']);
        return;
      }
      if (mode == 'cancel') {
        Navigator.pop(tester.element(find.byType(TimePickerDialog)));
      } else {
        await tester.tap(find.text('OK'));
      }
      await tester.pumpAndSettle();
      if (mode == 'enable') {
        expect(minute, 1200);
        expect(find.textContaining('20:00'), findsOneWidget);
      } else {
        expect(minute, -1);
        expect(calls, mode == 'cancel' ? ['read'] : ['read', 'permission']);
        if (mode == 'deny') {
          expect(find.textContaining('запрещены'), findsOneWidget);
        }
      }
    });
  }
}
