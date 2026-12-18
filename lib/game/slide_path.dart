import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';

enum SlideDirection {
  north('N', -pi / 2),
  northEast('NE', -pi / 4),
  east('E', 0),
  southEast('SE', pi / 4),
  south('S', pi / 2),
  southWest('SW', 3 * pi / 4),
  west('W', pi),
  northWest('NW', -3 * pi / 4);

  const SlideDirection(this.label, this.angle);

  final String label;

  final double angle;
}

enum SlideShape { straight, curved }

class SlidePath {
  static const double length = 315;

  static const double curveTurn = pi / 4;

  static const int steps = 24;

  SlidePath({
    required this.direction,
    required this.shape,
    this.bendClockwise = true,
  }) : points = _buildPoints(direction, shape, bendClockwise);

  factory SlidePath.random(Random random) {
    return SlidePath(
      direction:
          SlideDirection.values[random.nextInt(SlideDirection.values.length)],
      shape: SlideShape.values[random.nextInt(SlideShape.values.length)],
      bendClockwise: random.nextBool(),
    );
  }

  final SlideDirection direction;

  final SlideShape shape;

  final bool bendClockwise;

  final List<Vector2> points;

  double get endAngle {
    if (shape == SlideShape.straight) {
      return direction.angle;
    }
    return direction.angle + (bendClockwise ? curveTurn : -curveTurn);
  }

  String get label {
    if (shape == SlideShape.straight) {
      return direction.label;
    }
    return '${direction.label} curving to ${neighbour.label}';
  }

  SlideDirection get neighbour {
    if (shape == SlideShape.straight) {
      return direction;
    }
    final all = SlideDirection.values;
    final step = bendClockwise ? 1 : -1;
    return all[(direction.index + step + all.length) % all.length];
  }

  List<Vector2> get checkpoints => <Vector2>[
    points[steps ~/ 4],
    points[steps ~/ 2],
    points[steps * 3 ~/ 4],
    points[steps],
  ];

  Rect get bounds {
    var left = points.first.x;
    var right = points.first.x;
    var top = points.first.y;
    var bottom = points.first.y;
    for (final point in points) {
      left = min(left, point.x);
      right = max(right, point.x);
      top = min(top, point.y);
      bottom = max(bottom, point.y);
    }
    return Rect.fromLTRB(left, top, right, bottom);
  }

  static List<Vector2> _buildPoints(
    SlideDirection direction,
    SlideShape shape,
    bool bendClockwise,
  ) {
    final totalTurn = shape == SlideShape.curved
        ? (bendClockwise ? curveTurn : -curveTurn)
        : 0.0;
    final stepLength = length / steps;
    final turnPerStep = totalTurn / steps;

    var heading = direction.angle;
    var position = Vector2.zero();
    final points = <Vector2>[position.clone()];

    for (var i = 0; i < steps; i++) {
      heading += turnPerStep;
      position += Vector2(cos(heading), sin(heading)) * stepLength;
      points.add(position.clone());
    }
    return points;
  }
}
