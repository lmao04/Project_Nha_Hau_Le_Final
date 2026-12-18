import '../army/army_group.dart';
import '../army/roster_unit.dart';
import '../army/unit_type.dart';
import '../battle/battle_aftermath.dart';
import 'campaign_three_ai.dart';
import 'campaign_two_ai.dart';

abstract class EnemyAi {
  bool startDay(
    int day, {
    int playerUnits = 0,
    Map<UnitType, int> playerRoster = const <UnitType, int>{},
  });

  int get dayLastTaken;

  int get attacksLaunched;

  List<ArmyGroup> get attackForce;

  List<ArmyGroup> get homeArmy;

  Map<UnitType, int> get homeRoster;

  void recordAttackSurvivors(Iterable<ArmyGroup> survivors);

  List<RosterUnit> get homeArmyUnits;

  void recordDefenceResult(BattleAftermath aftermath);
}

EnemyAi? enemyAiFor(int campaign) {
  switch (campaign) {
    case 2:
      return CampaignTwoAi();
    case 3:
      return CampaignThreeAi();
    default:
      return null;
  }
}
