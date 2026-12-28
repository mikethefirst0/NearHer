import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/widgets.dart' as fw;
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:nearher/app_pin.dart';
import 'package:nearher/app_pin_ui.dart';
import 'package:nearher/backup.dart';
import 'package:nearher/delight.dart';
import 'package:nearher/guard.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart';
import 'package:nearher/preferences.dart';
import 'package:nearher/style.dart';
import 'package:nearher/sync.dart';

const _prefix = 'nh-backup-1:';
final _aes = AesGcm.with256bits();
final _aad = utf8.encode('nearher-preview:backup:v1');

Future<String> _rawSeal(Map<String, dynamic> data, String code) async {
  final key = SecretKey(base64Url.decode(code.substring(_prefix.length)));
  final box = await _aes.encrypt(
    utf8.encode(jsonEncode(data)),
    secretKey: key,
    aad: _aad,
  );
  return jsonEncode({
    'nearherBackup': 1,
    'box': base64Url.encode(box.concatenation()),
  });
}

Future<Map<String, dynamic>> _rawOpen(String sealed, String code) async {
  final data = jsonDecode(sealed) as Map<String, dynamic>;
  final box = SecretBox.fromConcatenation(
    base64Url.decode(data['box'] as String),
    nonceLength: 12,
    macLength: 16,
  );
  final key = SecretKey(base64Url.decode(code.substring(_prefix.length)));
  final clear = await _aes.decrypt(box, secretKey: key, aad: _aad);
  return jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
}

class _FakeStore implements PinStore {
  _FakeStore([this.pin]);
  String? pin;
  @override
  Future<bool> hasPin() async => pin != null;
  @override
  Future<void> save(String value) async => pin = value;
  @override
  Future<bool> verify(String value) async => pin != null && pin == value;
  @override
  Future<void> clear() async => pin = null;
}

class _FailingStore extends MemoryPinStore {
  @override
  Future<void> save(String pin) async => throw StateError('disk');
}

class _FlakyLoadStore extends MemoryPinStore {
  int failuresLeft = 1;
  @override
  Future<bool> hasPin() async {
    if (failuresLeft > 0) {
      failuresLeft--;
      throw StateError('storage');
    }
    return super.hasPin();
  }
}

class _FailOnceSaveStore extends MemoryPinStore {
  bool failNextSave = false;
  @override
  Future<void> save(String pin) async {
    if (failNextSave) {
      failNextSave = false;
      throw StateError('disk');
    }
    return super.save(pin);
  }
}

class _FailOnceClearStore extends MemoryPinStore {
  bool failNextClear = false;
  @override
  Future<void> clear() async {
    if (failNextClear) {
      failNextClear = false;
      throw StateError('disk');
    }
    return super.clear();
  }
}

class _ThrowingVerifyStore extends _FakeStore {
  _ThrowingVerifyStore(super.pin);
  @override
  Future<bool> verify(String value) async => throw StateError('storage');
}

class _ThrowingHasPinStore extends _FakeStore {
  _ThrowingHasPinStore() : super('2468');
  @override
  Future<bool> hasPin() async => throw StateError('storage');
}

class _SlowVerifyStore extends _FakeStore {
  _SlowVerifyStore() : super('2468');
  final gate = Completer<bool>();
  @override
  Future<bool> verify(String value) => gate.future;
}

class _PendingLoadStore extends _FakeStore {
  _PendingLoadStore() : super('1234');
  final gate = Completer<bool>();
  @override
  Future<bool> hasPin() => gate.future;
}

class _MemoryStoragePlatform extends FlutterSecureStoragePlatform {
  final Map<String, String> data = {};

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) async => data.containsKey(key);

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async {
    data.remove(key);
  }

  @override
  Future<void> deleteAll({required Map<String, String> options}) async =>
      data.clear();

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async => data[key];

  @override
  Future<Map<String, String>> readAll({
    required Map<String, String> options,
  }) async => Map.of(data);

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async {
    data[key] = value;
  }
}

Widget _gate(
  PinStore store, {
  Future<bool> Function()? verify,
  Future<void> Function()? onPinReset,
  ValueChanged<bool>? onActive,
  bool deviceEnabled = false,
  DateTime Function()? clock,
}) => MaterialApp(
  theme: palette(false, Journal.themes.first, false),
  home: PrivacyGate(
    enabled: true,
    pinEnabled: true,
    pinStore: store,
    deviceEnabled: deviceEnabled,
    verify: verify ?? () async => true,
    onPinReset: onPinReset,
    onActive: onActive,
    pinClock: clock,
    child: const Scaffold(body: Center(child: Text('Private content'))),
  ),
);

void _background(WidgetTester t) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    t.binding.handleAppLifecycleStateChanged(state);
  }
}

void _foreground(WidgetTester t) {
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    t.binding.handleAppLifecycleStateChanged(state);
  }
}

Widget _pinSettings(
  Journal j,
  PinStore store, {
  ValueChanged<VoidCallback>? change,
}) => MaterialApp(
  theme: palette(false, Journal.themes.first, false),
  home: PinSettingsPage(j, change ?? (a) => a(), store: store),
);

Future<void> _tapKey(WidgetTester t, String key) async {
  final target = find.byKey(ValueKey(key));
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target);
  await t.pumpAndSettle();
}

