import '../army/unit_type.dart';
import 'battle_config.dart';
import 'castle_design.dart';

BattleRole playerBattleRole = BattleRole.offense;

bool get playerIsDefending => playerBattleRole == BattleRole.defense;

BattleRole get attackerBattleRole =>
    playerIsDefending ? BattleRole.offense : BattleRole.defense;

CastleSide get attackerComesFrom =>
    playerIsDefending ? CastleSide.east : CastleSide.west;

const Map<UnitType, int> placeholderAttackerRoster = <UnitType, int>{
  UnitType.infantry: 5,
  UnitType.archer: 4,
  UnitType.cavalry: 2,
  UnitType.onager: 1,
  UnitType.ladder: 2,
};
