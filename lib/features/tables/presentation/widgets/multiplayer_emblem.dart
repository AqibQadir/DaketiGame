import 'package:flutter/material.dart';

/// Transparent outline emblem based on the supplied people-and-cards design.
class MultiplayerEmblem extends StatelessWidget {
  const MultiplayerEmblem({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(
      width: 72, height: 72, child: CustomPaint(painter: _EmblemPainter()));
}

class _EmblemPainter extends CustomPainter {
  const _EmblemPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final pen = Paint()
      ..color = const Color(0xFFFFE7BD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final x in [27.0, 73.0]) {
      canvas.drawCircle(Offset(x, 13), 10, pen);
      canvas.drawPath(
          Path()
            ..moveTo(x - 18, 42)
            ..quadraticBezierTo(x - 17, 27, x, 27)
            ..quadraticBezierTo(x + 13, 27, x + 18, 37),
          pen);
    }
    for (final rotation in [-.36, .36]) {
      canvas.save();
      canvas.translate(50, 76);
      canvas.rotate(rotation);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(-25, -29, 50, 57), const Radius.circular(4)),
          pen);
      canvas.restore();
    }
    final face = RRect.fromRectAndRadius(
        const Rect.fromLTWH(30, 39, 40, 58), const Radius.circular(4));
    canvas.drawRRect(face, Paint()..color = const Color(0xFF9D5000));
    canvas.drawRRect(face, pen);
    canvas.drawPath(
        Path()
          ..moveTo(50, 54)
          ..lineTo(39, 66)
          ..cubicTo(30, 78, 47, 84, 50, 74)
          ..cubicTo(53, 84, 70, 78, 61, 66)
          ..close(),
        pen);
    canvas.drawPath(
        Path()
          ..moveTo(50, 74)
          ..lineTo(46, 84)
          ..lineTo(54, 84),
        pen);
  }

  @override
  bool shouldRepaint(_EmblemPainter oldDelegate) => false;
}
