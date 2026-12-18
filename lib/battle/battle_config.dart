import '../army/unit_type.dart';

enum BattleRole { offense, defense }

class MapSize {
  const MapSize({required this.width, required this.height});

  final double width;

  final double height;

  double get area => width * height;
}

const MapSize originalMapSize = MapSize(width: 760, height: 248);

class MapStretch {
  const MapStretch({required this.width, required this.height});

  final double width;

  final double height;

  MapSize get size => MapSize(
    width: originalMapSize.width * width,
    height: originalMapSize.height * height,
  );
}

const Map<int, MapStretch> mapStretchByCampaign = <int, MapStretch>{
  1: MapStretch(width: 1.5, height: 1.0),
  2: MapStretch(width: 2.0, height: 1.2),
  3: MapStretch(width: 2.2, height: 1.5),
};

const MapStretch defaultMapStretch = MapStretch(width: 1.5, height: 1.0);

MapStretch mapStretchFor(int campaign) =>
    mapStretchByCampaign[campaign] ?? defaultMapStretch;

MapSize mapSizeFor(int campaign) => mapStretchFor(campaign).size;

const double attackerZoneFraction = 1 / 5;

const int shortBattleSeconds = 5 * 60;

const int longBattleSeconds = 8 * 60;

const Map<int, int> offenceBattleSecondsByCampaign = <int, int>{
  1: shortBattleSeconds,
  2: shortBattleSeconds,
  3: longBattleSeconds,
};

const Map<int, int> defenceBattleSecondsByCampaign = <int, int>{
  1: shortBattleSeconds,
  2: shortBattleSeconds,
  3: shortBattleSeconds,
};

const int defaultBattleSeconds = shortBattleSeconds;

int battleSeconds({required int campaign, required BattleRole role}) {
  final table = role == BattleRole.offense
      ? offenceBattleSecondsByCampaign
      : defenceBattleSecondsByCampaign;
  return table[campaign] ?? defaultBattleSeconds;
}

String formatBattleClock(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = (seconds % 60).toString().padLeft(2, '0');
  return '$minutes:$rest';
}

const int wallArcherCapacity = 4;

const int deploymentUnitCap = 12;

bool usesDeploymentSlot(UnitType unit) => unit != UnitType.ladder;

const Map<UnitType, int> placeholderEnemyRoster = <UnitType, int>{
  UnitType.archer: 8,
  UnitType.infantry: 2,
  UnitType.cavalry: 1,
  UnitType.onager: 1,
};

int totalUnitsIn(Map<UnitType, int> roster) {
  var total = 0;
  for (final count in roster.values) {
    total += count;
  }
  return total;
}

const int outnumberTheEnemyBy = 1;

bool playerArmyIsLower({required int playerUnits, required int enemyUnits}) =>
    playerUnits <= enemyUnits + outnumberTheEnemyBy;

const Set<UnitType> rangedUnits = <UnitType>{UnitType.archer, UnitType.onager};

bool mustStandStillToFire(UnitType type) => rangedUnits.contains(type);

bool canBeOrderedToAttackUnit(UnitType type) => mustStandStillToFire(type);

const double rangedStandoffFraction = 0.9;

const int shootingSpotTries = 16;

const Set<UnitType> siegeUnits = <UnitType>{UnitType.onager};

bool autoAttacksUnits(UnitType type) => !siegeUnits.contains(type);

bool autoAttacksStructures(UnitType type) => siegeUnits.contains(type);

const double attackRate = 1;

const double fullHealth = 100;

const double woundedAtPercent = 40;

const Map<UnitType, double> baseDamageByUnit = <UnitType, double>{
  UnitType.infantry: 8,
  UnitType.archer: 7,
  UnitType.cavalry: 10,
  UnitType.onager: 13,
  UnitType.ladder: 0,
};

double baseDamageOf(UnitType unit) => baseDamageByUnit[unit] ?? 0;

class AttackRange {
  const AttackRange({required this.furthest, this.nearest = 0});

  final double nearest;

  final double furthest;

  bool reaches(double distance) =>
      distance >= nearest && distance <= furthest && furthest > 0;
}

const Map<UnitType, AttackRange> attackRangeByUnit = <UnitType, AttackRange>{
  UnitType.infantry: AttackRange(furthest: 31),
  UnitType.cavalry: AttackRange(furthest: 31),
  UnitType.archer: AttackRange(furthest: 140),
  UnitType.onager: AttackRange(nearest: 130, furthest: 220),
  UnitType.ladder: AttackRange(furthest: 0),
};

AttackRange attackRangeOf(UnitType unit) =>
    attackRangeByUnit[unit] ?? const AttackRange(furthest: 0);

const double archerCloseQuartersRange = 40;

const double arrowFlightSeconds = 0.4;

const double stoneFlightSeconds = 1;

enum CombatEffect { none, cloud, arrows, stone }

