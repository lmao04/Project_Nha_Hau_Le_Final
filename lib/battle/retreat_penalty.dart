import 'dart:math';

import 'battle_config.dart';
import 'battle_unit.dart';

class RetreatLosses {
  const RetreatLosses({
    required this.caught,
    required this.destroyed,
    required this.hurt,
  });

  final int caught;

  final int destroyed;

  final int hurt;

  static const RetreatLosses none = RetreatLosses(
    caught: 0,
    destroyed: 0,
    hurt: 0,
  );

  @override
  String toString() =>
      'RetreatLosses($caught caught: $destroyed destroyed, $hurt hurt)';
}

List<BattleUnit> unitsCaughtByRetreat(List<BattleUnit> onField, Random random) {
  final toDrawFrom = onField.toList();
  final wanted = min(
    retreatAttritionCount(toDrawFrom.length),
    toDrawFrom.length,
  );

  final caught = <BattleUnit>[];
  for (var drawn = 0; drawn < wanted; drawn++) {
    caught.add(toDrawFrom.removeAt(random.nextInt(toDrawFrom.length)));
  }
  return caught;
}

bool applyRetreatTo(BattleUnit unit) {
  unit.health = healthAfterRetreat(unit.health);
  if (isDestroyedByRetreat(unit.health)) {
    unit.health = 0;
    return true;
  }
  return false;
}

bool applySmallArmyRetreatTo(BattleUnit unit) {
  unit.health = healthAfterSmallArmyRetreat(unit.health);
  return unit.isDestroyed;
}
