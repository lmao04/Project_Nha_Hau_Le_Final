import 'dart:ui';

import 'attacker_ai_config.dart';

int sallyCommitCount(int meleeCount) {
  if (meleeCount <= 0) {
    return 0;
  }
  final wanted = (meleeCount * sallyCommitNumerator / sallyCommitDenominator)
      .round();
  final atLeast = (meleeCount / 2).ceil();
  final atMost = (meleeCount * 3 / 4).floor();
  if (atMost < atLeast) {
    return meleeCount;
  }
  return wanted.clamp(atLeast, atMost);
}

Offset stepAwayFrom({required Offset here, required Offset threat}) {
  final gap = here - threat;
  final length = gap.distance;
  return length <= 0 ? const Offset(1, 0) : gap / length;
}

Offset retreatSpot({
  required Offset here,
  required Offset threat,
  required double distance,
  double sidestep = 0,
}) {
  final away = stepAwayFrom(here: here, threat: threat);
  final sideways = Offset(-away.dy, away.dx);
  return here + away * distance + sideways * sidestep;
}

Offset encircleSpot({
  required Offset target,
  required Offset escapingTowards,
  required double standoff,
  int index = 0,
  int ofTotal = 1,
}) {
  final towardsHome = stepAwayFrom(here: escapingTowards, threat: target);
  final sideways = Offset(-towardsHome.dy, towardsHome.dx);
  final place = ofTotal <= 1 ? 0.0 : (index - (ofTotal - 1) / 2);
  return target + towardsHome * standoff + sideways * (place * standoff / 2);
}

bool isStillChasing({
  required Offset wasAt,
  required Offset isAt,
  required Offset towards,
}) {
  final before = (towards - wasAt).distance;
  final now = (towards - isAt).distance;
  return before - now > stillChasingSlack;
}
