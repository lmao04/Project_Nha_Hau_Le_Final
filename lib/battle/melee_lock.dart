import 'dart:math';
import 'dart:ui';

import 'battle_config.dart';

Offset cloudBetween(Offset here, Offset there) =>
    Offset.lerp(here, there, 0.5)!;

Offset? breakOffDirection(Offset unitAt, List<Offset> clouds) {
  if (clouds.isEmpty) {
    return null;
  }
  var total = Offset.zero;
  for (final cloud in clouds) {
    final back = unitAt - cloud;
    final length = back.distance;
    if (length <= 0) {
      continue;
    }
    total += back / length;
  }
  final length = total.distance;
  return length <= 0 ? Offset.zero : total / length;
}

final double meleeBreakOffHalfAngle = meleeBreakOffHalfAngleDegrees * pi / 180;

final double _leastCosine = cos(meleeBreakOffHalfAngle);

const double _rounding = 1e-9;

bool breaksOffTheMelee(Offset away, Offset heading) {
  final awayLength = away.distance;
  final headingLength = heading.distance;
  if (awayLength <= 0 || headingLength <= 0) {
    return false;
  }
  final cosine =
      (away.dx * heading.dx + away.dy * heading.dy) /
      (awayLength * headingLength);
  return cosine + _rounding >= _leastCosine;
}
