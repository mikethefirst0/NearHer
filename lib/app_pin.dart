import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// App PIN: 4 to 8 digits. It guards entry to the app only and does not
/// encrypt the local diary.
const int pinMinLength = 4;
const int pinMaxLength = 8;
const int pinKdfIterations = 20000;

final _pinDigits = RegExp(r'^\d{4,8}$');
final _pbkdf2 = Pbkdf2.hmacSha256(iterations: pinKdfIterations, bits: 256);
final _random = Random.secure();

bool isValidPin(String pin) => _pinDigits.hasMatch(pin);

String newPinSalt() {
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// PBKDF2-HMAC-SHA256 of [pin] with [salt], base64url without padding.
Future<String> hashPin(String pin, String salt) async {
  final nonce = base64Url.decode(base64Url.normalize(salt));
  final key = await _pbkdf2.deriveKeyFromPassword(password: pin, nonce: nonce);
  final bytes = await key.extractBytes();
  return base64Url.encode(bytes).replaceAll('=', '');
}

bool constantTimeEquals(String a, String b) {
  final x = utf8.encode(a), y = utf8.encode(b);
  var diff = x.length ^ y.length;
  final length = x.length > y.length ? x.length : y.length;
  for (var i = 0; i < length; i++) {
    diff |= (i < x.length ? x[i] : 0) ^ (i < y.length ? y[i] : 0);
  }
  return diff == 0;
}

/// In-memory limit for wrong PIN attempts: after [maxFailures] errors the
/// entry waits [cooldown]. Nothing is persisted, so a restart clears it.
class PinThrottle {
  PinThrottle({
    this.maxFailures = 5,
    this.cooldown = const Duration(seconds: 30),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int maxFailures;
  final Duration cooldown;
  final DateTime Function() _clock;
  int _failures = 0;
  DateTime? _until;

  int get failures => _failures;

  Duration? get wait {
    final until = _until;
    if (until == null) return null;
    final left = until.difference(_clock());
    if (left <= Duration.zero) {
      _until = null;
      _failures = 0;
      return null;
    }
    return left;
  }

  void reset() {
    _failures = 0;
    _until = null;
  }

  /// Records a wrong attempt and returns how long to wait right now.
  Duration? fail() {
    final locked = wait;
    if (locked != null) return locked;
    _failures++;
    if (_failures < maxFailures) return null;
    _failures = 0;
    _until = _clock().add(cooldown);
    return cooldown;
  }
}

abstract class PinStore {
  Future<bool> hasPin();
  Future<void> save(String pin);
  Future<bool> verify(String pin);
  Future<void> clear();
}

/// PIN hash and salt in the platform secure storage; raw PIN is never stored.
class SecurePinStore implements PinStore {
  SecurePinStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const hashKey = 'nearher.pin.hash.v1';
  static const saltKey = 'nearher.pin.salt.v1';
  final FlutterSecureStorage _storage;

  @override
  Future<bool> hasPin() async {
    final hash = await _storage.read(key: hashKey);
    final salt = await _storage.read(key: saltKey);
    return hash != null && hash.isNotEmpty && salt != null && salt.isNotEmpty;
  }

  @override
  Future<void> save(String pin) async {
    if (!isValidPin(pin)) throw ArgumentError.value(pin, 'pin');
    final salt = newPinSalt();
    final hash = await hashPin(pin, salt);
    await _storage.write(key: hashKey, value: hash);
    await _storage.write(key: saltKey, value: salt);
  }

  @override
  Future<bool> verify(String pin) async {
    if (!isValidPin(pin)) return false;
    final hash = await _storage.read(key: hashKey);
    final salt = await _storage.read(key: saltKey);
    if (hash == null || salt == null) return false;
    try {
      return constantTimeEquals(hash, await hashPin(pin, salt));
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: hashKey);
    await _storage.delete(key: saltKey);
  }
}

/// Non-persistent store for tests and previews.
class MemoryPinStore implements PinStore {
  String? _hash, _salt;

  @override
  Future<bool> hasPin() async => _hash != null && _salt != null;

  @override
  Future<void> save(String pin) async {
    if (!isValidPin(pin)) throw ArgumentError.value(pin, 'pin');
    _salt = newPinSalt();
    _hash = await hashPin(pin, _salt!);
  }

  @override
  Future<bool> verify(String pin) async {
    final hash = _hash, salt = _salt;
    if (hash == null || salt == null || !isValidPin(pin)) return false;
    try {
      return constantTimeEquals(hash, await hashPin(pin, salt));
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> clear() async {
    _hash = null;
    _salt = null;
  }
}
