import 'package:flutter/material.dart';

import '../battle/battle_config.dart';
import '../battle/castle_design.dart';

class CastleLook {
  const CastleLook._();

  static const Color groundColour = Color(0xFF3A3A4A);

  static const Color stoneColour = Color(0xFF8A8A91);
  static const Color stepColour = Color(0xFFB4B4BC);
  static const Color timberColour = Color(0xFF6B4A2A);

  static const Color crackColour = Color(0xFF2B2B33);

  static const Color emberColour = Color(0xFFE2622A);
  static const Color flameColour = Color(0xFFF2C14E);

  static const Color charColour = Color(0xFF17171B);

  static const double ruinedWallGapShare = 0.7;

  static void drawWall(
    Canvas canvas, {
    required Rect stone,
    required CastleSide side,
    required CastleDamageStage stage,
  }) {
    final isUpright = side.isUpright;
    canvas.drawRect(stone, Paint()..color = stoneColour);

    if (stage == CastleDamageStage.whole) {
      return;
    }

    _drawCracks(canvas, stone, isUpright);
    _biteOutPieces(canvas, stone, isUpright);

    if (stage == CastleDamageStage.damaged) {
      _drawFire(canvas, stone, isUpright);
      return;
    }

    _drawChar(canvas, stone, isUpright);
    final gap = _along(
      stone,
      isUpright,
      (1 - ruinedWallGapShare) / 2,
      (1 + ruinedWallGapShare) / 2,
    );
    canvas.drawRect(gap, Paint()..color = groundColour);
    _drawBrokenEdges(canvas, gap, isUpright);
  }

  static void drawGate(
    Canvas canvas, {
    required Rect timber,
    required CastleSide side,
    required CastleDamageStage stage,
  }) {
    final isUpright = side.isUpright;

    if (stage == CastleDamageStage.ruined) {
      canvas.drawRect(timber, Paint()..color = groundColour);
      _drawBrokenEdges(canvas, timber, isUpright);
      _drawChar(canvas, timber, isUpright);
      return;
    }

    canvas.drawRect(timber, Paint()..color = timberColour);
    if (stage == CastleDamageStage.whole) {
      return;
    }

    _drawCracks(canvas, timber, isUpright);
    _biteOutPieces(canvas, timber, isUpright);
    _drawFire(canvas, timber, isUpright);
  }

  static void drawStairway(
    Canvas canvas, {
    required Rect steps,
    required CastleSide side,
  }) {
    canvas.drawRect(steps, Paint()..color = stoneColour);

    final step = Paint()
      ..color = stepColour
      ..strokeWidth = 1.5;
    const count = 4;
    for (var i = 1; i < count; i++) {
      final along = i / count;
      if (side.isUpright) {
        final x = steps.left + steps.width * along;
        canvas.drawLine(Offset(x, steps.top), Offset(x, steps.bottom), step);
      } else {
        final y = steps.top + steps.height * along;
        canvas.drawLine(Offset(steps.left, y), Offset(steps.right, y), step);
      }
    }
  }

  static Rect _along(Rect bar, bool isUpright, double from, double to) {
    if (isUpright) {
      return Rect.fromLTRB(
        bar.left,
        bar.top + bar.height * from,
        bar.right,
        bar.top + bar.height * to,
      );
    }
    return Rect.fromLTRB(
      bar.left + bar.width * from,
      bar.top,
      bar.left + bar.width * to,
      bar.bottom,
    );
  }

  static void _drawCracks(Canvas canvas, Rect bar, bool isUpright) {
    final crack = Paint()
      ..color = crackColour
      ..strokeWidth = 1.5;
    for (final along in <double>[0.18, 0.37, 0.63, 0.82]) {
      final line = _along(bar, isUpright, along, along);
      canvas.drawLine(
        line.topLeft,
        isUpright ? line.topRight : line.bottomLeft,
        crack,
      );
    }
  }

  static void _biteOutPieces(Canvas canvas, Rect bar, bool isUpright) {
    final shadow = Paint()..color = crackColour;
    final bite = (isUpright ? bar.width : bar.height) * 0.4;

    for (final piece in <List<double>>[
      <double>[0.26, 0.34, 0],
      <double>[0.58, 0.68, 1],
    ]) {
      final slice = _along(bar, isUpright, piece[0], piece[1]);
      final fromFarEdge = piece[2] == 1;
      canvas.drawRect(
        isUpright
            ? Rect.fromLTRB(
                fromFarEdge ? slice.right - bite : slice.left,
                slice.top,
                fromFarEdge ? slice.right : slice.left + bite,
                slice.bottom,
              )
            : Rect.fromLTRB(
                slice.left,
                fromFarEdge ? slice.bottom - bite : slice.top,
                slice.right,
                fromFarEdge ? slice.bottom : slice.top + bite,
              ),
        shadow,
      );
    }
  }

  static void _drawFire(Canvas canvas, Rect bar, bool isUpright) {
    for (final along in <double>[0.3, 0.72]) {
      final spot = _along(bar, isUpright, along, along).center;
      canvas.drawCircle(spot, 4, Paint()..color = emberColour);
      canvas.drawCircle(spot, 2, Paint()..color = flameColour);
    }
  }

  static void _drawChar(Canvas canvas, Rect bar, bool isUpright) {
    for (final along in <double>[0.3, 0.72]) {
      final spot = _along(bar, isUpright, along, along).center;
      canvas.drawCircle(spot, 4, Paint()..color = charColour);
    }
  }

  static void _drawBrokenEdges(Canvas canvas, Rect hole, bool isUpright) {
    final stub = Paint()..color = charColour;
    final deep = (isUpright ? hole.height : hole.width) * 0.12;
    canvas.drawRect(
      isUpright
          ? Rect.fromLTRB(hole.left, hole.top, hole.right, hole.top + deep)
          : Rect.fromLTRB(hole.left, hole.top, hole.left + deep, hole.bottom),
      stub,
    );
    canvas.drawRect(
      isUpright
          ? Rect.fromLTRB(
              hole.left,
              hole.bottom - deep,
              hole.right,
              hole.bottom,
            )
          : Rect.fromLTRB(hole.right - deep, hole.top, hole.right, hole.bottom),
      stub,
    );
  }
}
