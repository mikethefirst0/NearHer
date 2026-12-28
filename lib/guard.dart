import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import 'app_pin.dart';
import 'lang.dart';

bool get androidDevice =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
bool get cameraScanAvailable =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);
Future<bool> confirmDevice() async {
  try {
    final api = LocalAuthentication();
    if (!await api.isDeviceSupported()) return false;
    return await api.authenticate(
      localizedReason: 'Подтвердите доступ к NearHer',
      biometricOnly: false,
    );
  } catch (_) {
    return false;
  }
}

class PrivacyGate extends StatefulWidget {
  const PrivacyGate({
    required this.enabled,
    required this.child,
    super.key,
    this.verify = confirmDevice,
    this.onActive,
    this.pinEnabled = false,
    this.pinStore,
    this.onPinReset,
    this.deviceEnabled,
    this.pinClock,
  });

  /// Whether the app content starts locked and re-locks in the background.
  final bool enabled;

  /// Whether the in-app PIN is enabled in settings.
  final bool pinEnabled;
  final PinStore? pinStore;

  /// Called after the PIN was cleared through device confirmation.
  final Future<void> Function()? onPinReset;

  /// Whether device confirmation is still available next to the PIN.
  final bool? deviceEnabled;

  /// Clock for the in-memory PIN cooldown; tests pass a fake clock.
  final DateTime Function()? pinClock;
  final ValueChanged<bool>? onActive;
  final Widget child;
  final Future<bool> Function() verify;

  bool get deviceActive => deviceEnabled ?? enabled;

  @override
  State<PrivacyGate> createState() => _GateState();
}

class _GateState extends State<PrivacyGate> with WidgetsBindingObserver {
  late bool locked = widget.enabled;
  bool busy = false, denied = false;
  int backgroundEpoch = 0;

  final pinInput = TextEditingController();
  late final PinThrottle throttle = PinThrottle(clock: widget.pinClock);
  bool pinChecking = false;
  bool pinReady = false;
  bool pinMode = false;
  bool pinBusy = false;
  bool resetBusy = false;
  String? pinError;
  Timer? cooldown;

