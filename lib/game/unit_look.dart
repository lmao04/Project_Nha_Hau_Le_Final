import 'package:flame/components.dart';
import 'package:flame/text.dart';
import 'package:flutter/material.dart';

import '../army/unit_type.dart';
import '../battle/battle_config.dart';
import '../battle/battle_field.dart';

class UnitLook {
  const UnitLook._();

  static const double radius = BattleField.unitRadius;

  static const Color ladderColour = Color(0xFF8ED6A0);

  static const Color selectedColour = Color(0xFFFFFFFF);

  static const double healthBarWidth = radius * 2;
  static const double healthBarHeight = 3;
  static const double healthBarGap = 5;
  static const Color healthLostColour = Color(0xCC2B0E0E);
  static const Color healthLeftColour = Color(0xFF4CAF6B);
  static const Color healthLowColour = Color(0xFFD63A3A);

  static const double healthLowFraction = 0.34;

  static const Map<UnitType, Color> _colours = <UnitType, Color>{
    UnitType.infantry: Color(0xFFC9A227),
    UnitType.archer: Color(0xFF5BA4D6),
    UnitType.cavalry: Color(0xFFB3603A),
    UnitType.ladder: Color(0xFF7FA86B),
    UnitType.onager: Color(0xFF9A6BB8),
  };

  static final TextPaint _initial = TextPaint(
    style: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.bold,
      color: Color(0xFF15202B),
    ),
  );

  static Color colourOf(UnitType type) => _colours[type] ?? Colors.white;

  static void drawHealthBar(
    Canvas canvas, {
    required Offset centre,
    required double fraction,
  }) {
    if (fraction >= 1) {
      return;
    }
    final left = centre.dx - healthBarWidth / 2;
    final top = centre.dy - radius - healthBarGap - healthBarHeight;
    final whole = Rect.fromLTWH(left, top, healthBarWidth, healthBarHeight);

    canvas.drawRect(whole, Paint()..color = healthLostColour);
    final leftOver = fraction.clamp(0.0, 1.0);
    if (leftOver > 0) {
      canvas.drawRect(
        Rect.fromLTWH(left, top, healthBarWidth * leftOver, healthBarHeight),
        Paint()
          ..color = leftOver <= healthLowFraction
              ? healthLowColour
              : healthLeftColour,
      );
    }
  }

  static const Color scalingColour = Color(0xFF8ED6A0);

  static void drawScalingBar(
    Canvas canvas, {
    required Offset centre,
    required double fraction,
  }) {
    final left = centre.dx - healthBarWidth / 2;
    final top = centre.dy + radius + healthBarGap;
    canvas.drawRect(
      Rect.fromLTWH(left, top, healthBarWidth, healthBarHeight),
      Paint()..color = healthLostColour,
    );
    final done = fraction.clamp(0.0, 1.0);
    if (done > 0) {
      canvas.drawRect(
        Rect.fromLTWH(left, top, healthBarWidth * done, healthBarHeight),
        Paint()..color = scalingColour,
      );
    }
  }

  static void drawSelectionRing(Canvas canvas, Offset centre) {
    canvas.drawCircle(
      centre,
      radius + 5,
      Paint()
        ..color = selectedColour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  static const double dragLineWidth = 2;

  static void drawDragLine(
    Canvas canvas, {
    required Offset from,
    required Offset to,
  }) {
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = selectedColour
        ..strokeWidth = dragLineWidth,
    );
    canvas.drawCircle(
      to,
      radius / 2,
      Paint()
        ..color = selectedColour
        ..style = PaintingStyle.stroke
        ..strokeWidth = dragLineWidth,
    );
  }

  static void draw(
    Canvas canvas, {
    required Offset centre,
    required UnitType type,
    required bool isCarryingLadder,
    double healthPercent = fullHealth,
  }) {
    final wounded = isWounded(healthPercent);
    canvas.drawCircle(
      centre,
      radius,
      Paint()..color = wounded ? woundedColourOf(type) : colourOf(type),
    );
    if (wounded) {
      _drawTheWound(canvas, centre);
    }

    if (isCarryingLadder) {
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..color = ladderColour
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
      final rung = Paint()
        ..color = ladderColour
        ..strokeWidth = 2;
      canvas.drawLine(
        centre + const Offset(-7, radius - 3),
        centre + const Offset(7, radius - 3),
        rung,
      );
      canvas.drawLine(
        centre + const Offset(-7, radius + 1),
        centre + const Offset(7, radius + 1),
        rung,
      );
    }

    _initial.render(
      canvas,
      type.displayName.substring(0, 1),
      Vector2(centre.dx, centre.dy),
      anchor: Anchor.center,
    );
  }

  static const double woundedColourKept = 0.45;

  static const Color woundedTint = Color(0xFF6B1F1F);

  static const Color woundColour = Color(0xFF3A0D0D);
  static const double woundStrokeWidth = 2;

  static bool isWounded(double healthPercent) =>
      healthPercent <= woundedAtPercent;

  static Color woundedColourOf(UnitType type) =>
      Color.lerp(woundedTint, colourOf(type), woundedColourKept)!;

  static void _drawTheWound(Canvas canvas, Offset centre) {
    final cut = Paint()
      ..color = woundColour
      ..strokeWidth = woundStrokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      centre + const Offset(-radius * 0.55, -radius * 0.55),
      centre + const Offset(radius * 0.2, radius * 0.1),
      cut,
    );
    canvas.drawLine(
      centre + const Offset(radius * 0.2, radius * 0.1),
      centre + const Offset(radius * 0.05, radius * 0.6),
      cut,
    );
  }
}
