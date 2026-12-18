library;

import '../army/army_group.dart';
import '../army/unit_type.dart';
import 'battle_config.dart';
import 'battle_state.dart';
import 'deployment_state.dart';

const Map<UnitType, int> debugBattleArmy = <UnitType, int>{
  UnitType.infantry: 3,
  UnitType.archer: 2,
  UnitType.cavalry: 1,
};

const int debugBattleSeconds = 300;

const int debugBattleCampaign = 1;

BattleState buildDebugBattle() {
  final army = <ArmyGroup>[
    for (final entry in debugBattleArmy.entries)
      ArmyGroup(unit: entry.key, quantity: entry.value),
  ];
  return BattleState.fromDeployment(
    player: DeploymentState.fromArmy(army: army, role: BattleRole.offense),
    enemy: DeploymentState.fromArmy(army: army, role: BattleRole.defense),
    startingSeconds: debugBattleSeconds,
    campaign: debugBattleCampaign,
  );
}