void _expectNoCyrillic(WidgetTester t) {
  for (final w in t.widgetList<fw.Text>(find.byType(fw.Text))) {
    final s = w.data ?? w.textSpan?.toPlainText() ?? '';
    expect(RegExp('[А-Яа-яЁё]').hasMatch(s), isFalse, reason: s);
  }
}

void _compact(WidgetTester t) {
  t.view.physicalSize = const Size(320, 640);
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

void _expectTarget(WidgetTester t, Finder finder, String name) {
  expect(finder, findsOneWidget, reason: name);
  final size = t.getSize(finder);
  expect(size.width, greaterThanOrEqualTo(48), reason: '$name width');
  expect(size.height, greaterThanOrEqualTo(48), reason: '$name height');
}

void main() {
  tearDown(() {
    english = false;
    refreshLanguage();
  });

  group('PIN model', () {
    test('format accepts only 4 to 8 digits', () {
      expect(isValidPin('1234'), isTrue);
      expect(isValidPin('12345678'), isTrue);
      for (final bad in ['123', '123456789', '12ab', '12 34', '', '']) {
        expect(isValidPin(bad), isFalse, reason: bad);
      }
    });

    test(
      'hash is deterministic per salt and depends on salt and PIN',
      () async {
        final salt = newPinSalt();
        final otherSalt = newPinSalt();
        expect(salt, isNot(otherSalt));
        final first = await hashPin('1234', salt);
        expect(await hashPin('1234', salt), first);
        expect(await hashPin('1235', salt), isNot(first));
        expect(await hashPin('1234', otherSalt), isNot(first));
        expect(first.startsWith('1234'), isFalse);
      },
    );

    test('constant time comparison handles equal, different and lengths', () {
      expect(constantTimeEquals('abc', 'abc'), isTrue);
      expect(constantTimeEquals('', ''), isTrue);
      expect(constantTimeEquals('abc', 'abd'), isFalse);
      expect(constantTimeEquals('abc', 'abcd'), isFalse);
      expect(constantTimeEquals('abcd', 'abc'), isFalse);
    });

    test('throttle cools down after five failures and resets after wait', () {
      var now = DateTime.utc(2026, 12, 28, 12);
      final throttle = PinThrottle(clock: () => now);
      for (var i = 0; i < 4; i++) {
        expect(throttle.fail(), isNull);
      }
      expect(throttle.failures, 4);
      expect(throttle.wait, isNull);
      expect(throttle.fail(), const Duration(seconds: 30));
      expect(throttle.failures, 0);
      expect(throttle.wait, const Duration(seconds: 30));
      expect(throttle.fail(), const Duration(seconds: 30));
      now = now.add(const Duration(seconds: 10));
      expect(throttle.wait, const Duration(seconds: 20));
      expect(throttle.fail(), const Duration(seconds: 20));
      now = now.add(const Duration(seconds: 20));
      expect(throttle.wait, isNull);
      expect(throttle.failures, 0);
      expect(throttle.fail(), isNull);

      throttle.reset();
      expect(throttle.failures, 0);
      expect(throttle.wait, isNull);
    });

    test('memory store saves, verifies, clears and rejects bad PIN', () async {
      final store = MemoryPinStore();
      expect(await store.hasPin(), isFalse);
      expect(await store.verify('1234'), isFalse);
      await expectLater(store.save('12ab'), throwsArgumentError);
      expect(await store.hasPin(), isFalse);
      await store.save('1234');
      expect(await store.hasPin(), isTrue);
      expect(await store.verify('1234'), isTrue);
      expect(await store.verify('1235'), isFalse);
      await store.clear();
      expect(await store.hasPin(), isFalse);
      expect(await store.verify('1234'), isFalse);
    });

    test('format allows leading zeros and rejects non-ASCII digits', () {
      expect(isValidPin('0000'), isTrue);
      expect(isValidPin('01234567'), isTrue);
      for (final bad in ['１２３４', '١٢٣٤', '12_34', '-123']) {
        expect(isValidPin(bad), isFalse, reason: bad);
      }
    });

    test('salt is 16 random bytes in unpadded base64url', () {
      final salts = List.generate(8, (_) => newPinSalt());
      for (final salt in salts) {
        expect(salt, matches(RegExp(r'^[A-Za-z0-9_-]{22}$')));
        expect(
          base64Url.decode(base64Url.normalize(salt)).length,
          16,
          reason: salt,
        );
      }
      expect(salts.toSet().length, salts.length);
    });

    test(
      'hash matches the PBKDF2-HMAC-SHA256 vector for stored PINs',
      () async {
        const salt = 'bmVhcmhlci1waW4tc2FsdA';
        expect(
          utf8.decode(base64Url.decode(base64Url.normalize(salt))),
          'nearher-pin-salt',
        );
        final hash = await hashPin('1234', salt);
        expect(hash, 'KuPPnNmtXP5VEZ4zYd48CuokMyc7y4zF6N74tG1Ucwc');
        expect(hash.length, 43);
        expect(base64Url.decode(base64Url.normalize(hash)).length, 32);
        expect(pinKdfIterations, 20000);
      },
    );

    test('throttle honours custom limits and keeps the active window', () {
      var now = DateTime.utc(2026, 12, 28, 12);
      final throttle = PinThrottle(
        maxFailures: 2,
        cooldown: const Duration(seconds: 10),
        clock: () => now,
      );
      expect(throttle.wait, isNull);
      expect(throttle.fail(), isNull);
      expect(throttle.failures, 1);
      expect(throttle.fail(), const Duration(seconds: 10));
      now = now.add(const Duration(seconds: 4));
      expect(throttle.fail(), const Duration(seconds: 6));
      expect(throttle.failures, 0);
      now = now.add(const Duration(seconds: 5));
      expect(throttle.wait, const Duration(seconds: 1));
      now = now.add(const Duration(seconds: 1));
      expect(throttle.wait, isNull);
      expect(throttle.fail(), isNull);
      expect(throttle.failures, 1);
      expect(throttle.fail(), const Duration(seconds: 10));
      throttle.reset();
      expect(throttle.wait, isNull);
      expect(throttle.failures, 0);

      final single = PinThrottle(
        maxFailures: 1,
        cooldown: const Duration(seconds: 5),
        clock: () => now,
      );
      expect(single.fail(), const Duration(seconds: 5));
      expect(single.wait, const Duration(seconds: 5));
    });

    test(
      'memory store replaces the PIN and rejects bad saves safely',
      () async {
        final store = MemoryPinStore();
        await store.save('1234');
        await expectLater(store.save('12'), throwsArgumentError);
        expect(await store.hasPin(), isTrue);
        expect(await store.verify('1234'), isTrue);
        await store.save('5678');
        expect(await store.verify('5678'), isTrue);
        expect(await store.verify('1234'), isFalse);
        await store.clear();
        await store.clear();
        expect(await store.hasPin(), isFalse);
        expect(await store.verify('5678'), isFalse);
        expect(await store.verify('12'), isFalse);
      },
    );

    test('secure store keeps only hash and salt in platform storage', () async {
      final original = FlutterSecureStoragePlatform.instance;
      final platform = _MemoryStoragePlatform();
      FlutterSecureStoragePlatform.instance = platform;
      addTearDown(() => FlutterSecureStoragePlatform.instance = original);
      final store = SecurePinStore();
      expect(await store.hasPin(), isFalse);
      expect(await store.verify('1234'), isFalse);
      await expectLater(store.save('12ab'), throwsArgumentError);
      expect(platform.data, isEmpty);

      await store.save('1234');
      expect(await store.hasPin(), isTrue);
      expect(platform.data.keys.toSet(), {
        SecurePinStore.hashKey,
        SecurePinStore.saltKey,
      });
      expect(platform.data.values.any((v) => v.contains('1234')), isFalse);
      final salt = platform.data[SecurePinStore.saltKey]!;
      expect(base64Url.decode(base64Url.normalize(salt)).length, 16);
      expect(await store.verify('1234'), isTrue);
      expect(await store.verify('1235'), isFalse);
      expect(await store.verify('12'), isFalse);

      platform.data.remove(SecurePinStore.saltKey);
      expect(await store.hasPin(), isFalse);
      expect(await store.verify('1234'), isFalse);

      await store.save('5678');
      platform.data[SecurePinStore.saltKey] = '!!!';
      expect(await store.hasPin(), isTrue);
      expect(await store.verify('5678'), isFalse);

      await store.save('2468');
      expect(await store.verify('2468'), isTrue);
      expect(await store.verify('5678'), isFalse);
      await store.clear();
      expect(platform.data, isEmpty);
      expect(await store.hasPin(), isFalse);
      expect(await store.verify('2468'), isFalse);
    });
  });

  group('PIN persistence and backup', () {
    test('journal reads appPin strictly and leniently', () {
      expect(Journal().appPin, isFalse);
      final j = Journal()
        ..partner = false
        ..appPin = true;
      expect(Journal.read(jsonEncode(j.json())).appPin, isTrue);
      final bad = jsonEncode(j.json()..['appPin'] = 'yes');
      expect(() => Journal.read(bad), throwsFormatException);
      expect(Journal.read(bad, lenient: true).appPin, isFalse);
    });

    test('backup excludes appPin and rejects it inside a backup', () async {
      final code = await backupCode();
      final j = Journal()
        ..partner = false
        ..appPin = true;
      final sealed = await sealJournal(j, code);
      final payload = await _rawOpen(sealed, code);
      expect(payload.containsKey('appPin'), isFalse);
      final restored = await unsealJournal(sealed, code);
      expect(restored.appPin, isFalse);

      final forged = await _rawSeal(j.json()..['appPin'] = true, code);
      await expectLater(unsealJournal(forged, code), throwsFormatException);
    });
  });

  group('PrivacyGate PIN', () {
    testWidgets('locks at launch, reports errors, unlocks and relocks', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final store = _FakeStore('2468');
      var activeCalls = 0;
      await t.pumpWidget(
        _gate(store, onActive: (v) => v ? activeCalls++ : null),
      );
      await t.pumpAndSettle();
      expect(find.text('Private content'), findsNothing);
      expect(find.byKey(const ValueKey('pin-input')), findsOneWidget);

      await t.enterText(find.byKey(const ValueKey('pin-input')), '12');
      await _tapKey(t, 'pin-unlock');
      expect(find.text('Введите PIN-код из 4–8 цифр.'), findsOneWidget);
      expect(find.text('Private content'), findsNothing);

      await t.enterText(find.byKey(const ValueKey('pin-input')), '0000');
      await _tapKey(t, 'pin-unlock');
      expect(find.text('Неверный PIN-код.'), findsOneWidget);
      expect(find.text('Private content'), findsNothing);

      await t.enterText(find.byKey(const ValueKey('pin-input')), '2468');
      await _tapKey(t, 'pin-unlock');
      expect(find.text('Private content'), findsOneWidget);
      expect(activeCalls, 1);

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
      await t.pumpAndSettle();
      expect(find.text('Private content'), findsNothing);
      expect(find.byKey(const ValueKey('pin-input')), findsOneWidget);
    });

    testWidgets('five wrong attempts start cooldown and disable entry', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(_gate(_FakeStore('2468')));
      await t.pumpAndSettle();
      for (var i = 0; i < 4; i++) {
        await t.enterText(find.byKey(const ValueKey('pin-input')), '0000');
        await _tapKey(t, 'pin-unlock');
        expect(find.text('Неверный PIN-код.'), findsOneWidget);
      }
      await t.enterText(find.byKey(const ValueKey('pin-input')), '0000');
      await _tapKey(t, 'pin-unlock');
      expect(find.textContaining('Слишком много попыток.'), findsOneWidget);
      expect(
        t.widget<TextField>(find.byKey(const ValueKey('pin-input'))).enabled,
        isFalse,
      );
      expect(
        t
            .widget<FilledButton>(find.byKey(const ValueKey('pin-unlock')))
            .onPressed,
        isNull,
      );
      await t.pumpWidget(const SizedBox());
      await t.pump();
    });

    testWidgets('forgot PIN confirms identity, clears store and unlocks', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final store = _FakeStore('2468');
      var resets = 0, activeCalls = 0;
      await t.pumpWidget(
        _gate(
          store,
          verify: () async => true,
          onPinReset: () async => resets++,
          onActive: (v) => v ? activeCalls++ : null,
        ),
      );
      await t.pumpAndSettle();
      await _tapKey(t, 'pin-forgot');
      expect(resets, 1);
      expect(await store.hasPin(), isFalse);
      expect(find.text('Private content'), findsOneWidget);
      expect(activeCalls, 1);
    });

    testWidgets('failed forgot PIN keeps lock and shows error', (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final store = _FakeStore('2468');
      var resets = 0;
      await t.pumpWidget(
        _gate(
          store,
          verify: () async => false,
          onPinReset: () async => resets++,
        ),
      );
      await t.pumpAndSettle();
      await _tapKey(t, 'pin-forgot');
      expect(resets, 0);
      expect(await store.hasPin(), isTrue);
      expect(find.text('Private content'), findsNothing);
      expect(
        find.text('Не удалось подтвердить вход. Повторите попытку.'),
        findsOneWidget,
      );
    });

    testWidgets('English PIN screen and cooldown text have no Cyrillic', (
      t,
    ) async {
      english = true;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(_gate(_FakeStore('2468')));
      await t.pumpAndSettle();
      expect(find.text('Enter PIN'), findsOneWidget);
      expect(find.text('Unlock'), findsOneWidget);
      expect(find.text('Forgot PIN?'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('pin-input')), '0000');
      await _tapKey(t, 'pin-unlock');
      expect(find.text('Incorrect PIN.'), findsOneWidget);
      _expectNoCyrillic(t);
      expect(
        tr('Слишком много попыток. Повторите через 12 с.'),
        'Too many attempts. Try again in 12 s.',
      );
    });

    testWidgets('compact 200% PIN lock has no overflow and large targets', (
      t,
    ) async {
      _compact(t);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(_gate(_FakeStore('2468')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      _expectTarget(t, find.byKey(const ValueKey('pin-unlock')), 'unlock');
      _expectTarget(t, find.byKey(const ValueKey('pin-forgot')), 'forgot');
      _expectTarget(t, find.byKey(const ValueKey('pin-input')), 'input');
    });

    testWidgets('relock during cooldown keeps counting down and re-enables', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      var now = DateTime.utc(2026, 12, 28, 12);
      await t.pumpWidget(_gate(_FakeStore('2468'), clock: () => now));
      await t.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await t.enterText(find.byKey(const ValueKey('pin-input')), '0000');
        await _tapKey(t, 'pin-unlock');
      }
      expect(
        find.text('Слишком много попыток. Повторите через 30 с.'),
        findsOneWidget,
      );
      _background(t);
      _foreground(t);
      await t.pump();
      expect(find.byKey(const ValueKey('pin-input')), findsOneWidget);
      expect(
        find.text('Слишком много попыток. Повторите через 30 с.'),
        findsOneWidget,
      );
      expect(
        t.widget<TextField>(find.byKey(const ValueKey('pin-input'))).enabled,
        isFalse,
      );
      now = now.add(const Duration(seconds: 11));
      await t.pump(const Duration(seconds: 1));
      expect(
        find.text('Слишком много попыток. Повторите через 19 с.'),
        findsOneWidget,
      );
      now = now.add(const Duration(seconds: 19));
      await t.pump(const Duration(seconds: 1));
      expect(find.textContaining('Слишком много попыток.'), findsNothing);
      expect(
        t.widget<TextField>(find.byKey(const ValueKey('pin-input'))).enabled,
        isTrue,
      );
      await t.enterText(find.byKey(const ValueKey('pin-input')), '2468');
      await _tapKey(t, 'pin-unlock');
      expect(find.text('Private content'), findsOneWidget);
    });

    testWidgets('wrong PIN clears the field so the next attempt starts fresh', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(_gate(_FakeStore('2468')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('pin-input')), '0000');
      await _tapKey(t, 'pin-unlock');
      expect(find.text('Неверный PIN-код.'), findsOneWidget);
      final field = t.widget<TextField>(
        find.byKey(const ValueKey('pin-input')),
      );
      expect(field.controller!.text, isEmpty);
      await t.enterText(find.byKey(const ValueKey('pin-input')), '2468');
      await _tapKey(t, 'pin-unlock');
      expect(find.text('Private content'), findsOneWidget);
    });

    testWidgets('invalid format does not consume PIN attempts', (t) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(_gate(_FakeStore('2468')));
      await t.pumpAndSettle();
      for (var i = 0; i < 5; i++) {
        await t.enterText(find.byKey(const ValueKey('pin-input')), '12');
        await _tapKey(t, 'pin-unlock');
        expect(find.text('Введите PIN-код из 4–8 цифр.'), findsOneWidget);
      }
      for (var i = 0; i < 4; i++) {
        await t.enterText(find.byKey(const ValueKey('pin-input')), '0000');
        await _tapKey(t, 'pin-unlock');
        expect(find.text('Неверный PIN-код.'), findsOneWidget);
      }
      await t.enterText(find.byKey(const ValueKey('pin-input')), '0000');
      await _tapKey(t, 'pin-unlock');
      expect(find.textContaining('Слишком много попыток.'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await t.pump();
    });

    testWidgets('empty or unreadable store unlocks without device lock', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(_gate(_FakeStore()));
      await t.pumpAndSettle();
      expect(find.text('Private content'), findsOneWidget);
      expect(find.byKey(const ValueKey('pin-input')), findsNothing);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_gate(_FakeStore(), deviceEnabled: true));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('pin-input')), findsNothing);
      expect(find.text('Private content'), findsNothing);
      await t.tap(find.text('Разблокировать'));
      await t.pumpAndSettle();
      expect(find.text('Private content'), findsOneWidget);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_gate(_ThrowingHasPinStore()));
      await t.pumpAndSettle();
      expect(find.text('Private content'), findsOneWidget);
      expect(find.byKey(const ValueKey('pin-input')), findsNothing);
    });

    testWidgets('store and device errors keep the lock with messages', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpWidget(_gate(_ThrowingVerifyStore('2468')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('pin-input')), '2468');
      await _tapKey(t, 'pin-unlock');
      expect(find.text('Неверный PIN-код.'), findsOneWidget);
      expect(find.text('Private content'), findsNothing);

      await t.pumpWidget(const SizedBox());
      final store = _FakeStore('2468');
      var resets = 0;
      await t.pumpWidget(
        _gate(
          store,
          verify: () async => throw StateError('device'),
          onPinReset: () async => resets++,
        ),
      );
      await t.pumpAndSettle();
      await _tapKey(t, 'pin-forgot');
      expect(resets, 0);
      expect(await store.hasPin(), isTrue);
      expect(find.text('Private content'), findsNothing);
      expect(
        find.text('Не удалось подтвердить вход. Повторите попытку.'),
        findsOneWidget,
      );
    });

    testWidgets('unlock result is ignored when the app was backgrounded', (
      t,
    ) async {
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      final store = _SlowVerifyStore();
      await t.pumpWidget(_gate(store));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('pin-input')), '2468');
      await t.tap(find.byKey(const ValueKey('pin-unlock')));
      await t.pump();
      expect(
        t
            .widget<FilledButton>(find.byKey(const ValueKey('pin-unlock')))
            .onPressed,
        isNull,
      );
      _background(t);
      _foreground(t);
      store.gate.complete(true);
      await t.pumpAndSettle();
      expect(find.text('Private content'), findsNothing);
      expect(find.byKey(const ValueKey('pin-input')), findsOneWidget);
    });

    testWidgets(
      'enabling PIN while unlocked locks with it on next background',
      (t) async {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        final store = MemoryPinStore();
        await t.runAsync(() => store.save('2468'));
        final pinOn = ValueNotifier<bool>(false);
        addTearDown(pinOn.dispose);
        await t.pumpWidget(
          ValueListenableBuilder<bool>(
            valueListenable: pinOn,
            builder: (context, on, child) => MaterialApp(
              theme: palette(false, Journal.themes.first, false),
              home: PrivacyGate(
                enabled: on,
                pinEnabled: on,
                pinStore: store,
                deviceEnabled: false,
                verify: () async => true,
                child: const Scaffold(
                  body: Center(child: Text('Private content')),
                ),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Private content'), findsOneWidget);
        pinOn.value = true;
        await t.pumpAndSettle();
        expect(find.text('Private content'), findsOneWidget);
        expect(find.byKey(const ValueKey('pin-input')), findsNothing);
        _background(t);
        _foreground(t);
        await t.pumpAndSettle();
        expect(find.text('Private content'), findsNothing);
        expect(find.byKey(const ValueKey('pin-input')), findsOneWidget);
        await t.enterText(find.byKey(const ValueKey('pin-input')), '2468');
        await _tapKey(t, 'pin-unlock');
        expect(find.text('Private content'), findsOneWidget);
      },
    );
  });

  group('PIN settings page', () {
    testWidgets('creates PIN with validation and enables the journal flag', (
      t,
    ) async {
      final j = Journal()..partner = false;
      final store = MemoryPinStore();
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('pin-new')), findsOneWidget);

      await t.enterText(find.byKey(const ValueKey('pin-new')), '12');
      await t.enterText(find.byKey(const ValueKey('pin-repeat')), '12');
      await _tapKey(t, 'pin-save');
      expect(find.text('PIN-код должен состоять из 4–8 цифр.'), findsOneWidget);
      expect(j.appPin, isFalse);

      await t.enterText(find.byKey(const ValueKey('pin-new')), '1234');
      await t.enterText(find.byKey(const ValueKey('pin-repeat')), '4321');
      await _tapKey(t, 'pin-save');
      expect(find.text('PIN-коды не совпадают.'), findsOneWidget);
      expect(await store.hasPin(), isFalse);

      await t.enterText(find.byKey(const ValueKey('pin-repeat')), '1234');
      await _tapKey(t, 'pin-save');
      expect(j.appPin, isTrue);
      expect(await store.hasPin(), isTrue);
      expect(await t.runAsync(() => store.verify('1234')), isTrue);
      expect(find.text('PIN-код включён'), findsWidgets);
      expect(find.byKey(const ValueKey('pin-current')), findsOneWidget);
    });

    testWidgets('save failure shows retryable error and stays on the form', (
      t,
    ) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(_pinSettings(j, _FailingStore()));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('pin-new')), '1234');
      await t.enterText(find.byKey(const ValueKey('pin-repeat')), '1234');
      await _tapKey(t, 'pin-save');
      expect(
        find.text('Не удалось сохранить PIN-код. Повторите попытку.'),
        findsOneWidget,
      );
      expect(j.appPin, isFalse);
      expect(
        t
            .widget<FilledButton>(find.byKey(const ValueKey('pin-save')))
            .onPressed,
        isNotNull,
      );
    });

    testWidgets('changes PIN and disables it with confirmation', (t) async {
      final j = Journal()
        ..partner = false
        ..appPin = true;
      final store = MemoryPinStore();
      await t.runAsync(() => store.save('1234'));
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();

      await t.enterText(find.byKey(const ValueKey('pin-current')), '0000');
      await t.enterText(find.byKey(const ValueKey('pin-new-change')), '5678');
      await t.enterText(
        find.byKey(const ValueKey('pin-repeat-change')),
        '5678',
      );
      await _tapKey(t, 'pin-change');
      expect(find.text('Неверный PIN-код.'), findsOneWidget);

      await t.enterText(find.byKey(const ValueKey('pin-current')), '1234');
      await _tapKey(t, 'pin-change');
      expect(find.text('PIN-код изменён'), findsOneWidget);
      expect(await t.runAsync(() => store.verify('5678')), isTrue);
      expect(await t.runAsync(() => store.verify('1234')), isFalse);

      await t.enterText(find.byKey(const ValueKey('pin-current')), '1234');
      await _tapKey(t, 'pin-disable');
      expect(find.text('Неверный PIN-код.'), findsOneWidget);

      await t.enterText(find.byKey(const ValueKey('pin-current')), '5678');
      await _tapKey(t, 'pin-disable');
      expect(find.text('Отключить PIN-код?'), findsOneWidget);
      await _tapKey(t, 'pin-disable-cancel');
      expect(await store.hasPin(), isTrue);
      expect(j.appPin, isTrue);

      await _tapKey(t, 'pin-disable');
      await _tapKey(t, 'pin-disable-confirm');
      expect(j.appPin, isFalse);
      expect(await store.hasPin(), isFalse);
      expect(find.text('PIN-код отключён'), findsOneWidget);
      expect(find.byKey(const ValueKey('pin-new')), findsOneWidget);
    });

    testWidgets('stale enabled flag clears when the store has no PIN', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..appPin = true;
      await t.pumpWidget(_pinSettings(j, MemoryPinStore()));
      await t.pumpAndSettle();
      expect(j.appPin, isFalse);
      expect(find.byKey(const ValueKey('pin-new')), findsOneWidget);
    });

    testWidgets('storage read failure shows retry and keeps the journal flag', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..appPin = true;
      final store = _FlakyLoadStore();
      await t.runAsync(() => store.save('1234'));
      await t.pumpWidget(_pinSettings(j, store, change: (a) => a()));
      await t.pumpAndSettle();
      expect(find.text('Не удалось проверить PIN-код'), findsOneWidget);
      expect(find.byKey(const ValueKey('pin-new')), findsNothing);
      expect(j.appPin, isTrue);
      _expectTarget(t, find.byKey(const ValueKey('pin-retry')), 'retry');
      await _tapKey(t, 'pin-retry');
      expect(find.byKey(const ValueKey('pin-current')), findsOneWidget);
      expect(j.appPin, isTrue);

      english = true;
      refreshLanguage();
      final other = Journal()
        ..partner = false
        ..appPin = true;
      final broken = _FlakyLoadStore();
      await t.runAsync(() => broken.save('1234'));
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(_pinSettings(other, broken, change: (a) => a()));
      await t.pumpAndSettle();
      expect(find.text('Could not check the PIN'), findsOneWidget);
      _expectNoCyrillic(t);
      expect(other.appPin, isTrue);
    });

    testWidgets('English settings create screen has no Cyrillic', (t) async {
      english = true;
      final j = Journal()..partner = false;
      final store = MemoryPinStore();
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      expect(find.text('Enable PIN'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('pin-new')), '1234');
      await t.enterText(find.byKey(const ValueKey('pin-repeat')), '1234');
      await _tapKey(t, 'pin-save');
      expect(find.text('PIN enabled'), findsWidgets);
      expect(j.appPin, isTrue);
      _expectNoCyrillic(t);
      await t.enterText(find.byKey(const ValueKey('pin-current')), '1234');
      await _tapKey(t, 'pin-disable');
      expect(find.text('Disable PIN?'), findsOneWidget);
      _expectNoCyrillic(t);
      await _tapKey(t, 'pin-disable-cancel');
    });

    testWidgets('compact 200% settings has no overflow and large targets', (
      t,
    ) async {
      _compact(t);
      final j = Journal()..partner = false;
      final store = MemoryPinStore();
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      _expectTarget(t, find.byKey(const ValueKey('pin-save')), 'save');
      await t.enterText(find.byKey(const ValueKey('pin-new')), '1234');
      await t.enterText(find.byKey(const ValueKey('pin-repeat')), '1234');
      await _tapKey(t, 'pin-save');
      expect(t.takeException(), isNull);
      _expectTarget(t, find.byKey(const ValueKey('pin-change')), 'change');
      _expectTarget(t, find.byKey(const ValueKey('pin-disable')), 'disable');
      _expectTarget(t, find.byKey(const ValueKey('pin-current')), 'current');
    });

    testWidgets('Settings search opens the PIN page', (t) async {
      t.view.physicalSize = const Size(360, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final j = Journal()..partner = false;
      final store = MemoryPinStore();
      final sync = PairSync(() => j, (_) async {});
      await t.pumpWidget(
        MaterialApp(
          theme: palette(false, Journal.themes.first, false),
          home: SettingsPage(
            j,
            (a) => a(),
            (_) {},
            sync,
            () {},
            pinStore: store,
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('settings-search')), 'пин');
      await t.pumpAndSettle();
      final tile = find.byKey(const ValueKey('open-pin'));
      expect(tile, findsOneWidget);
      expect(find.text('PIN-код приложения'), findsOneWidget);
      await t.ensureVisible(tile);
      await t.pumpAndSettle();
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.byType(PinSettingsPage), findsOneWidget);
      expect(find.byKey(const ValueKey('pin-new')), findsOneWidget);
    });

    testWidgets('fields accept digits only and cap the length', (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(_pinSettings(j, MemoryPinStore()));
      await t.pumpAndSettle();
      final field = find.byKey(const ValueKey('pin-new'));
      expect(t.widget<TextField>(field).obscureText, isTrue);
      await t.enterText(field, '12ab3 4x');
      await t.pump();
      expect(t.widget<TextField>(field).controller!.text, '1234');
      await t.enterText(field, '1234567890');
      await t.pump();
      expect(t.widget<TextField>(field).controller!.text, '12345678');
    });

    testWidgets('editing clears the previous error and notice', (t) async {
      final j = Journal()..partner = false;
      final store = MemoryPinStore();
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('pin-new')), '1234');
      await t.enterText(find.byKey(const ValueKey('pin-repeat')), '4321');
      await _tapKey(t, 'pin-save');
      expect(find.text('PIN-коды не совпадают.'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('pin-repeat')), '1234');
      await t.pump();
      expect(find.text('PIN-коды не совпадают.'), findsNothing);

      await _tapKey(t, 'pin-save');
      expect(find.text('PIN-код включён'), findsNWidgets(2));
      await t.enterText(find.byKey(const ValueKey('pin-current')), '12');
      await t.pump();
      expect(find.text('PIN-код включён'), findsOneWidget);
    });

    testWidgets('change validates current PIN and new PIN format', (t) async {
      final j = Journal()
        ..partner = false
        ..appPin = true;
      final store = MemoryPinStore();
      await t.runAsync(() => store.save('1234'));
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();

      await _tapKey(t, 'pin-change');
      expect(find.text('Введите текущий PIN-код.'), findsOneWidget);

      await t.enterText(find.byKey(const ValueKey('pin-current')), '1234');
      await t.enterText(find.byKey(const ValueKey('pin-new-change')), '12');
      await t.enterText(find.byKey(const ValueKey('pin-repeat-change')), '12');
      await _tapKey(t, 'pin-change');
      expect(find.text('PIN-код должен состоять из 4–8 цифр.'), findsOneWidget);

      await t.enterText(find.byKey(const ValueKey('pin-new-change')), '5678');
      await t.enterText(
        find.byKey(const ValueKey('pin-repeat-change')),
        '8765',
      );
      await _tapKey(t, 'pin-change');
      expect(find.text('PIN-коды не совпадают.'), findsOneWidget);
      expect(await t.runAsync(() => store.verify('1234')), isTrue);
      expect(await t.runAsync(() => store.verify('5678')), isFalse);
    });

    testWidgets('change save failure keeps the old PIN and allows retry', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..appPin = true;
      final store = _FailOnceSaveStore();
      await t.runAsync(() => store.save('1234'));
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      store.failNextSave = true;
      await t.enterText(find.byKey(const ValueKey('pin-current')), '1234');
      await t.enterText(find.byKey(const ValueKey('pin-new-change')), '5678');
      await t.enterText(
        find.byKey(const ValueKey('pin-repeat-change')),
        '5678',
      );
      await _tapKey(t, 'pin-change');
      expect(
        find.text('Не удалось сохранить PIN-код. Повторите попытку.'),
        findsOneWidget,
      );
      expect(await t.runAsync(() => store.verify('1234')), isTrue);
      expect(await t.runAsync(() => store.verify('5678')), isFalse);
      expect(
        t
            .widget<TextField>(find.byKey(const ValueKey('pin-new-change')))
            .controller!
            .text,
        '5678',
      );
      await _tapKey(t, 'pin-change');
      expect(find.text('PIN-код изменён'), findsOneWidget);
      expect(await t.runAsync(() => store.verify('5678')), isTrue);
      expect(await t.runAsync(() => store.verify('1234')), isFalse);
    });

    testWidgets('disable store failure keeps the PIN and allows retry', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..appPin = true;
      final store = _FailOnceClearStore();
      await t.runAsync(() => store.save('1234'));
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      store.failNextClear = true;
      await t.enterText(find.byKey(const ValueKey('pin-current')), '1234');
      await _tapKey(t, 'pin-disable');
      await _tapKey(t, 'pin-disable-confirm');
      expect(
        find.text('Не удалось отключить PIN-код. Повторите попытку.'),
        findsOneWidget,
      );
      expect(j.appPin, isTrue);
      expect(await store.hasPin(), isTrue);
      expect(find.byKey(const ValueKey('pin-current')), findsOneWidget);

      await _tapKey(t, 'pin-disable');
      await _tapKey(t, 'pin-disable-confirm');
      expect(find.text('PIN-код отключён'), findsOneWidget);
      expect(j.appPin, isFalse);
      expect(await store.hasPin(), isFalse);
      expect(find.byKey(const ValueKey('pin-new')), findsOneWidget);
    });

    testWidgets('verify errors show wrong PIN and keep the PIN enabled', (
      t,
    ) async {
      final j = Journal()
        ..partner = false
        ..appPin = true;
      final store = _ThrowingVerifyStore('1234');
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('pin-current')), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('pin-current')), '1234');
      await _tapKey(t, 'pin-disable');
      expect(find.text('Неверный PIN-код.'), findsOneWidget);
      expect(j.appPin, isTrue);
      expect(store.pin, '1234');
      expect(find.text('Отключить PIN-код?'), findsNothing);
    });

    testWidgets('store PIN turns the journal flag on after loading', (t) async {
      final j = Journal()..partner = false;
      final store = MemoryPinStore();
      await t.runAsync(() => store.save('1234'));
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      expect(j.appPin, isTrue);
      expect(find.byKey(const ValueKey('pin-current')), findsOneWidget);
      expect(find.byKey(const ValueKey('pin-new')), findsNothing);
    });

    testWidgets('loading indicator shows while the store is checked', (
      t,
    ) async {
      final j = Journal()..partner = false;
      final store = _PendingLoadStore();
      await t.pumpWidget(_pinSettings(j, store));
      await t.pump();
      expect(find.byType(Skeleton), findsOneWidget);
      expect(find.byKey(const ValueKey('pin-new')), findsNothing);
      store.gate.complete(false);
      await t.pumpAndSettle();
      expect(find.byType(Skeleton), findsNothing);
      expect(find.byKey(const ValueKey('pin-new')), findsOneWidget);
      expect(j.appPin, isFalse);
    });

    testWidgets('English change and disable errors have no Cyrillic', (
      t,
    ) async {
      english = true;
      final j = Journal()
        ..partner = false
        ..appPin = true;
      final store = _FailOnceClearStore();
      await t.runAsync(() => store.save('1234'));
      await t.pumpWidget(_pinSettings(j, store));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const ValueKey('pin-current')), '0000');
      await t.enterText(find.byKey(const ValueKey('pin-new-change')), '5678');
      await t.enterText(
        find.byKey(const ValueKey('pin-repeat-change')),
        '5678',
      );
      await _tapKey(t, 'pin-change');
      expect(find.text('Incorrect PIN.'), findsOneWidget);
      _expectNoCyrillic(t);

      await t.enterText(find.byKey(const ValueKey('pin-current')), '1234');
      await _tapKey(t, 'pin-change');
      expect(find.text('PIN changed'), findsOneWidget);
      _expectNoCyrillic(t);

      store.failNextClear = true;
      await t.enterText(find.byKey(const ValueKey('pin-current')), '5678');
      await _tapKey(t, 'pin-disable');
      await _tapKey(t, 'pin-disable-confirm');
      expect(
        find.text('Could not disable the PIN. Please try again.'),
        findsOneWidget,
      );
      _expectNoCyrillic(t);

      await _tapKey(t, 'pin-disable');
      await _tapKey(t, 'pin-disable-confirm');
      expect(find.text('PIN disabled'), findsOneWidget);
      _expectNoCyrillic(t);
      expect(j.appPin, isFalse);
    });
  });
}
