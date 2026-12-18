import 'package:flutter/foundation.dart';

import '../army/army_group.dart';
import '../army/army_roster.dart';
import '../army/roster_unit.dart';
import '../battle/battle_aftermath.dart';
import '../army/unit_prices.dart';
import '../army/unit_type.dart';

class GameState extends ChangeNotifier {
  GameState();

  GameState.newCampaign({int campaign = firstCampaign}) {
    _gold = startingGold;
    _roster.addAll(startingArmyFor(campaign));
  }

  static const int earnGoldAttemptsPerDay = 2;

  static const int startingGold = 200;

  static const int firstCampaign = 1;

  static const Map<int, Map<UnitType, int>> startingArmyByCampaign =
      <int, Map<UnitType, int>>{
        1: <UnitType, int>{UnitType.archer: 1},
        2: <UnitType, int>{UnitType.archer: 1},
        3: <UnitType, int>{UnitType.archer: 2, UnitType.infantry: 1},
      };

  static Map<UnitType, int> startingArmyFor(int campaign) =>
      startingArmyByCampaign[campaign] ??
      startingArmyByCampaign[firstCampaign]!;

  int get day => _day;
  int _day = 1;

  int get gold => _gold;
  int _gold = 0;

  int get earnGoldAttemptsLeft => _earnGoldAttemptsLeft;
  int _earnGoldAttemptsLeft = earnGoldAttemptsPerDay;

  bool get canEarnGold => _earnGoldAttemptsLeft > 0;

  bool get hasRetreatedToday => _hasRetreatedToday;
  bool _hasRetreatedToday = false;

  void noteRetreat() {
    if (_hasRetreatedToday) {
      return;
    }
    _hasRetreatedToday = true;
    notifyListeners();
  }

  void advanceToNextDay() {
    _day++;
    _earnGoldAttemptsLeft = earnGoldAttemptsPerDay;
    _hasRetreatedToday = false;
    notifyListeners();
  }

  bool useEarnGoldAttempt() {
    if (!canEarnGold) {
      return false;
    }
    _earnGoldAttemptsLeft--;
    notifyListeners();
    return true;
  }

  void addGold(int amount) {
    assert(
      amount >= 0,
      'addGold is for earning; spending needs its own method.',
    );
    if (amount <= 0) {
      return;
    }
    _gold += amount;
    notifyListeners();
  }

  List<RosterUnit> get armyUnits => _roster.units;

  void applyBattleResult(BattleAftermath aftermath) {
    _roster.applyBattleResult(
      healthLeft: aftermath.healthLeft,
      lost: aftermath.lost,
    );
  }

  List<ArmyGroup> get army => _roster.groups;
  final ArmyRoster _roster = ArmyRoster();

  bool get hasArmy => _roster.isNotEmpty;

  int get totalUnits => _roster.totalUnits;

  int get totalTroops => _roster.totalTroops;

  int countOf(UnitType unit) => _roster.countOf(unit);

  Map<UnitType, int> get roster => _roster.asRoster;

  int healEveryUnit() {
    final healed = _roster.healEveryUnit();
    if (healed > 0) {
      notifyListeners();
    }
    return healed;
  }

  bool buyUnits(Map<UnitType, int> purchase) {
    final total = totalPriceOf(purchase);
    if (total <= 0 || total > _gold) {
      return false;
    }
    _gold -= total;
    _roster.addAll(purchase);
    notifyListeners();
    return true;
  }
}
