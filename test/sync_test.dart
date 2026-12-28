import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/envelope.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/sync_wire.dart';
import 'package:nearher/sync_page.dart';

class FakeVault implements Vault {
  String? value;
  bool fail = false;
  @override
  Future<String?> load() async => value;
  @override
  Future<void> write(String? v) async {
    if (fail) throw StateError('offline');
    value = v;
  }
}

class Loopback {
  String? body;
  String? path;
  final calls = <String>[];
  bool safe = true;
  Wire adapter() => Wire(
    factory: () => MockClient((req) async {
      calls.add(req.method);
      if (req.url.scheme != 'https' || req.followRedirects) safe = false;
      if (req.method != 'GET') {
        body = req.body;
        path = req.url.path;
        if (body!.contains('private') ||
            body!.contains('phase') ||
            body!.contains('cpair1:')) {
          safe = false;
        }
        return http.Response('', 200);
      }
      if (req.url.host == 'ntfy.sh') {
        if (req.url.path != '${path!}/json' ||
            req.url.queryParameters['since'] != 'latest') {
          safe = false;
        }
        return http.Response(
          jsonEncode({'event': 'message', 'message': body}),
          200,
        );
      }
      if (req.url.path != path) safe = false;
      return http.Response(body ?? '', 200);
    }),
  );
}

