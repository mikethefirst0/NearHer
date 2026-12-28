import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cycle.dart';
import 'envelope.dart';
import 'journal.dart';
import 'snapshot.dart';
import 'sync_wire.dart';

abstract class Vault {
  Future<String?> load();
  Future<void> write(String? value);
}

class AndroidVault implements Vault {
  static const _slot = 'nearher.preview.link.v1';
  final _store = const FlutterSecureStorage();
  @override
  Future<String?> load() async {
    if (await SharedPreferencesAsync().getBool('link.consent') != true) {
      return null;
    }
    return _store.read(key: _slot);
  }

  @override
  Future<void> write(String? value) async {
    final prefs = SharedPreferencesAsync();
    if (value == null) {
      await prefs.setBool('link.consent', false);
      await _store.delete(key: _slot);
    } else {
      await _store.write(key: _slot, value: value);
      await prefs.setBool('link.consent', true);
    }
  }
}

class ActivityRecord {
  final DateTime time;
  final List<String> keys;
  ActivityRecord(this.time, this.keys);
  Map<String, Object> encode() => {
    'at': time.toUtc().toIso8601String(),
    'keys': keys,
  };
}

String? outbound(Journal journal, Set<String> fields, DateTime now) {
  if (journal.personalOnly || journal.partner != false || fields.isEmpty) {
    return null;
  }
  final day = civil(now.toLocal()), key = iso(day);
  final rhythm = journal.rhythm(day);
  try {
    return Snapshot.make(
      rhythm,
      journal.feelings[key],
      fields,
      now,
      requests: journal.requestDay == key ? journal.requests : const [],
    );
  } on FormatException {
    return null;
  }
}

