import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// A drawing of a roof with a pin, so the question reads at a glance. It is not a map of the place.
class RoofSketch extends StatelessWidget {
  const RoofSketch({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: AspectRatio(
      aspectRatio: 342 / 230,
      child: CustomPaint(painter: _RoofPainter()),
    ),
  );
}

class _RoofPainter extends CustomPainter {
  const _RoofPainter();

  static const _block = Color(0xFFCBD2CF);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 342, size.height / 230);
    final fill = Paint();
    canvas.clipRRect(RRect.fromLTRBR(0, 0, 342, 230, const Radius.circular(16)));
    canvas.drawRect(const Rect.fromLTWH(0, 0, 342, 230), fill..color = AppColors.surface);
    canvas.drawRect(const Rect.fromLTWH(0, 165, 342, 22), fill..color = Colors.white);
    canvas.drawRect(const Rect.fromLTWH(81, 0, 22, 230), fill);
    fill.color = _block;
    for (final block in const [
      Rect.fromLTWH(18, 22, 46, 52),
      Rect.fromLTWH(18, 96, 46, 54),
      Rect.fromLTWH(18, 202, 46, 28),
      Rect.fromLTWH(250, 22, 72, 42),
      Rect.fromLTWH(118, 202, 68, 28),
      Rect.fromLTWH(206, 202, 116, 28),
    ]) {
      canvas.drawRect(block, fill);
    }
    final roof = Path()
      ..addPolygon(const [
        Offset(118, 22),
        Offset(230, 22),
        Offset(230, 86),
        Offset(322, 86),
        Offset(322, 150),
        Offset(118, 150),
      ], true);
    canvas.drawPath(roof, fill..color = Colors.white);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = _block;
    for (final (x, top) in const [(150.0, 24.0), (190.0, 24.0), (230.0, 88.0), (270.0, 88.0)]) {
      canvas.drawLine(Offset(x, top), Offset(x, 148), line);
    }
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.ink;
    canvas.drawPath(roof, edge);
    final pin = Path()
      ..moveTo(196, 124)
      ..cubicTo(196, 124, 218, 104, 218, 86)
      ..arcToPoint(const Offset(174, 86), radius: const Radius.circular(22), clockwise: false)
      ..cubicTo(174, 104, 196, 124, 196, 124)
      ..close();
    canvas.drawPath(pin, fill..color = AppColors.next);
    canvas.drawPath(pin, edge);
  }

  @override
  bool shouldRepaint(_RoofPainter oldDelegate) => false;
}
