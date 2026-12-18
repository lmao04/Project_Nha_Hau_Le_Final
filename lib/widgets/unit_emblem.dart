import 'package:flutter/material.dart';

import '../army/unit_type.dart';

class UnitEmblem extends StatelessWidget {
  const UnitEmblem({required this.unit, super.key});

  final UnitType unit;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _EmblemPainter(unit), size: Size.infinite);
  }
}

class _EmblemPainter extends CustomPainter {
  _EmblemPainter(this.unit);

  final UnitType unit;

  static const Color _colour = Color(0xFFD8C9A3);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = _colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = _colour;

    final side = size.shortestSide * 0.8;
    final left = (size.width - side) / 2;
    final top = (size.height - side) / 2;
    final box = Rect.fromLTWH(left, top, side, side);

    switch (unit) {
      case UnitType.infantry:
        _drawShield(canvas, box, stroke);
      case UnitType.archer:
        _drawBow(canvas, box, stroke);
      case UnitType.cavalry:
        _drawGallop(canvas, box, stroke);
      case UnitType.ladder:
        _drawLadder(canvas, box, stroke);
      case UnitType.onager:
        _drawOnager(canvas, box, stroke, fill);
    }
  }

  void _drawShield(Canvas canvas, Rect box, Paint paint) {
    final path = Path()
      ..moveTo(box.left, box.top)
      ..lineTo(box.right, box.top)
      ..lineTo(box.right, box.top + box.height * 0.55)
      ..lineTo(box.center.dx, box.bottom)
      ..lineTo(box.left, box.top + box.height * 0.55)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawBow(Canvas canvas, Rect box, Paint paint) {
    canvas.drawArc(
      Rect.fromLTWH(box.left, box.top, box.width * 1.1, box.height),
      -1.25,
      2.5,
      false,
      paint,
    );
    canvas.drawLine(
      Offset(box.left + box.width * 0.1, box.bottom),
      Offset(box.right, box.top),
      paint,
    );
  }

  void _drawGallop(Canvas canvas, Rect box, Paint paint) {
    for (var i = 0; i < 2; i++) {
      final shift = box.width * 0.28 * i;
      final path = Path()
        ..moveTo(box.left + shift, box.top)
        ..lineTo(box.left + shift + box.width * 0.35, box.center.dy)
        ..lineTo(box.left + shift, box.bottom);
      canvas.drawPath(path, paint);
    }
  }

  void _drawLadder(Canvas canvas, Rect box, Paint paint) {
    final railGap = box.width * 0.3;
    canvas.drawLine(
      Offset(box.center.dx - railGap, box.top),
      Offset(box.center.dx - railGap, box.bottom),
      paint,
    );
    canvas.drawLine(
      Offset(box.center.dx + railGap, box.top),
      Offset(box.center.dx + railGap, box.bottom),
      paint,
    );
    for (var i = 1; i <= 3; i++) {
      final y = box.top + box.height * i / 4;
      canvas.drawLine(
        Offset(box.center.dx - railGap, y),
        Offset(box.center.dx + railGap, y),
        paint,
      );
    }
  }

  void _drawOnager(Canvas canvas, Rect box, Paint stroke, Paint fill) {
    canvas.drawLine(
      Offset(box.left, box.bottom),
      Offset(box.right, box.bottom),
      stroke,
    );
    canvas.drawLine(
      Offset(box.left + box.width * 0.2, box.bottom),
      Offset(box.right - box.width * 0.15, box.top + box.height * 0.3),
      stroke,
    );
    canvas.drawCircle(
      Offset(box.right - box.width * 0.15, box.top + box.height * 0.2),
      box.width * 0.13,
      fill,
    );
  }

  @override
  bool shouldRepaint(_EmblemPainter oldDelegate) => oldDelegate.unit != unit;
}
