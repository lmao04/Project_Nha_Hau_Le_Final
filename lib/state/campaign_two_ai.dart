import 'dart:math';

import '../army/army_group.dart';
import '../army/army_roster.dart';
import '../army/roster_unit.dart';
import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import '../battle/battle_aftermath.dart';
import '../battle/campaign_ai.dart';
import 'enemy_ai.dart';

class CampaignTwoAi implements EnemyAi {
  CampaignTwoAi({Random? random}) : _random = random ?? Random();

  final Random _random;

  int get gold => _gold;
  int _gold = 0;

  List<ArmyGroup> get garrison => _garrison.groups;
  final ArmyRoster _garrison = ArmyRoster();

  @override
  List<ArmyGroup> get attackForce => _attackForce.groups;
  final ArmyRoster _attackForce = ArmyRoster();

  int garrisonCountOf(UnitType unit) => _garrison.countOf(unit);

  int attackForceCountOf(UnitType unit) => _attackForce.countOf(unit);

  @override
  List<ArmyGroup> get homeArmy {
    final home = ArmyRoster()..replaceWith(_garrison.groups);
    for (final group in _attackForce.groups) {
      home.add(group.unit, group.quantity, healthPercent: group.healthPercent);
    }
    return home.groups;
  }

  @override
  Map<UnitType, int> get homeRoster {
    final home = ArmyRoster()..replaceWith(homeArmy);
    return home.asRoster;
  }

  int get onagersBuilt => _onagersBuilt;
  int _onagersBuilt = 0;

  @override
  int get attacksLaunched => _attacksLaunched;
  int _attacksLaunched = 0;

  @override
  int get dayLastTaken => _dayLastTaken;
  int _dayLastTaken = 0;

  List<UnitType> get extraUnitsRolled => List<UnitType>.unmodifiable(_extras);
  final List<UnitType> _extras = <UnitType>[];

  bool isAttackDay(int day) => isCampaignTwoAttackDay(day);

  @override
  bool startDay(
    int day, {
    int playerUnits = 0,
    Map<UnitType, int> playerRoster = const <UnitType, int>{},
  }) {
    if (day <= _dayLastTaken) {
      return false;
    }
    _dayLastTaken = day;

    _gold += campaignTwoDailyGold;
    _spendOn(day);

    if (!isAttackDay(day)) {
      return false;
    }
    if (_attackForce.isEmpty) {
      return false;
    }
    _attacksLaunched++;
    return true;
  }

  void _spendOn(int day) {
    if (day >= campaignTwoFirstAttackDay) {
      _buyTowards(_garrison, campaignTwoGarrison);
    }
    _buyTowards(
      _attackForce,
      plannedForceFor(campaignTwoAttackDayOnOrAfter(day)),
    );
  }

  void _buyTowards(ArmyRoster army, Map<UnitType, int> target) {
    for (final type in UnitType.values) {
      var missing = (target[type] ?? 0) - army.countOf(type);
      while (missing > 0 && _mayBuild(type) && _gold >= priceOf(type)) {
        _gold -= priceOf(type);
        army.add(type, 1);
        if (type == UnitType.onager) {
          _onagersBuilt++;
        }
        missing--;
      }
    }
  }

  bool _mayBuild(UnitType type) =>
      type != UnitType.onager || _onagersBuilt < campaignTwoOnagerLimit;

  Map<UnitType, int> plannedForceFor(int day) {
    final attack = campaignTwoAttackNumberOn(day);
    final force = Map<UnitType, int>.of(campaignTwoAttackBaseForce);
    for (final extra in extraUnitsForAttack(attack)) {
      force[extra] = (force[extra] ?? 0) + 1;
    }
    if (attack >= campaignTwoOnagerFromAttack) {
      force[UnitType.onager] = campaignTwoOnagerLimit;
    }
    return force;
  }

  List<UnitType> extraUnitsForAttack(int attack) {
    final wanted = attack - 1;
    while (_extras.length < wanted) {
      _extras.add(
        campaignTwoExtraUnitChoices[_random.nextInt(
          campaignTwoExtraUnitChoices.length,
        )],
      );
    }
    return List<UnitType>.unmodifiable(_extras.take(wanted));
  }

  @override
  void recordAttackSurvivors(Iterable<ArmyGroup> survivors) {
    _attackForce.replaceWith(survivors);
  }

  @override
  List<RosterUnit> get homeArmyUnits => <RosterUnit>[
    ..._garrison.units,
    ..._attackForce.units,
  ];

  @override
  void recordDefenceResult(BattleAftermath aftermath) {
    for (final army in <ArmyRoster>[_garrison, _attackForce]) {
      army.applyBattleResult(
        healthLeft: aftermath.healthLeft,
        lost: aftermath.lost,
      );
    }
  }
}
