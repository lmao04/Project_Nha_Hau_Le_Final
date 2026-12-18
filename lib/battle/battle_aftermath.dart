import '../army/army_group.dart';
import '../army/roster_unit.dart';
import '../army/unit_type.dart';
import 'battle_config.dart';
import 'battle_state.dart';

int survivorHealthPercent(double health) {
  final percent = health.floor();
  return percent.clamp(1, ArmyGroup.fullHealthPercent);
}

class BattleAftermath {
  const BattleAftermath({required this.healthLeft, required this.lost});

  static const BattleAftermath none = BattleAftermath(
    healthLeft: <int, int>{},
    lost: <int>{},
  );

  final Map<int, int> healthLeft;

  final Set<int> lost;

  @override
  String toString() =>
      'BattleAftermath(${healthLeft.length} back, ${lost.length} lost)';
}

BattleAftermath aftermathOf(
  BattleState battle,
  BattleRole side, {
  required List<RosterUnit> owned,
}) {
  final fought = battle.wentIntoBattle(side);
  final healthLeft = <int, int>{};
  final lost = <int>{};

  final laddersOut = owned
      .where((one) => one.type == UnitType.ladder && fought.contains(one.id))
      .toList();
  var laddersBack = _laddersStillInHand(battle, side);
  for (final ladder in laddersOut) {
    if (laddersBack > 0) {
      laddersBack--;
      healthLeft[ladder.id] = ArmyGroup.fullHealthPercent;
    } else {
      lost.add(ladder.id);
    }
  }

  for (final one in owned) {
    if (one.type == UnitType.ladder || !fought.contains(one.id)) {
      continue;
    }
    final onTheField = battle.unitById(one.id);
    if (onTheField != null && !onTheField.isDestroyed) {
      healthLeft[one.id] = survivorHealthPercent(onTheField.health);
    } else {
      lost.add(one.id);
    }
  }

  return BattleAftermath(healthLeft: healthLeft, lost: lost);
}

int _laddersStillInHand(BattleState battle, BattleRole side) {
  var home = 0;
  for (final unit in battle.units) {
    if (unit.side != side || unit.isDestroyed) {
      continue;
    }
    home += unit.laddersCarried;
    if (unit.type == UnitType.ladder && !unit.isRaisedLadder) {
      home++;
    }
  }
  return home;
}
