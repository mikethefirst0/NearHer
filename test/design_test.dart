import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/feel.dart';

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
}