class PairSync extends ChangeNotifier {
  PairSync(
    this.journal,
    this.apply, {
    Vault? vault,
    Wire? wire,
    DateTime Function()? clock,
  }) : vault = vault ?? AndroidVault(),
       wire = wire ?? Wire(),
       clock = clock ?? DateTime.now;
  final Journal Function() journal;
  final Future<void> Function(String) apply;
  final Vault vault;
  final Wire wire;
  final DateTime Function() clock;
  LinkConfig? _config;
  bool get connected => _config != null;
  bool _loading = false;
  bool get loading => _loading;
  bool get paused => _config?.paused ?? false;
  final _history = <ActivityRecord>[];
  List<ActivityRecord> get history => List.unmodifiable(_history);
  String _encode(LinkConfig config) =>
      config.encode(last, history: _history.map((e) => e.encode()).toList());
  bool get correctRole =>
      connected &&
      !journal().personalOnly &&
      journal().partner == _config!.partner;
  Channel? get channel => _config?.channel;
  Set<String> get fields => _config?.fields ?? const {};
  String? get pairingCode =>
      correctRole && !_config!.partner ? _config!.code : null;
  DateTime? last;
  String? message;
  bool busy = false, editing = false, _active = false, _disposed = false;
  bool get ready => _active && !_disposed && correctRole && !editing && !paused;
  int epoch = 0;
  String? _sent;
  Timer? delay;
  Future<void> _serial = Future.value();
  Future<void> _write(String? value) {
    final next = _serial.then((_) => vault.write(value));
    _serial = next.catchError((Object _) {});
    return next;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _invalidate() {
    epoch++;
    delay?.cancel();
    wire.cancel();
    busy = false;
  }

  void foreground(bool value) {
    if (_disposed || _active == value) return;
    _active = value;
    if (!value) {
      _invalidate();
      return;
    }
    if (ready) {
      _notify();
      schedule();
    }
  }

  Future<void> load() async {
    if (_disposed || connected || editing || _loading) return;
    _loading = true;
    _notify();
    final id = epoch;
    try {
      final raw = await vault.load();
      if (raw == null) return;
      final c = await LinkConfig.decode(raw);
      if (_disposed || epoch != id) return;
      final items = jsonDecode(raw)['history'] as List? ?? [];
      _history.clear();
      for (final item in items.take(20)) {
        _history.add(
          ActivityRecord(
            DateTime.parse(item['at']),
            List<String>.from(item['keys'])
                .where(sharedLabels.containsKey)
                .toList(),
          ),
        );
      }
      _config = c;
      last = c.last;
      if (ready) schedule();
    } catch (_) {
      if (!_disposed && epoch == id) message = hints[LinkProblem.storage];
    } finally {
      _loading = false;
      _notify();
    }
  }

  Future<bool> clearHistory() async {
    if (_disposed || !correctRole || busy || editing) return false;
    if (_history.isEmpty) return true;
    editing = true;
    _notify();
    try {
      await _write(_config!.encode(last));
      _history.clear();
      return true;
    } catch (_) {
      return false;
    } finally {
      editing = false;
      _notify();
    }
  }

  Future<bool> setOptions({Set<String>? selected, bool? pause}) async {
    if (!correctRole || editing || selected?.isEmpty == true) return false;
    final next = _config!.update(selected: selected, pause: pause);
    return configure(next, retain: true);
  }

  Future<bool> configure(LinkConfig? next, {bool retain = false}) async {
    if (next != null && journal().personalOnly) return false;
    if (_disposed || editing) return false;
    _invalidate();
    editing = true;
    _notify();
    try {
      if (next != null) {
        await next.validate();
        if (journal().partner != next.partner) throw LinkProblem.invalid;
      }
      if (!retain) {
        last = null;
        _history.clear();
      }
      await _write(next == null ? null : _encode(next));
      _config = next;
      _sent = null;
      message = null;
      return true;
    } catch (_) {
      _config = null;
      try {
        await _write(null);
      } catch (_) {
        message = 'Не удалось подтвердить отключение. Проверьте настройки после перезапуска.';
        return false;
      }
      message = hints[LinkProblem.storage];
      return false;
    } finally {
      editing = false;
      if (ready) schedule();
      _notify();
    }
  }

  void schedule() {
    if (!ready) return;
    delay?.cancel();
    delay = Timer(const Duration(seconds: 2), () => run());
  }

  void changed() {
    if (!correctRole) {
      _invalidate();
      _notify();
      return;
    }
    if (!(_config?.partner ?? true)) schedule();
  }

  Future<void> run({bool manual = false}) async {
    if (!ready) return;
    if (busy) {
      schedule();
      return;
    }
    final id = epoch;
    final c = _config!;
    bool valid() => id == epoch && ready;
    busy = true;
    message = null;
    _notify();
    try {
      final now = clock();
      String? sent;
      List<String>? actual;
      if (c.partner) {
        final raw = await wire.exchange(c);
        if (!valid()) return;
        if (raw == null) throw LinkProblem.empty;
        final data = await openEnvelope(raw, c.code);
        if (!valid()) return;
        final stamp = DateTime.parse(Snapshot.parse(data).published);
        if (stamp.isAfter(clock().toUtc().add(const Duration(minutes: 5)))) {
          throw LinkProblem.invalid;
        }
        final old = journal().received;
        if (old == null ||
            stamp.isAfter(DateTime.parse(Snapshot.parse(old).published))) {
          try {
            await apply(data);
          } catch (_) {
            throw LinkProblem.storage;
          }
          if (!valid()) return;
          actual = sharedLabels.keys
              .where((jsonDecode(data) as Map).containsKey)
              .toList();
          message = 'Новая сводка получена';
        } else {
          message = 'Новых данных нет';
        }
      } else {
        final data = outbound(journal(), c.fields, now);
        if (data == null) {
          message = 'Пока нечего отправлять. У партнёра может оставаться прошлая сводка.';
          return;
        }
        final map = jsonDecode(data) as Map;
        actual = sharedLabels.keys.where(map.containsKey).toList();
        map.remove('publishedAt');
        sent = jsonEncode(map);
        final refresh = c.channel == Channel.relay
            ? const Duration(hours: 6)
            : const Duration(hours: 24);
        if (!manual &&
            sent == _sent &&
            last != null &&
            now.difference(last!) < refresh) {
          message = 'Изменений нет';
          return;
        }
        final encrypted = await protect(data, c.code);
        if (!valid()) return;
        if (outbound(journal(), c.fields, now) != data) {
          schedule();
          return;
        }
        await wire.exchange(c, envelope: encrypted);
        if (!valid()) return;
        message = 'Сводка отправлена';
      }
      if (!valid()) return;
      last = clock();
      _sent = sent;
      if (actual != null) {
        _history.insert(0, ActivityRecord(last!, actual));
        if (_history.length > 20) _history.removeLast();
      }
      try {
        await _write(_encode(c));
      } catch (_) {
        if (valid()) message = 'Передача прошла, но время не сохранилось.';
      }
    } on LinkProblem catch (e) {
      if (valid()) message = hints[e];
    } catch (_) {
      if (valid()) message = hints[LinkProblem.invalid];
    } finally {
      if (id == epoch) {
        busy = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _invalidate();
    super.dispose();
  }
}
