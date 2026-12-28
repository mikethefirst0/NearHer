import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart'
    show MethodChannel, MissingPluginException, PlatformException;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:shared_preferences/shared_preferences.dart';

import 'lang.dart';

/// GitHub repository that publishes signed release APKs.
const updateRepo = 'mikethefirst0/NearHer';

/// Parses `v1.2.3`, `1.2.3+4` or `1.2.3-beta` into comparable parts.
List<int>? parseVersion(String? raw) {
  if (raw == null) return null;
  final m = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)').firstMatch(raw.trim());
  if (m == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(m.group(i)!)];
}

/// True when [latest] is strictly newer than [current].
bool isNewer(String? latest, String? current) {
  final a = parseVersion(latest), b = parseVersion(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

class ReleaseInfo {
  const ReleaseInfo(this.version, this.apkUrl, this.size, this.notes);
  final String version;
  final String apkUrl;
  final int size;
  final String notes;
}

/// Picks the release APK: arm64 first, then any universal APK.
ReleaseInfo? parseRelease(Map<String, Object?> json) {
  if (json['draft'] == true || json['prerelease'] == true) return null;
  final tag = json['tag_name'];
  if (tag is! String || parseVersion(tag) == null) return null;
  final assets = (json['assets'] as List?) ?? const [];
  Map? pick;
  for (final a in assets.whereType<Map>()) {
    final name = '${a['name']}'.toLowerCase();
    if (!name.endsWith('.apk')) continue;
    if (name.contains('arm64')) {
      pick = a;
      break;
    }
    if (!name.contains('armeabi') && !name.contains('x86')) pick ??= a;
  }
  final url = pick?['browser_download_url'];
  if (url is! String || !url.startsWith('https://')) return null;
  return ReleaseInfo(
    tag.replaceFirst(RegExp('^v'), ''),
    url,
    (pick!['size'] as num?)?.toInt() ?? 0,
    '${json['body'] ?? ''}'.trim(),
  );
}

class Updater {
  Updater({http.Client? client}) : client = client ?? http.Client();
  final http.Client client;
  static const channel = MethodChannel('nearher/update');
  static const _lastCheck = 'update.lastCheck';
  static const _skipped = 'update.skipped';

  Future<String?> currentVersion() async {
    try {
      return await const MethodChannel('nearher/about')
          .invokeMethod<String>('version');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Null when the platform cannot self-update (web, desktop, preview build).
  Future<String?> downloadDir() async {
    try {
      return await channel.invokeMethod<String>('dir');
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Future<ReleaseInfo?> latest() async {
    final r = await client
        .get(
          Uri.https('api.github.com', '/repos/$updateRepo/releases/latest'),
          headers: {'Accept': 'application/vnd.github+json'},
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw HttpException('HTTP ${r.statusCode}');
    return parseRelease(jsonDecode(r.body) as Map<String, Object?>);
  }

  /// Newer release or null. [quiet] limits checks to once a day and
  /// respects a version the user chose to skip.
  Future<ReleaseInfo?> check({bool quiet = false}) async {
    if (await downloadDir() == null) return null;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (quiet) {
      final last = prefs.getInt(_lastCheck) ?? 0;
      if (now - last < const Duration(hours: 24).inMilliseconds) return null;
    }
    final release = await latest();
    await prefs.setInt(_lastCheck, now);
    if (release == null || !isNewer(release.version, await currentVersion())) {
      return null;
    }
    if (quiet && prefs.getString(_skipped) == release.version) return null;
    return release;
  }

  Future<void> skip(String version) async =>
      (await SharedPreferences.getInstance()).setString(_skipped, version);

  /// Downloads the APK, reporting progress 0..1 (or null when unknown).
  Future<File> download(ReleaseInfo r, void Function(double?) progress) async {
    final dir = await downloadDir();
    if (dir == null) throw const FileSystemException('No update directory');
    final file = File('$dir/nearher-${r.version}.apk');
    final part = File('${file.path}.part');
    final res = await client.send(http.Request('GET', Uri.parse(r.apkUrl)));
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final total = res.contentLength ?? r.size;
    final sink = part.openWrite();
    var got = 0;
    try {
      await for (final chunk in res.stream.timeout(
        const Duration(seconds: 30),
      )) {
        sink.add(chunk);
        got += chunk.length;
        progress(total > 0 ? got / total : null);
      }
    } finally {
      await sink.close();
    }
    if ((total > 0 && got != total) || (r.size > 0 && got != r.size)) {
      await part.delete();
      throw const FileSystemException('Incomplete download');
    }
    return part.rename(file.path);
  }

  /// 'started', or 'permission' when the user must allow installs first.
  Future<String?> install(File apk) =>
      channel.invokeMethod<String>('install', apk.path);
}

/// Bottom sheet that downloads and installs [release].
Future<void> showUpdateSheet(
  BuildContext context,
  ReleaseInfo release, {
  Updater? updater,
}) {
  final u = updater ?? Updater();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _UpdateSheet(release, u),
  );
}

class _UpdateSheet extends StatefulWidget {
  const _UpdateSheet(this.release, this.updater);
  final ReleaseInfo release;
  final Updater updater;
  @override
  State<_UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<_UpdateSheet> {
  bool busy = false;
  double? progress;
  String? error;
  String? info;

  Future<void> run() async {
    setState(() {
      busy = true;
      error = null;
      info = null;
      progress = null;
    });
    try {
      final apk = await widget.updater.download(widget.release, (p) {
        if (mounted) setState(() => progress = p);
      });
      final result = await widget.updater.install(apk);
      if (!mounted) return;
      setState(() {
        busy = false;
        info = result == 'permission'
            ? 'Разрешите установку из этого приложения и нажмите «Обновить» ещё раз.'
            : 'Подтвердите установку в системном окне. Данные сохранятся.';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Не удалось загрузить обновление. Проверьте интернет и попробуйте снова.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.release;
    final theme = Theme.of(context);
    final mb = r.size > 0
        ? ' · ${comma((r.size / 1048576).toStringAsFixed(1))} ${tr('МБ')}'
        : '';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                '${tr('Доступна версия')} ${r.version}',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Plain('GitHub$mb', style: theme.textTheme.bodySmall),
              if (r.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Plain(r.notes),
              ],
              const SizedBox(height: 16),
              if (busy) ...[
                LinearProgressIndicator(
                  key: const ValueKey('update-progress'),
                  value: progress,
                ),
                const SizedBox(height: 8),
                Text(
                  progress == null
                      ? tr('Загрузка…')
                      : '${tr('Загрузка…')} ${(progress! * 100).round()}%',
                ),
              ],
              if (error != null)
                Text(error!, style: TextStyle(color: theme.colorScheme.error)),
              if (info != null) Text(info!),
              const SizedBox(height: 16),
              FilledButton(
                key: const ValueKey('update-install'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: busy ? null : run,
                child: Text(error == null ? 'Обновить' : 'Повторить'),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const ValueKey('update-skip'),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: busy
                    ? null
                    : () {
                        unawaited(widget.updater.skip(r.version));
                        Navigator.pop(context);
                      },
                child: const Text('Пропустить эту версию'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Settings entry: manual check with inline status.
class UpdateTile extends StatefulWidget {
  const UpdateTile({super.key, this.updater});
  final Updater? updater;
  @override
  State<UpdateTile> createState() => _UpdateTileState();
}

class _UpdateTileState extends State<UpdateTile> {
  late final Updater u = widget.updater ?? Updater();
  bool checking = false;
  String status = 'Загружает последний релиз с GitHub';

  Future<void> check() async {
    setState(() {
      checking = true;
      status = 'Проверка…';
    });
    try {
      final r = await u.check();
      if (!mounted) return;
      setState(() {
        checking = false;
        status = r == null
            ? 'Установлена последняя версия'
            : 'Доступна новая версия';
      });
      if (r != null) await showUpdateSheet(context, r, updater: u);
    } catch (_) {
      if (mounted) {
        setState(() {
          checking = false;
          status = 'Не удалось проверить. Проверьте интернет.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListTile(
    key: const ValueKey('check-update'),
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.system_update_outlined),
    title: const Text('Проверить обновления'),
    subtitle: Text(status),
    trailing: checking
        ? const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.chevron_right),
    onTap: checking ? null : check,
  );
}

/// Quiet daily check on launch; offers the update via a snackbar.
Future<void> offerUpdate(
  GlobalKey<ScaffoldMessengerState> messenger,
  BuildContext? Function() context,
) async {
  final u = Updater();
  ReleaseInfo? r;
  try {
    r = await u.check(quiet: true);
  } catch (_) {
    return;
  }
  if (r == null) return;
  final release = r;
  messenger.currentState?.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 10),
      content: Plain('${tr('Доступна версия')} ${release.version}'),
      action: SnackBarAction(
        label: tr('Обновить'),
        onPressed: () {
          final c = context();
          if (c != null && c.mounted) showUpdateSheet(c, release, updater: u);
        },
      ),
    ),
  );
}
