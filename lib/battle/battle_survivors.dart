import '../army/army_group.dart';
import '../army/army_roster.dart';
import '../army/unit_type.dart';
import 'battle_aftermath.dart';
import 'battle_config.dart';
import 'battle_state.dart';

export 'battle_aftermath.dart' show survivorHealthPercent;

List<ArmyGroup> survivorsOf(BattleState battle, BattleRole side) {
  final survivors = ArmyRoster();

  for (final unit in battle.units) {
    if (unit.side != side || unit.isDestroyed) {
      continue;
    }
    survivors.add(
      unit.type,
      1,
      healthPercent: survivorHealthPercent(unit.health),
    );
    survivors.add(UnitType.ladder, unit.laddersCarried);
  }

  for (final waiting in battle.reserveOf(side)) {
    survivors.add(waiting.type, 1, healthPercent: waiting.healthPercent);
  }

  return survivors.groups;
}
