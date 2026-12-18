import '../army/army_group.dart';
import '../army/army_roster.dart';
import '../army/roster_unit.dart';
import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import '../battle/battle_aftermath.dart';
import '../battle/campaign_ai.dart';
import 'enemy_ai.dart';

class CampaignThreeAi implements EnemyAi {
  CampaignThreeAi() {
    _garrison.addAll(campaignThreeGarrison);
    _attackForce.addAll(campaignThreeOpeningForce);
  }

  int get gold => _gold;
  int _gold = 0;

  List<ArmyGroup> get garrison => _garrison.groups;
  final ArmyRoster _garrison = ArmyRoster();

  int garrisonCountOf(UnitType unit) => _garrison.countOf(unit);

  @override
  List<ArmyGroup> get attackForce => _attackForce.groups;
  final ArmyRoster _attackForce = ArmyRoster();

  int attackForceCountOf(UnitType unit) => _attackForce.countOf(unit);

  @override
  int get dayLastTaken => _dayLastTaken;
  int _dayLastTaken = 0;

  @override
  int get attacksLaunched => _attacksLaunched;
  int _attacksLaunched = 0;

  int get dayOfLastAttack => _dayOfLastAttack;
  int _dayOfLastAttack = 0;

  int get onagersOwned =>
      _garrison.countOf(UnitType.onager) +
      _attackForce.countOf(UnitType.onager);

  int get attackTroopCount => campaignThreeAttackBuildOrder.fold(
    0,
    (total, type) => total + _attackForce.countOf(type),
  );

  int get onagersNeededNext => campaignThreeOnagersForOffense(_attacksLaunched);

  bool get hasItsOnagers => onagersOwned >= onagersNeededNext;

  int leadNeededOn(int day) =>
      campaignThreeLeadNeededOn(day, lastAttackDay: _dayOfLastAttack);

  int troopsNeededOn(int day, {required int playerUnits}) =>
      campaignThreeTroopsNeededOn(
        day,
        playerUnits: playerUnits,
        lastAttackDay: _dayOfLastAttack,
      );

  UnitType? get playerMostNumerousTroop => _playerMostNumerousTroop;
  UnitType? _playerMostNumerousTroop;

  UnitType? get counterUnitBeingBuilt {
    final mostNumerous = _playerMostNumerousTroop;
    return mostNumerous == null ? null : counterTo(mostNumerous);
  }

  bool isScriptedAttackDay(int day) => day == campaignThreeScriptedAttackDay;

  bool get _scriptHasMarched => _attacksLaunched >= 1;

  bool isReadyToAttack(int day, {required int playerUnits}) =>
      hasItsOnagers &&
      attackTroopCount >= troopsNeededOn(day, playerUnits: playerUnits);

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

    _playerMostNumerousTroop = campaignThreeMostNumerousTroop(playerRoster);

    _gold += campaignThreeDailyGold;
    _spend(day, playerUnits: playerUnits, playerRoster: playerRoster);

    if (isScriptedAttackDay(day)) {
      return _march(day, takeTheOnagers: false);
    }
    if (!_scriptHasMarched || !isReadyToAttack(day, playerUnits: playerUnits)) {
      return false;
    }
    return _march(day, takeTheOnagers: true);
  }

  bool _march(int day, {required bool takeTheOnagers}) {
    if (_attackForce.isEmpty) {
      return false;
    }
    if (takeTheOnagers) {
      for (final group in _garrison.takeAll(UnitType.onager)) {
        _attackForce.add(
          group.unit,
          group.quantity,
          healthPercent: group.healthPercent,
        );
      }
    }
    _attacksLaunched++;
    _dayOfLastAttack = day;
    return true;
  }

  void _spend(
    int day, {
    required int playerUnits,
    required Map<UnitType, int> playerRoster,
  }) {
    _buyTowards(_garrison, campaignThreeGarrisonTarget);
    _buyOnagers();
    _buildBaseAttackForce(day, playerUnits: playerUnits);
    _buildCounterUnits(playerRoster);
  }

  void _buyTowards(ArmyRoster army, Map<UnitType, int> target) {
    for (final type in UnitType.values) {
      var missing = (target[type] ?? 0) - army.countOf(type);
      while (missing > 0 && _gold >= priceOf(type)) {
        _gold -= priceOf(type);
        army.add(type, 1);
        missing--;
      }
    }
  }

  void _buyOnagers() {
    final wanted = campaignThreeOnagersWantedForOffense(_attacksLaunched);
    while (onagersOwned < wanted && _gold >= priceOf(UnitType.onager)) {
      _gold -= priceOf(UnitType.onager);
      _attackForce.add(UnitType.onager, 1);
    }
  }

  void _buildBaseAttackForce(int day, {required int playerUnits}) {
    if (!_scriptHasMarched) {
      return;
    }
    final wanted = troopsNeededOn(day, playerUnits: playerUnits);
    while (attackTroopCount < wanted) {
      final next = _nextTypeToBuy();
      if (next == null) {
        return;
      }
      _gold -= priceOf(next);
      _attackForce.add(next, 1);
    }
  }

  void _buildCounterUnits(Map<UnitType, int> playerRoster) {
    if (!_scriptHasMarched) {
      return;
    }
    final budget = campaignThreeCounterBudget(
      _gold,
      playerRoster: playerRoster,
    );
    budget.forEach((type, slice) {
      var toSpend = slice;
      while (toSpend >= priceOf(type)) {
        toSpend -= priceOf(type);
        _gold -= priceOf(type);
        _attackForce.add(type, 1);
      }
    });
  }

  UnitType? _nextTypeToBuy() {
    UnitType? fewest;
    for (final type in campaignThreeAttackBuildOrder) {
      if (_gold < priceOf(type)) {
        continue;
      }
      if (fewest == null ||
          _attackForce.countOf(type) < _attackForce.countOf(fewest)) {
        fewest = type;
      }
    }
    return fewest;
  }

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