CombatEffect combatEffectFor(UnitType attacker, double distance) {
  switch (attacker) {
    case UnitType.infantry:
    case UnitType.cavalry:
      return CombatEffect.cloud;
    case UnitType.archer:
      return distance < archerCloseQuartersRange
          ? CombatEffect.cloud
          : CombatEffect.arrows;
    case UnitType.onager:
      return CombatEffect.stone;
    case UnitType.ladder:
      return CombatEffect.none;
  }
}

double effectFlightSeconds(CombatEffect effect) {
  switch (effect) {
    case CombatEffect.arrows:
      return arrowFlightSeconds;
    case CombatEffect.stone:
      return stoneFlightSeconds;
    case CombatEffect.cloud:
    case CombatEffect.none:
      return 0;
  }
}

bool effectFlies(CombatEffect effect) => effectFlightSeconds(effect) > 0;

const double wallBreakFallDamage = 30;

const double onagerWallAttackRateMultiplier = 3;

const int onagerHitsToBreakWall = 5;

const double gateHealth = 1100;

const double onagerGateDamageMultiplier = 19;

const double ladderPickUpReach = 31.2;

const double castleDamagedFraction = 0.50;

const double castleRuinedFraction = 0.05;

enum CastleDamageStage { whole, damaged, ruined }

CastleDamageStage castleStageFor(double fractionLeft) {
  if (fractionLeft <= castleRuinedFraction) {
    return CastleDamageStage.ruined;
  }
  if (fractionLeft <= castleDamagedFraction) {
    return CastleDamageStage.damaged;
  }
  return CastleDamageStage.whole;
}

const double ladderScalingSeconds = 2.5;

class MissChance {
  const MissChance({
    this.vsInfantry = 0,
    this.vsOtherUnits = 0,
    this.vsStructure = 0,
  });

  final double vsInfantry;

  final double vsOtherUnits;

  final double vsStructure;

  static const MissChance never = MissChance();
}

const Map<UnitType, MissChance> missChanceByUnit = <UnitType, MissChance>{
  UnitType.infantry: MissChance.never,
  UnitType.cavalry: MissChance.never,
  UnitType.archer: MissChance(
    vsInfantry: 0.10,
    vsOtherUnits: 0.25,
    vsStructure: 0.25,
  ),
  UnitType.onager: MissChance(
    vsInfantry: 0.30,
    vsOtherUnits: 0.30,
    vsStructure: 0.30,
  ),
  UnitType.ladder: MissChance.never,
};

const int campaignWithTrainedEnemy = 3;

const Map<UnitType, MissChance> trainedEnemyMissChanceByUnit =
    <UnitType, MissChance>{
      UnitType.infantry: MissChance.never,
      UnitType.cavalry: MissChance.never,
      UnitType.archer: MissChance(
        vsInfantry: 0.10,
        vsOtherUnits: 0.15,
        vsStructure: 0.15,
      ),
      UnitType.onager: MissChance(
        vsInfantry: 0.30,
        vsOtherUnits: 0.30,
        vsStructure: 0.05,
      ),
      UnitType.ladder: MissChance.never,
    };

MissChance missChanceOf(UnitType unit, {required bool isTrainedEnemy}) {
  final table = isTrainedEnemy
      ? trainedEnemyMissChanceByUnit
      : missChanceByUnit;
  return table[unit] ?? MissChance.never;
}

const double playerCaptureSeconds = 45;

const double enemyCaptureSeconds = 50;

double captureSecondsFor({required bool attackerIsPlayer}) =>
    attackerIsPlayer ? playerCaptureSeconds : enemyCaptureSeconds;

const int lossesPerReinforcement = 2;

const int unitsPerReinforcement = 2;

const double desperateTroopFraction = 0.40;

const int counterPickLead = 2;

const double unitSpeed = 40;

const double onagerSpeedMultiplier = 0.6;

double speedOf(UnitType type) =>
    type == UnitType.onager ? unitSpeed * onagerSpeedMultiplier : unitSpeed;

const double retreatAttritionFraction = 1 / 4;

const double retreatHealthLossFraction = 1 / 2;

const double retreatDestroyedAtFraction = 1 / 2;

int retreatAttritionCount(int unitsOnField) =>
    (unitsOnField * retreatAttritionFraction).round();

const double retreatSmallArmyHealthLoss = 0.30;

double healthAfterRetreat(double health) =>
    health - health * retreatHealthLossFraction;

double healthAfterSmallArmyRetreat(double health) =>
    (health - fullHealth * retreatSmallArmyHealthLoss).clamp(0, fullHealth);

bool isSmallArmyRetreat(int unitsOnField) =>
    unitsOnField > 0 && retreatAttritionCount(unitsOnField) == 0;

bool isDestroyedByRetreat(double health) =>
    health <= fullHealth * retreatDestroyedAtFraction;

const double meleeBreakOffConeDegrees = 40;

const double meleeBreakOffHalfAngleDegrees = meleeBreakOffConeDegrees / 2;
