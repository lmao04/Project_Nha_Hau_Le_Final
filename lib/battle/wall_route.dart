import 'dart:math';
import 'dart:ui';

import 'castle_design.dart';

class WallTopLoop {
  WallTopLoop.of(CastleRing ring)
    : walkway = ring.footprint.deflate(ring.thickness / 2);

  final Rect walkway;

  static const double _tolerance = 0.001;

  List<Offset> get corners => <Offset>[
    walkway.topLeft,
    walkway.topRight,
    walkway.bottomRight,
    walkway.bottomLeft,
  ];

  double get length => 2 * (walkway.width + walkway.height);

  Offset nearestOn(Offset point) {
    final x = point.dx.clamp(walkway.left, walkway.right);
    final y = point.dy.clamp(walkway.top, walkway.bottom);
    final toLeft = x - walkway.left;
    final toRight = walkway.right - x;
    final toTop = y - walkway.top;
    final toBottom = walkway.bottom - y;

    final nearest = <double>[toLeft, toRight, toTop, toBottom].reduce(min);
    if (nearest == toTop) {
      return Offset(x, walkway.top);
    }
    if (nearest == toBottom) {
      return Offset(x, walkway.bottom);
    }
    if (nearest == toLeft) {
      return Offset(walkway.left, y);
    }
    return Offset(walkway.right, y);
  }

  List<Offset> cornersBetween(Offset from, Offset to) {
    final start = _distanceRound(nearestOn(from));
    final finish = _distanceRound(nearestOn(to));

    final clockwise = (finish - start + length) % length;
    final goClockwise = clockwise <= length - clockwise;
    final span = goClockwise ? clockwise : length - clockwise;

    final turns = <({double away, Offset corner})>[];
    for (final corner in corners) {
      final at = _distanceRound(corner);
      final away = goClockwise
          ? (at - start + length) % length
          : (start - at + length) % length;
      if (away > _tolerance && away < span - _tolerance) {
        turns.add((away: away, corner: corner));
      }
    }
    turns.sort((a, b) => a.away.compareTo(b.away));
    return turns.map((turn) => turn.corner).toList();
  }

  double _distanceRound(Offset on) {
    final across = walkway.width;
    final down = walkway.height;

    if ((on.dy - walkway.top).abs() <= _tolerance) {
      return (on.dx - walkway.left).clamp(0.0, across);
    }
    if ((on.dx - walkway.right).abs() <= _tolerance) {
      return across + (on.dy - walkway.top).clamp(0.0, down);
    }
    if ((on.dy - walkway.bottom).abs() <= _tolerance) {
      return across + down + (walkway.right - on.dx).clamp(0.0, across);
    }
    return 2 * across + down + (walkway.bottom - on.dy).clamp(0.0, down);
  }
}
