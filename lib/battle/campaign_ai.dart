import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import 'battle_config.dart';

const Map<UnitType, int> campaignOneGarrison = <UnitType, int>{
  UnitType.infantry: 2,
  UnitType.archer: 2,
  UnitType.cavalry: 1,
};

const Map<int, Map<UnitType, int>> enemyRosterByCampaign =
    <int, Map<UnitType, int>>{
      1: campaignOneGarrison,
      2: placeholderEnemyRoster,
      3: placeholderEnemyRoster,
    };

Map<UnitType, int> enemyRosterFor(int campaign) =>
    enemyRosterByCampaign[campaign] ?? placeholderEnemyRoster;

const Set<int> campaignsWithKnownEnemy = <int>{1, 2};

Map<UnitType, int>? knownEnemyRosterFor(int campaign) =>
    campaignsWithKnownEnemy.contains(campaign)
    ? enemyRosterFor(campaign)
    : null;

const double passiveAiReactionSpeed = 0.75;

const double passiveAiReactionDelayMultiplier = 1 / passiveAiReactionSpeed;

const double campaignTwoAiReactionSpeed = 0.9;

const double campaignTwoAiReactionDelayMultiplier =
    1 / campaignTwoAiReactionSpeed;

const double instantReactionDelayMultiplier = 0;

const Map<int, double> reactionDelayMultiplierByCampaign = <int, double>{
  1: passiveAiReactionDelayMultiplier,
  2: campaignTwoAiReactionDelayMultiplier,
};

double reactionDelayMultiplierFor(int campaign) =>
    reactionDelayMultiplierByCampaign[campaign] ??
    instantReactionDelayMultiplier;

double reactionDelaySecondsFor(int campaign) =>
    attackRate * reactionDelayMultiplierFor(campaign);

const int campaignWithScheduledAttacks = 2;

const int campaignTwoDailyGold = 4900;

const Map<UnitType, int> campaignTwoGarrison = <UnitType, int>{
  UnitType.infantry: 4,
  UnitType.archer: 4,
  UnitType.cavalry: 4,
};

const Map<UnitType, int> campaignTwoAttackBaseForce = <UnitType, int>{
  UnitType.infantry: 2,
  UnitType.archer: 3,
  UnitType.cavalry: 2,
  UnitType.ladder: 1,
};

const int campaignTwoFirstAttackDay = 3;

const int campaignTwoDaysBetweenAttacks = 4;

const List<UnitType> campaignTwoExtraUnitChoices = <UnitType>[
  UnitType.infantry,
  UnitType.archer,
  UnitType.cavalry,
];

const int campaignTwoOnagerFromAttack = 4;

const int campaignTwoOnagerLimit = 1;

bool isCampaignTwoAttackDay(int day) =>
    day >= campaignTwoFirstAttackDay &&
    (day - campaignTwoFirstAttackDay) % campaignTwoDaysBetweenAttacks == 0;

int campaignTwoAttackNumberOn(int day) =>
    (day - campaignTwoFirstAttackDay) ~/ campaignTwoDaysBetweenAttacks + 1;

int campaignTwoAttackDayOnOrAfter(int day) {
  if (day <= campaignTwoFirstAttackDay) {
    return campaignTwoFirstAttackDay;
  }
  final sinceFirst = day - campaignTwoFirstAttackDay;
  final attacksPassed =
      (sinceFirst + campaignTwoDaysBetweenAttacks - 1) ~/
      campaignTwoDaysBetweenAttacks;
  return campaignTwoFirstAttackDay +
      attacksPassed * campaignTwoDaysBetweenAttacks;
}

const Map<UnitType, int> campaignThreeOpeningForce = <UnitType, int>{
  UnitType.infantry: 1,
  UnitType.archer: 3,
  UnitType.cavalry: 1,
  UnitType.ladder: 1,
};

const int campaignThreeScriptedAttackDay = 2;

const Map<UnitType, int> campaignThreeGarrison = <UnitType, int>{
  UnitType.infantry: 3,
  UnitType.archer: 4,
  UnitType.cavalry: 5,
  UnitType.onager: 1,
};

