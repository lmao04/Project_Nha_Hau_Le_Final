import 'dart:ui';

import 'battle_unit.dart';
import 'path_config.dart';
import 'path_finder.dart';

void followPathRoute(BattleUnit unit, PathRoute route) {
  if (route.isEmpty) {
    unit.stopWalking();
    return;
  }
  final corners = route.points;
  unit.followRoute(corners.take(corners.length - 1));
  unit.target = corners.last;
  unit.isClimbing = route.usesWallTop;
  unit.secondsWithoutProgress = 0;
}

double secondsStuckAfterMoving(
  BattleUnit unit,
  Offset movedFrom,
  double seconds,
) {
  if ((unit.position - movedFrom).distance > pathProgressTolerance) {
    return 0;
  }
  return unit.secondsWithoutProgress + seconds;
}

bool hasGivenUpWalking(BattleUnit unit) =>
    unit.secondsWithoutProgress >= pathStuckSeconds;
