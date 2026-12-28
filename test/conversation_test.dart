import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/conversation.dart';
import 'package:nearher/today.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/journal.dart';

class TestState extends PairSync {
  TestState() : super(() => Journal(), (_) async {});
  bool connectedValue = false,
      correct = true,
      pausedValue = false,
      loadingValue = false;
  final selected = <String>{};
  @override
  bool get connected => connectedValue;
  @override
  bool get correctRole => connectedValue && correct;
  @override
  bool get paused => pausedValue;
  @override
  bool get loading => loadingValue;
  @override
  Set<String> get fields => selected;
  void refresh() => notifyListeners();
}

void main() {
  testWidgets(
    'Status privacy follows the live field, pause, role and loading state without sending',
    (t) async {
      final s = TestState();
      addTearDown(s.dispose);
      bool opened = false;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: StatusPrivacy(s, () => opened = true)),
        ),
      );
      Future<void> check(String word) async {
        s.refresh();
        await t.pumpAndSettle();
        expect(find.textContaining(word), findsOneWidget);
      }

      await check('не отправляется автоматически');
      s.loadingValue = true;
      await check('Проверяем');
      s.loadingValue = false;
      s.connectedValue = true;
      await check('не входит');
      s.selected.add('dayStatus');
      await check('включён в автообмен');
      s.pausedValue = true;
      await check('на паузе');
      s.correct = false;
      await check('другая роль');
      await t.tap(find.byType(ListTile));
      expect(opened, isTrue);
      expect(s.history, isEmpty);
    },
  );
  test('Android accepts exactly the fixed article addresses', () {
    final native = File(
      'android/app/src/main/kotlin/dev/nearher/app/MainActivity.kt',
    ).readAsStringSync();
    final entries = RegExp(r'"(https://[^"]+)"')
        .allMatches(
          native.split('val readingLinks = setOf(').last.split(')').first,
        )
        .map((m) => m[1])
        .toSet();
    expect(entries, readingList.map((r) => r.$3).toSet());
    for (final item in readingList) {
      final url = Uri.parse(item.$3);
      expect(url.scheme, 'https');
      expect(
        url.hasQuery || url.hasFragment || url.userInfo.isNotEmpty,
        isFalse,
      );
    }
  });
  for (final partner in [true, false]) {
    testWidgets(
      'Talk guide uses the right voice and opens links only on tap: $partner',
      (t) async {
        final sent = <Object?>[];
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(ConversationPage.channel, (
          call,
        ) async {
          sent.add(call.arguments);
          return true;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(
            ConversationPage.channel,
            null,
          ),
        );
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(body: ConversationGuide(partner: partner)),
          ),
        );
        await t.tap(find.text('Как поговорить о месячных'));
        await t.pumpAndSettle();
        expect(
          find.textContaining(partner ? topics.first.$5 : topics.first.$4),
          findsOneWidget,
        );
        expect(
          find.textContaining(partner ? topics.first.$4 : topics.first.$5),
          findsNothing,
        );
        final resources = find.text('Проверенные материалы');
        await t.scrollUntilVisible(
          resources,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await t.pumpAndSettle();
        await t.tap(resources);
        await t.pumpAndSettle();
        expect(sent, isEmpty);
        final first = find.byKey(const ValueKey('reading-0'));
        await t.ensureVisible(first);
        await t.pumpAndSettle();
        await t.tap(first);
        await t.pumpAndSettle();
        expect(sent, [readingList.first.$3]);
      },
    );
  }
}