  @override
  void initState() {
    super.initState();
    locked = widget.enabled;
    WidgetsBinding.instance.addObserver(this);
    if (widget.pinEnabled && widget.pinStore != null) {
      pinChecking = true;
      unawaited(_loadPinStatus(initial: true));
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _notifyActive());
    }
  }

  void _notifyActive() {
    if (mounted &&
        !locked &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      widget.onActive?.call(true);
    }
  }

  Future<void> _loadPinStatus({required bool initial}) async {
    var has = false;
    try {
      has = await widget.pinStore!.hasPin();
    } catch (_) {
      has = false;
    }
    if (!mounted) return;
    setState(() {
      pinChecking = false;
      pinReady = has;
      if (initial && locked) {
        pinMode = has;
        if (!has && !widget.deviceActive) locked = false;
      }
    });
    if (initial && !locked) _notifyActive();
  }

  @override
  void didUpdateWidget(PrivacyGate old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) {
      locked = false;
      pinMode = false;
      _stopCooldown();
    } else if (widget.pinEnabled && !old.pinEnabled) {
      if (widget.pinStore != null && !pinChecking) {
        pinChecking = true;
        unawaited(_loadPinStatus(initial: false));
      }
    } else if (!widget.pinEnabled && old.pinEnabled) {
      pinReady = false;
      pinMode = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopCooldown();
    pinInput.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.onActive?.call(state == AppLifecycleState.resumed && !locked);
    if (widget.enabled &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      FocusManager.instance.primaryFocus?.unfocus();
      backgroundEpoch++;
      // Keep an active cooldown ticking after relock; otherwise the PIN
      // screen would come back disabled with no message and no way out.
      final wait = throttle.wait;
      if (wait == null) {
        _stopCooldown();
      } else {
        _startCooldown();
      }
      setState(() {
        locked = true;
        pinMode = widget.pinEnabled && pinReady;
        pinInput.clear();
        pinError = wait == null ? null : _cooldownText(wait);
      });
    }
  }

  Future<void> unlock() async {
    if (busy) return;
    setState(() => busy = true);
    final started = backgroundEpoch;
    final ok = await widget.verify();
    if (!mounted) return;
    final approved =
        ok &&
        started == backgroundEpoch &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (approved) {
      widget.onActive?.call(true);
    }
    setState(() {
      busy = false;
      denied = !approved;
      locked = !approved;
    });
  }

  String _cooldownText(Duration wait) {
    final seconds = (wait.inMilliseconds / 1000).ceil();
    return 'Слишком много попыток. Повторите через $seconds с.';
  }

  void _stopCooldown() {
    cooldown?.cancel();
    cooldown = null;
  }

  void _startCooldown() {
    _stopCooldown();
    cooldown = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final wait = throttle.wait;
      if (wait == null) {
        _stopCooldown();
        setState(() => pinError = null);
      } else {
        setState(() => pinError = _cooldownText(wait));
      }
    });
  }

  Future<void> unlockWithPin() async {
    final store = widget.pinStore;
    if (pinBusy || resetBusy || store == null) return;
    final wait = throttle.wait;
    if (wait != null) {
      setState(() => pinError = _cooldownText(wait));
      _startCooldown();
      return;
    }
    final pin = pinInput.text;
    if (!isValidPin(pin)) {
      setState(() => pinError = 'Введите PIN-код из 4–8 цифр.');
      return;
    }
    setState(() {
      pinBusy = true;
      pinError = null;
    });
    final started = backgroundEpoch;
    var ok = false;
    try {
      ok = await store.verify(pin);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (started != backgroundEpoch ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      setState(() => pinBusy = false);
      return;
    }
    if (ok) {
      throttle.reset();
      _stopCooldown();
      pinInput.clear();
      setState(() {
        pinBusy = false;
        pinMode = false;
        locked = false;
        pinError = null;
      });
      widget.onActive?.call(true);
    } else {
      final lockedFor = throttle.fail();
      pinInput.clear();
      setState(() {
        pinBusy = false;
        pinError = lockedFor == null
            ? 'Неверный PIN-код.'
            : _cooldownText(lockedFor);
      });
      if (lockedFor != null) _startCooldown();
    }
  }

  Future<void> resetPin() async {
    if (pinBusy || resetBusy) return;
    setState(() {
      resetBusy = true;
      pinError = null;
    });
    final started = backgroundEpoch;
    var ok = false;
    try {
      ok = await widget.verify();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    final approved =
        ok &&
        started == backgroundEpoch &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (!approved) {
      setState(() {
        resetBusy = false;
        pinError = 'Не удалось подтвердить вход. Повторите попытку.';
      });
      return;
    }
    try {
      await widget.pinStore?.clear();
    } catch (_) {}
    try {
      await widget.onPinReset?.call();
    } catch (_) {}
    if (!mounted) return;
    throttle.reset();
    _stopCooldown();
    pinInput.clear();
    setState(() {
      resetBusy = false;
      pinReady = false;
      pinMode = false;
      locked = false;
      pinError = null;
    });
    widget.onActive?.call(true);
  }

  Widget _lockFrame(BuildContext context, List<Widget> children) => Material(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(26),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _checkingView(BuildContext context) => _lockFrame(context, [
    Icon(
      Icons.lock_outline,
      size: 52,
      color: Theme.of(context).colorScheme.primary,
    ),
    const SizedBox(height: 20),
    const Text('NearHer', textAlign: TextAlign.center),
    const SizedBox(height: 20),
    const Center(child: CircularProgressIndicator()),
  ]);

  Widget _pinView(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final waiting = throttle.wait;
    final disabled = pinBusy || resetBusy || waiting != null;
    return _lockFrame(context, [
      Icon(Icons.lock_outline, size: 52, color: c.primary),
      const SizedBox(height: 20),
      Text(
        'NearHer',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 12),
      const Text('Введите PIN-код', textAlign: TextAlign.center),
      const SizedBox(height: 16),
      TextField(
        key: const ValueKey('pin-input'),
        controller: pinInput,
        autofocus: true,
        enabled: !disabled,
        obscureText: true,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(pinMaxLength),
        ],
        textAlign: TextAlign.center,
        decoration: InputDecoration(labelText: tr('PIN-код')),
        onSubmitted: (_) => unlockWithPin(),
      ),
      if (pinError != null) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Text(
            pinError!,
            textAlign: TextAlign.center,
            style: TextStyle(color: c.error),
          ),
        ),
      ],
      const SizedBox(height: 16),
      FilledButton(
        key: const ValueKey('pin-unlock'),
        onPressed: disabled ? null : unlockWithPin,
        child: const Text('Разблокировать'),
      ),
      const SizedBox(height: 8),
      TextButton(
        key: const ValueKey('pin-forgot'),
        onPressed: pinBusy || resetBusy ? null : resetPin,
        child: const Text('Забыли PIN-код?'),
      ),
      const SizedBox(height: 4),
      Text(
        'Сброс потребует подтверждения блокировки устройства.',
        textAlign: TextAlign.center,
        style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
      ),
    ]);
  }

  Widget _deviceView(BuildContext context) => _lockFrame(context, [
    Icon(
      Icons.lock_outline,
      size: 52,
      color: Theme.of(context).colorScheme.primary,
    ),
    const SizedBox(height: 20),
    Text(
      'NearHer',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.headlineMedium,
    ),
    const SizedBox(height: 20),
    if (denied)
      const Text(
        'Не удалось подтвердить вход. Повторите попытку.',
        textAlign: TextAlign.center,
      ),
    FilledButton(
      onPressed: busy ? null : unlock,
      child: const Text('Разблокировать'),
    ),
  ]);

  @override
  Widget build(BuildContext context) {
    final overlay = !locked
        ? null
        : widget.pinEnabled && pinChecking
        ? _checkingView(context)
        : pinMode
        ? _pinView(context)
        : _deviceView(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: locked,
          child: ExcludeFocus(
            excluding: locked,
            child: TickerMode(enabled: !locked, child: widget.child),
          ),
        ),
        ?overlay,
      ],
    );
  }
}
