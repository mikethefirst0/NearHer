import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nearher/updater.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object?> release(String tag, List<Map<String, Object?>> assets) => {
  'tag_name': tag,
  'body': 'notes',
  'assets': assets,
};

Map<String, Object?> asset(String name, [int size = 10]) => {
  'name': name,
  'size': size,
  'browser_download_url': 'https://github.com/x/$name',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('versions', () {
    test('parse tags and pubspec forms', () {
      expect(parseVersion('v1.2.3'), [1, 2, 3]);
      expect(parseVersion('1.1.1+3'), [1, 1, 1]);
      expect(parseVersion('2.0.0-beta'), [2, 0, 0]);
      expect(parseVersion('latest'), isNull);
      expect(parseVersion(null), isNull);
    });
    test('compare numerically, not lexically', () {
      expect(isNewer('v1.1.10', '1.1.9'), isTrue);
      expect(isNewer('v1.2.0', '1.1.9'), isTrue);
      expect(isNewer('v2.0.0', '1.9.9'), isTrue);
      expect(isNewer('v1.1.1', '1.1.1'), isFalse);
      expect(isNewer('v1.1.0', '1.1.1'), isFalse);
      expect(isNewer('v1.1.2', null), isFalse);
    });
  });

  group('release parsing', () {
    test('prefers arm64 APK', () {
      final r = parseRelease(
        release('v1.2.0', [
          asset('NearHer-universal.apk'),
          asset('NearHer-1.2.0-arm64.apk', 2048),
        ]),
      )!;
      expect(r.version, '1.2.0');
      expect(r.apkUrl, endsWith('arm64.apk'));
      expect(r.size, 2048);
    });
    test('falls back to universal APK, ignores other ABIs', () {
      final r = parseRelease(
        release('v1.2.0', [asset('app-armeabi-v7a.apk'), asset('app.apk')]),
      )!;
      expect(r.apkUrl, endsWith('/app.apk'));
      expect(
        parseRelease(release('v1.2.0', [asset('app-x86_64.apk')])),
        isNull,
      );
    });
    test('rejects drafts, prereleases, bad tags and missing APK', () {
      expect(
        parseRelease({
          ...release('v1.2.0', [asset('a.apk')]),
          'draft': true,
        }),
        isNull,
      );
      expect(
        parseRelease({
          ...release('v1.2.0', [asset('a.apk')]),
          'prerelease': true,
        }),
        isNull,
      );
      expect(parseRelease(release('nightly', [asset('a.apk')])), isNull);
      expect(parseRelease(release('v1.2.0', [asset('a.zip')])), isNull);
    });
    test('rejects non-https download urls', () {
      expect(
        parseRelease(
          release('v1.2.0', [
            {'name': 'a.apk', 'browser_download_url': 'http://x/a.apk'},
          ]),
        ),
        isNull,
      );
    });
  });

  group('Updater', () {
    late Directory tmp;
    String? version;
    String? dir;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      tmp = Directory.systemTemp.createTempSync('upd');
      version = '1.1.1';
      dir = tmp.path;
      final m =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      m.setMockMethodCallHandler(
        const MethodChannel('nearher/about'),
        (_) async => version,
      );
      m.setMockMethodCallHandler(const MethodChannel('nearher/update'), (
        c,
      ) async {
        if (c.method == 'dir') return dir;
        if (c.method == 'install') return 'started';
        return null;
      });
    });
    tearDown(() => tmp.deleteSync(recursive: true));

    MockClient api(String tag, {int? status, List<int>? bytes, int size = 4}) =>
        MockClient((req) async {
          if (req.url.host == 'api.github.com') {
            expect(req.url.path, '/repos/$updateRepo/releases/latest');
            return http.Response(
              jsonEncode(release(tag, [asset('NearHer-arm64.apk', size)])),
              status ?? 200,
            );
          }
          return http.Response.bytes(bytes ?? [1, 2, 3, 4], 200);
        });

    test('finds newer release', () async {
      final r = await Updater(client: api('v1.2.0')).check();
      expect(r?.version, '1.2.0');
    });
    test('no update when same version or no releases', () async {
      expect(await Updater(client: api('v1.1.1')).check(), isNull);
      expect(await Updater(client: api('v1.2.0', status: 404)).check(), isNull);
    });
    test('unsupported platform skips network', () async {
      dir = null;
      final client = MockClient((_) async => fail('no request expected'));
      expect(await Updater(client: client).check(), isNull);
    });
    test('server error throws for manual check', () async {
      expect(
        Updater(client: api('v1.2.0', status: 500)).check(),
        throwsA(isA<HttpException>()),
      );
    });
    test('quiet check runs once a day and honours skip', () async {
      final u = Updater(client: api('v1.2.0'));
      expect((await u.check(quiet: true))?.version, '1.2.0');
      expect(await u.check(quiet: true), isNull, reason: 'throttled');
      SharedPreferences.setMockInitialValues({});
      await u.skip('1.2.0');
      expect(await u.check(quiet: true), isNull, reason: 'skipped');
      expect(
        (await u.check())?.version,
        '1.2.0',
        reason: 'manual ignores skip',
      );
    });
    test('downloads with progress and installs', () async {
      final u = Updater(client: api('v1.2.0'));
      final r = (await u.check())!;
      final steps = <double?>[];
      final file = await u.download(r, steps.add);
      expect(file.path, endsWith('nearher-1.2.0.apk'));
      expect(file.readAsBytesSync(), [1, 2, 3, 4]);
      expect(steps.last, 1.0);
      expect(await u.install(file), 'started');
    });
    test('incomplete download is discarded', () async {
      final u = Updater(client: api('v1.2.0', size: 99, bytes: [1, 2]));
      final r = (await u.check())!;
      await expectLater(
        u.download(r, (_) {}),
        throwsA(isA<FileSystemException>()),
      );
      expect(tmp.listSync(), isEmpty);
    });
  });
}