const int campaignThreeDailyGold = 4900;

const Map<UnitType, int> campaignThreeGarrisonTarget = <UnitType, int>{
  UnitType.infantry: 4,
  UnitType.archer: 4,
  UnitType.cavalry: 6,
};

const List<UnitType> campaignThreeAttackBuildOrder = <UnitType>[
  UnitType.infantry,
  UnitType.archer,
  UnitType.cavalry,
];

const int campaignThreeOnagersForSecondOffense = 1;

const int campaignThreeFewestOnagersLater = 2;

const int campaignThreeMostOnagers = 4;

int campaignThreeOnagersForOffense(int attacksLaunched) {
  final offense = attacksLaunched + 1;
  if (offense <= 1) {
    return 0;
  }
  return offense == 2
      ? campaignThreeOnagersForSecondOffense
      : campaignThreeFewestOnagersLater;
}

int campaignThreeOnagersWantedForOffense(int attacksLaunched) {
  final needed = campaignThreeOnagersForOffense(attacksLaunched);
  return needed <= campaignThreeOnagersForSecondOffense
      ? needed
      : campaignThreeMostOnagers;
}

const int campaignThreeAttackLeadNeeded = 2;

const int campaignThreeValveFirstDay = 5;

const int campaignThreeValveReliefPerDay = 1;

int campaignThreeValveReliefOn(int day, {int lastAttackDay = 0}) {
  final countingFrom = lastAttackDay + 1 > campaignThreeValveFirstDay
      ? lastAttackDay + 1
      : campaignThreeValveFirstDay;
  final daysWaited = day - countingFrom;
  return daysWaited > 0 ? daysWaited * campaignThreeValveReliefPerDay : 0;
}

int campaignThreeLeadNeededOn(int day, {int lastAttackDay = 0}) =>
    campaignThreeAttackLeadNeeded -
    campaignThreeValveReliefOn(day, lastAttackDay: lastAttackDay);

int campaignThreeTroopsNeededOn(
  int day, {
  required int playerUnits,
  int lastAttackDay = 0,
}) {
  final wanted =
      playerUnits +
      campaignThreeLeadNeededOn(day, lastAttackDay: lastAttackDay);
  return wanted > 0 ? wanted : 0;
}

const int campaignThreeCounterPercent = 60;

const int campaignThreeEachOtherPercent =
    (100 - campaignThreeCounterPercent) ~/ 2;

UnitType? campaignThreeMostNumerousTroop(Map<UnitType, int> playerRoster) {
  UnitType? most;
  var mostCount = 0;
  var isTied = false;
  for (final type in campaignThreeAttackBuildOrder) {
    final count = playerRoster[type] ?? 0;
    if (most == null || count > mostCount) {
      most = type;
      mostCount = count;
      isTied = false;
    } else if (count == mostCount) {
      isTied = true;
    }
  }
  return isTied ? null : most;
}

UnitType? campaignThreeCounterUnitFor(Map<UnitType, int> playerRoster) {
  final mostNumerous = campaignThreeMostNumerousTroop(playerRoster);
  return mostNumerous == null ? null : counterTo(mostNumerous);
}

Map<UnitType, int> campaignThreeCounterBudget(
  int leftoverGold, {
  required Map<UnitType, int> playerRoster,
}) {
  final counterUnit = campaignThreeCounterUnitFor(playerRoster);
  if (leftoverGold <= 0) {
    return <UnitType, int>{
      for (final type in campaignThreeAttackBuildOrder) type: 0,
    };
  }
  if (counterUnit == null) {
    final evenShare = leftoverGold ~/ campaignThreeAttackBuildOrder.length;
    return <UnitType, int>{
      for (final type in campaignThreeAttackBuildOrder) type: evenShare,
    };
  }
  return <UnitType, int>{
    for (final type in campaignThreeAttackBuildOrder)
      type:
          leftoverGold *
          (type == counterUnit
              ? campaignThreeCounterPercent
              : campaignThreeEachOtherPercent) ~/
          100,
  };
}
