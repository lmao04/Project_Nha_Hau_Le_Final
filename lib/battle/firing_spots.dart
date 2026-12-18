import 'dart:math';
import 'dart:ui';

List<Offset> firingSpotsAround({
  required Offset target,
  required Offset from,
  required double standoff,
  required int howMany,
}) {
  final away = from - target;
  final distance = away.distance;
  final straight = distance == 0 ? const Offset(-1, 0) : away / distance;

  final spots = <Offset>[target + straight * standoff];
  if (howMany <= 1) {
    return spots;
  }

  final step = 2 * pi / howMany;
  for (var i = 1; i <= howMany ~/ 2; i++) {
    for (final way in <double>[1, -1]) {
      final turned = _turn(straight, step * i * way);
      final spot = target + turned * standoff;
      if (!spots.contains(spot)) {
        spots.add(spot);
      }
    }
  }
  return spots;
}

Offset _turn(Offset step, double radians) {
  final cosine = cos(radians);
  final sine = sin(radians);
  return Offset(
    step.dx * cosine - step.dy * sine,
    step.dx * sine + step.dy * cosine,
  );
}
