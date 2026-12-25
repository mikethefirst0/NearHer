import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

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
  });
  final bool enabled;
  final ValueChanged<bool>? onActive;
  final Widget child;
  final Future<bool> Function() verify;
  @override
  State<PrivacyGate> createState() => _GateState();
}

class _GateState extends State<PrivacyGate> with WidgetsBindingObserver {
  late bool locked = widget.enabled;
  bool busy = false, denied = false;
  int backgroundEpoch = 0;
  @override
  void initState() {
    super.initState();
    locked = widget.enabled;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          !locked &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        widget.onActive?.call(true);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didUpdateWidget(PrivacyGate old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) locked = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.onActive?.call(state == AppLifecycleState.resumed && !locked);
    if (widget.enabled &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      FocusManager.instance.primaryFocus?.unfocus();
      backgroundEpoch++;
      setState(() => locked = true);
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

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Offstage(
        offstage: locked,
        child: ExcludeFocus(
          excluding: locked,
          child: TickerMode(enabled: !locked, child: widget.child),
        ),
      ),
      if (locked)
        Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(26),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 52,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'NearHer',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 20),
                    if (denied)
                      const Text(
                        'Не удалось подтвердить вход. Повторите попытку.',
                      ),
                    FilledButton(
                      onPressed: busy ? null : unlock,
                      child: const Text('Разблокировать'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
