import 'package:material_ui/material_ui.dart';

class ForHerArt extends CustomPainter {
  const ForHerArt({this.adaptive = false});
  final bool adaptive;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 108, size.height / 108);
    const blush = Color(0xffe6c5dc);
    if (!adaptive) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3, 3, 102, 102),
          const Radius.circular(24),
        ),
        Paint()..color = blush,
      );
      canvas.translate(54, 54);
      canvas.scale(1.30);
      canvas.translate(-54, -54);
    }
    final plum = Paint()..color = const Color(0xff542641);
    final silhouette = Path()
      ..moveTo(27, 70)
      ..cubicTo(40, 64, 27, 49, 36, 35)
      ..cubicTo(45, 21, 69, 24, 72, 41)
      ..cubicTo(73, 45, 71, 46, 73, 49)
      ..lineTo(77, 54)
      ..quadraticBezierTo(78, 56, 73.5, 56.5)
      ..lineTo(73.8, 59)
      ..lineTo(71.6, 60.2)
      ..lineTo(73, 61.6)
      ..quadraticBezierTo(71, 63, 71.6, 65)
      ..cubicTo(71, 69, 62, 64, 61, 68)
      ..cubicTo(60, 73, 66, 76, 71, 78)
      ..cubicTo(60, 82, 50, 81, 43, 77)
      ..cubicTo(49, 75, 54, 71, 54, 63)
      ..cubicTo(48, 75, 37, 76, 27, 70)
      ..close();
    canvas.drawPath(silhouette, plum);
    final line = Paint()
      ..color = blush
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.7;
    canvas.drawPath(
      Path()
        ..moveTo(66, 36)
        ..cubicTo(64, 49, 47, 44, 46, 58)
        ..cubicTo(45, 65, 42, 68, 37, 69),
      line,
    );
    canvas.drawPath(
      Path()
        ..moveTo(56, 32)
        ..cubicTo(36, 34, 43, 52, 39, 57),
      line..strokeWidth = 1.15,
    );
    canvas.drawPath(
      Path()
        ..moveTo(62, 43)
        ..quadraticBezierTo(65, 47, 70, 47),
      line,
    );
    canvas.drawCircle(const Offset(54.5, 56), 2.1, Paint()..color = blush);
  }

  @override
  bool shouldRepaint(ForHerArt old) => old.adaptive != adaptive;
}