void main() {
  final now = DateTime.utc(2026, 12, 25, 12);
  test('Local history clear preserves pairing, pause and last transfer, rolls back on write failure', () async {
    final j = Journal()
      ..partner = false
      ..example(civil(now));
    final server = Loopback(), vault = FakeVault();
    final key = await newCode();
    final sync = PairSync(
      () => j,
      (_) async {},
      wire: server.adapter(),
      vault: vault,
      clock: () => now,
    );
    addTearDown(sync.dispose);
    sync.foreground(true);
    await sync.configure(
      LinkConfig(
        partner: false,
        channel: Channel.relay,
        code: key,
        fields: {'phase'},
      ),
    );
    await sync.run();
    await sync.setOptions(pause: true);
    expect(sync.history.length, 1);
    vault.fail = true;
    expect(await sync.clearHistory(), false);
    expect(sync.history.length, 1);
    vault.fail = false;
    expect(await sync.clearHistory(), true);
    final restored = PairSync(() => j, (_) async {}, vault: vault);
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.history, isEmpty);
    expect(restored.last, now);
    expect(restored.paused, true);
    expect(restored.pairingCode, key);
    expect(restored.fields, {'phase'});
    expect(server.calls.length, 1);
  });
  test(
    'Pause persists; edits keep pairing and log only published keys',
    () async {
      final j = Journal()
        ..partner = false
        ..example(civil(now));
      j.feelings[iso(now)] = 'low_energy';
      final server = Loopback(), vault = FakeVault();
      final key = await newCode();
      final sync = PairSync(
        () => j,
        (_) async {},
        wire: server.adapter(),
        vault: vault,
        clock: () => now,
      );
      addTearDown(sync.dispose);
      sync.foreground(true);
      await sync.configure(
        LinkConfig(
          partner: false,
          channel: Channel.relay,
          code: key,
          fields: {'phase'},
        ),
      );
      await sync.run();
      expect(sync.history.single.keys, ['phase']);
      expect(await sync.setOptions(pause: true), true);
      await sync.run(manual: true);
      expect(server.calls.length, 1);
      final restored = PairSync(
        () => j,
        (_) async {},
        wire: server.adapter(),
        vault: vault,
        clock: () => now.add(const Duration(minutes: 1)),
      );
      addTearDown(restored.dispose);
      await restored.load();
      restored.foreground(true);
      expect(restored.paused, true);
      await restored.setOptions(selected: {'dayStatus'});
      await restored.run();
      expect(server.calls.length, 1);
      await restored.setOptions(pause: false);
      await restored.run();
      expect(server.calls.length, 2);
      expect(restored.history.first.keys, ['dayStatus']);
      expect(restored.history.length, 2);
      expect(vault.value!.contains('low_energy'), false);
      final snapshot = Snapshot.parse(await openEnvelope(server.body!, key));
      expect(snapshot.phase, isNull);
      expect(snapshot.status, 'low_energy');
      restored.foreground(false);
      await restored.run(manual: true);
      expect(server.calls.length, 2);
    },
  );
  test('Previously imported newer data is not rolled back', () async {
    final code = await newCode();
    final r = Rhythm([iso(now)], civil(now));
    final j = Journal()
      ..partner = true
      ..received = Snapshot.make(r, null, {'phase'}, now);
    final server = Loopback()
      ..path = '/snapshot.enc.json'
      ..body = await protect(
        Snapshot.make(r, null, {
          'phase',
        }, now.subtract(const Duration(hours: 5))),
        code,
      );
    int count = 0;
    final sync = PairSync(
      () => j,
      (_) async {
        count++;
      },
      wire: server.adapter(),
      vault: FakeVault(),
      clock: () => now,
    );
    addTearDown(sync.dispose);
    sync.foreground(true);
    await sync.configure(
      LinkConfig(
        partner: true,
        channel: Channel.webdav,
        endpoint: 'https://example.invalid/',
        code: code,
      ),
    );
    await sync.run();
    expect(count, 0);
    expect(sync.history, isEmpty);
    expect(sync.last, now);
  });
  for (final channel in Channel.values) {
    test(
      'Two devices: ${channel.name} encrypted, scoped, idempotent, persistent',
      () async {
        final j = Journal()
          ..partner = false
          ..example(civil(now));
        j.notes.add('private');
        j.feelings[iso(now)] = 'low_energy';
        final other = Journal()..partner = true;
        final server = Loopback(), vault = FakeVault();
        final sender = PairSync(
          () => j,
          (_) async {},
          vault: vault,
          wire: server.adapter(),
          clock: () => now,
        );
        int reads = 0;
        final reader = PairSync(
          () => other,
          (s) async {
            reads++;
            other.received = s;
          },
          vault: FakeVault(),
          wire: server.adapter(),
          clock: () => now,
        );
        addTearDown(sender.dispose);
        addTearDown(reader.dispose);
        final key = await newCode();
        final endpoint = channel == Channel.relay
            ? ''
            : 'https://example.invalid/dav/nearher/';
        expect(
          await sender.configure(
            LinkConfig(
              partner: false,
              channel: channel,
              code: key,
              endpoint: endpoint,
              fields: {'phase'},
            ),
          ),
          true,
        );
        expect(
          await reader.configure(
            LinkConfig(
              partner: true,
              channel: channel,
              code: key,
              endpoint: endpoint,
            ),
          ),
          true,
        );
        await sender.run();
        expect(server.calls, isEmpty);
        sender.foreground(true);
        reader.foreground(true);
        await sender.run();
        await reader.run();
        expect(reads, 1);
        expect(server.safe, true);
        final snap = Snapshot.parse(other.received!);
        expect(snap.phase, 'luteal');
        expect(snap.status, isNull);
        expect(snap.start, isNull);
        expect(jsonEncode(j.json()).contains(key), false);
        j.notes.add('other');
        await sender.run();
        await reader.run();
        expect(reads, 1);
        expect(server.calls, [
          channel == Channel.relay ? 'POST' : 'PUT',
          'GET',
          'GET',
        ]);
        expect(reader.pairingCode, isNull);
        final restarted = PairSync(() => j, (_) async {}, vault: vault);
        addTearDown(restarted.dispose);
        await restarted.load();
        expect(restarted.connected, true);
        expect(restarted.last, now);
        expect(await sender.configure(null), true);
        expect(vault.value == null, true);
        await sender.run(manual: true);
        expect(server.calls.length, 3);
      },
    );
  }
  test('Reject HTTP, URLs with embedded auth and query parameters', () {
    expect(
      davUri('https://example.invalid/dav').path,
      '/dav/snapshot.enc.json',
    );
    for (final url in [
      'http://example.invalid',
      'https://u@example.invalid',
      'https://example.invalid/dav?q=x',
      'https://example.invalid/dav#id',
    ]) {
      expect(() => davUri(url), throwsA(LinkProblem.address));
    }
  });
  test('No default send, no partner writes, no unapproved fields and no role fallback', () async {
    final server = Loopback(),
        vault = FakeVault(),
        j = Journal()..partner = false;
    final sync = PairSync(
      () => j,
      (_) async {},
      wire: server.adapter(),
      vault: vault,
    );
    addTearDown(sync.dispose);
    sync.foreground(true);
    await sync.run();
    expect(server.calls, isEmpty);
    final key = await newCode();
    for (final fields in [
      <String>{},
      {'notes'},
      {'cycles'},
    ]) {
      expect(
        await sync.configure(
          LinkConfig(
            partner: false,
            channel: Channel.relay,
            code: key,
            fields: fields,
          ),
        ),
        false,
      );
    }
    expect(
      await sync.configure(
        LinkConfig(
          partner: false,
          channel: Channel.relay,
          code: key,
          fields: {'phase'},
        ),
      ),
      true,
    );
    await sync.run();
    expect(server.calls, isEmpty);
    j.partner = true;
    sync.changed();
    await sync.run(manual: true);
    expect(server.calls, isEmpty);
    await expectLater(
      server.adapter().exchange(
        LinkConfig(partner: true, channel: Channel.relay, code: key),
        envelope: '{}',
      ),
      throwsA(LinkProblem.invalid),
    );
  });
  test('Storage failure prevents automatic publishing', () async {
    final j = Journal()
      ..partner = false
      ..example(now);
    final server = Loopback(), vault = FakeVault()..fail = true;
    final sync = PairSync(
      () => j,
      (_) async {},
      wire: server.adapter(),
      vault: vault,
    );
    addTearDown(sync.dispose);
    sync.foreground(true);
    expect(
      await sync.configure(
        LinkConfig(
          partner: false,
          channel: Channel.relay,
          code: await newCode(),
          fields: {'phase'},
        ),
      ),
      false,
    );
    await sync.run();
    expect(server.calls, isEmpty);
  });
  test('Disconnect discards pending download', () async {
    final j = Journal()..partner = true;
    final started = Completer<void>(), reply = Completer<String>();
    final key = await newCode();
    final encrypted = await protect(
      Snapshot.make(Rhythm([iso(now)], civil(now)), null, {'phase'}, now),
      key,
    );
    final wire = Wire(
      factory: () => MockClient((_) async {
        started.complete();
        return http.Response(await reply.future, 200);
      }),
    );
    int calls = 0;
    final sync = PairSync(
      () => j,
      (_) async {
        calls++;
      },
      wire: wire,
      vault: FakeVault(),
      clock: () => now,
    );
    addTearDown(sync.dispose);
    await sync.configure(
      LinkConfig(
        partner: true,
        channel: Channel.webdav,
        endpoint: 'https://example.invalid/',
        code: key,
      ),
    );
    sync.foreground(true);
    final pending = sync.run();
    await started.future;
    await sync.configure(null);
    reply.complete(encrypted);
    await pending;
    expect(calls, 0);
  });
  test(
    'Reject plaintext, wrong key, oversized payload and future timestamps',
    () async {
      final j = Journal()..partner = true;
      final code = await newCode();
      final raw = Snapshot.make(Rhythm([iso(now)], civil(now)), null, {
        'phase',
      }, now);
      final server = Loopback()..path = '/snapshot.enc.json';
      int applied = 0;
      final sync = PairSync(
        () => j,
        (_) async {
          applied++;
        },
        wire: server.adapter(),
        vault: FakeVault(),
        clock: () => now,
      );
      addTearDown(sync.dispose);
      await sync.configure(
        LinkConfig(
          partner: true,
          channel: Channel.webdav,
          endpoint: 'https://example.invalid/',
          code: code,
        ),
      );
      sync.foreground(true);
      for (final data in [
        raw,
        await protect(raw, await newCode()),
        'x' * 16385,
        await protect(raw.replaceFirst('2026', '2027'), code),
      ]) {
        server.body = data;
        await sync.run();
        expect(sync.last, isNull);
        expect(applied, 0);
      }
    },
  );
  test('WebDAV error does not trigger relay fallback', () async {
    final j = Journal()..partner = true;
    final hosts = <String>[];
    final sync = PairSync(
      () => j,
      (_) async {},
      vault: FakeVault(),
      wire: Wire(
        factory: () => MockClient((req) async {
          hosts.add(req.url.host);
          return http.Response('', 403);
        }),
      ),
    );
    addTearDown(sync.dispose);
    await sync.configure(
      LinkConfig(
        partner: true,
        channel: Channel.webdav,
        endpoint: 'https://example.invalid/',
        code: await newCode(),
      ),
    );
    sync.foreground(true);
    await sync.run();
    expect(hosts, ['example.invalid']);
    expect(sync.message, hints[LinkProblem.denied]);
  });
  testWidgets('Owner setup requires both field choice and consent', (
    tester,
  ) async {
    final j = Journal()..partner = false;
    final sync = PairSync(() => j, (_) async {}, vault: FakeVault());
    addTearDown(sync.dispose);
    tester.view.physicalSize = const Size(400, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(home: ConnectionPage(sync, false)));
    await tester.scrollUntilVisible(
      find.text('Создать связь и показать QR'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.ensureVisible(find.text('Фаза цикла'));
    await tester.tap(find.text('Фаза цикла'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Создать связь и показать QR'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.ensureVisible(find.text('Разрешаю автоматическую отправку'));
    await tester.tap(find.text('Разрешаю автоматическую отправку'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
    expect(sync.connected, false);
  });
}
