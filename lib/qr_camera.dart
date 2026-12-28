import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'package:mobile_scanner/mobile_scanner.dart';

Set<String> distinctQr(Iterable<String?> values) => values
    .whereType<String>()
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toSet();

class QrCamera extends StatefulWidget {
  const QrCamera({super.key, required this.onRead});
  final ValueChanged<String> onRead;
  @override
  State<QrCamera> createState() => _QrCameraState();
}

class _QrCameraState extends State<QrCamera> {
  final controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool multiple = false;
  bool lightBusy = false;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> light() async {
    if (lightBusy) return;
    lightBusy = true;
    try {
      await controller.toggleTorch();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Фонарик недоступен')));
      }
    } finally {
      lightBusy = false;
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: 246,
          child: Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: controller,
                onDetect: (capture) {
                  if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
                    return;
                  }
                  final codes = distinctQr(
                    capture.barcodes.map((b) => b.rawValue),
                  );
                  if (codes.isEmpty) return;
                  if (multiple != (codes.length > 1)) {
                    setState(() => multiple = codes.length > 1);
                  }
                  if (!multiple) widget.onRead(codes.single);
                },
                errorBuilder: (_, _) => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Камера недоступна. Выберите изображение или вставьте код вручную.',
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (_, _) {
                    final state = controller.value;
                    if (!state.isRunning ||
                        state.torchState == TorchState.unavailable) {
                      return const SizedBox.shrink();
                    }
                    final on = state.torchState == TorchState.on;
                    return IconButton.filled(
                      tooltip: tr(
                        on ? 'Выключить фонарик' : 'Включить фонарик',
                      ),
                      onPressed: light,
                      icon: Icon(on ? Icons.flash_on : Icons.flash_off),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      if (multiple)
        Semantics(
          liveRegion: true,
          child: const Text('В кадре несколько кодов. Оставьте только один.'),
        ),
    ],
  );
}
