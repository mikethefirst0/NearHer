import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/delight.dart';
import 'package:nearher/feel.dart';
import 'package:nearher/journal.dart';

void main() {
  testWidgets('Swipe towards the start edge deletes the item', (t) async {
    final items = ['a', 'b'];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, setState) => ListView(
              children: [
                for (final item in items)
                  SwipeDelete(
                    key: ValueKey(item),
                    onDelete: () => setState(() => items.remove(item)),
                    child: SizedBox(height: 56, child: Text(item)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.drag(find.text('a'), const Offset(500, 0));
    await t.pumpAndSettle();
    expect(items, ['a', 'b']);
    await t.drag(find.text('a'), const Offset(-500, 0));
    await t.pumpAndSettle();
    expect(items, ['b']);
    expect(find.text('a'), findsNothing);
  });

  test('Vibration setting is on by default and survives a round trip', () {
    final journal = Journal();
    expect(journal.haptics, isTrue);
    journal.haptics = false;
    expect(Journal.read(jsonEncode(journal.json())).haptics, isFalse);
  });

  for (final still in [false, true]) {
    testWidgets('Success mark is temporary, reduce-motion: $still', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: still),
              child: Builder(
                builder: (context) => TextButton(
                  onPressed: () => celebrate(context),
                  child: const Text('go'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('go'));
      await t.pump();
      expect(
        find.byKey(const ValueKey('success-bloom')),
        still ? findsNothing : findsOneWidget,
      );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('success-bloom')), findsNothing);
    });
  }
}
