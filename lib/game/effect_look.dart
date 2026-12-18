import 'dart:math';

import 'package:flutter/material.dart';

class EffectLook {
  const EffectLook._();

  static const Color cloudColour = Color(0xCCE8E2D0);
  static const Color cloudEdgeColour = Color(0x66FFFFFF);
  static const Color clashColour = Color(0xFFF2C14E);

  static const double cloudRadius = 11;

  static const double cloudPuffsPerSecond = 3;

  static void drawCloud(Canvas canvas, Offset centre, double phase) {
    final puff = sin(phase * cloudPuffsPerSecond * 2 * pi);

    final body = Paint()..color = cloudColour;
    for (var i = 0; i < 3; i++) {
      final around = phase * 1.4 + i * 2 * pi / 3;
      final out = cloudRadius * 0.42;
      canvas.drawCircle(
        centre + Offset(cos(around) * out, sin(around) * out * 0.6),
        cloudRadius * (0.52 + 0.08 * puff),
        body,
      );
    }

    canvas.drawCircle(
      centre,
      cloudRadius * (1 + 0.06 * puff),
      Paint()
        ..color = cloudEdgeColour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    final spark = Paint()
      ..color = clashColour
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 2; i++) {
      final along = phase * 2.2 + i * pi / 2;
      final reach = cloudRadius * (0.7 + 0.15 * puff);
      final step = Offset(cos(along) * reach, sin(along) * reach);
      canvas.drawLine(centre - step, centre + step, spark);
    }
  }

  static const Color arrowColour = Color(0xFFEDE3CC);
  static const Color arrowTrailColour = Color(0x99C7BFA8);

  static const double arrowLength = 13;

  static const double arrowTrailGap = 0.16;

  static const double arrowTrailScale = 0.62;

  static void drawArrows(
    Canvas canvas,
    Offset from,
    Offset to,
    double progress,
  ) {
    final heading = atan2(to.dy - from.dy, to.dx - from.dx);

    final trailAt = progress - arrowTrailGap;
    if (trailAt > 0) {
      _drawOneArrow(
        canvas,
        Offset.lerp(from, to, trailAt)!,
        heading,
        arrowLength * arrowTrailScale,
        arrowTrailColour,
      );
    }
    _drawOneArrow(
      canvas,
      Offset.lerp(from, to, progress.clamp(0.0, 1.0))!,
      heading,
      arrowLength,
      arrowColour,
    );
  }

  static void _drawOneArrow(
    Canvas canvas,
    Offset at,
    double heading,
    double length,
    Color colour,
  ) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(heading);

    final shaft = Paint()
      ..color = colour
      ..strokeWidth = length * 0.14
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-length / 2, 0), Offset(length / 2, 0), shaft);

    final head = length * 0.3;
    canvas.drawPath(
      Path()
        ..moveTo(length / 2 + head * 0.6, 0)
        ..lineTo(length / 2 - head * 0.4, -head * 0.5)
        ..lineTo(length / 2 - head * 0.4, head * 0.5)
        ..close(),
      Paint()..color = colour,
    );

    canvas.restore();
  }

  static const Color stoneColour = Color(0xFF9A9AA2);
  static const Color stoneShadeColour = Color(0xFF6E6E77);

  static const double stoneRadius = 6;

  static const double stoneArcHeight = 26;

  static void drawStone(
    Canvas canvas,
    Offset from,
    Offset to,
    double progress,
  ) {
    final along = progress.clamp(0.0, 1.0);
    final lift = sin(along * pi) * stoneArcHeight;
    final at = Offset.lerp(from, to, along)! - Offset(0, lift);

    canvas.drawCircle(at, stoneRadius, Paint()..color = stoneColour);
    canvas.drawCircle(
      at + const Offset(1, 1.4),
      stoneRadius * 0.55,
      Paint()..color = stoneShadeColour,
    );
  }
}
