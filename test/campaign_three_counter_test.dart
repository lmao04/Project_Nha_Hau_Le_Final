import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/state/campaign_three_ai.dart';
import 'package:nha_hau_le/state/game_state.dart';

Map<UnitType, int> countsIn(List<ArmyGroup> army) {
  final counts = <UnitType, int>{};
  for (final group in army) {
    counts[group.unit] = (counts[group.unit] ?? 0) + group.quantity;
  }
  return counts;
}

Map<UnitType, int> player({int infantry = 0, int archer = 0, int cavalry = 0}) {
  return <UnitType, int>{
    if (infantry > 0) UnitType.infantry: infantry,
    if (archer > 0) UnitType.archer: archer,
    if (cavalry > 0) UnitType.cavalry: cavalry,
  };
}

CampaignThreeAi aiReadyToBuild() {
  final ai = CampaignThreeAi()
    ..startDay(1)
    ..startDay(2);
  ai.recordAttackSurvivors(const <ArmyGroup>[]);
  return ai;
}

Map<UnitType, int> boughtOn(
  CampaignThreeAi ai,
  int day, {
  required Map<UnitType, int> playerRoster,
  int? playerUnits,
}) {
  final before = <UnitType, int>{
    for (final type in campaignThreeAttackBuildOrder)
      type: ai.attackForceCountOf(type),
  };
  ai.startDay(
    day,
    playerUnits:
        playerUnits ?? playerRoster.values.fold(0, (sum, n) => sum + n),
    playerRoster: playerRoster,
  );
  return <UnitType, int>{
    for (final type in campaignThreeAttackBuildOrder)
      type: ai.attackForceCountOf(type) - before[type]!,
  };
}

void main() {
  group('1. it reads the player\'s most numerous troop type', () {
    test('a clear majority of any one type is found', () {
      expect(
        campaignThreeMostNumerousTroop(player(infantry: 8, archer: 2)),
        UnitType.infantry,
      );
      expect(
        campaignThreeMostNumerousTroop(player(archer: 9, cavalry: 1)),
        UnitType.archer,
      );
      expect(
        campaignThreeMostNumerousTroop(
          player(infantry: 2, archer: 3, cavalry: 7),
        ),
        UnitType.cavalry,
      );
      expect(
        campaignThreeMostNumerousTroop(player(cavalry: 1)),
        UnitType.cavalry,
      );
    });

    test('a tie for the most means there is no most', () {
      expect(
        campaignThreeMostNumerousTroop(player(infantry: 5, archer: 5)),
        isNull,
      );
      expect(
        campaignThreeMostNumerousTroop(
          player(infantry: 5, archer: 5, cavalry: 2),
        ),
        isNull,
      );
      expect(
        campaignThreeMostNumerousTroop(
          player(infantry: 4, archer: 4, cavalry: 4),
        ),
        isNull,
      );
      expect(campaignThreeMostNumerousTroop(player()), isNull);
      expect(campaignThreeMostNumerousTroop(const <UnitType, int>{}), isNull);
    });

    test('Ladders and Onagers are not read at all', () {
      expect(
        campaignThreeMostNumerousTroop(<UnitType, int>{
          UnitType.archer: 3,
          UnitType.ladder: 20,
          UnitType.onager: 10,
        }),
        UnitType.archer,
      );
      expect(
        campaignThreeMostNumerousTroop(<UnitType, int>{
          UnitType.ladder: 20,
          UnitType.onager: 10,
        }),
        isNull,
      );
    });

    test('the counter ring is the one the battle already uses', () {
      expect(counterTo(UnitType.infantry), UnitType.archer);
      expect(counterTo(UnitType.archer), UnitType.cavalry);
      expect(counterTo(UnitType.cavalry), UnitType.infantry);
      expect(counterTo(UnitType.ladder), isNull);
      expect(counterTo(UnitType.onager), isNull);
      for (final type in campaignThreeAttackBuildOrder) {
        expect(damageMultipliersFor(counterTo(type)!)!.against, type);
      }
    });

    test('the AI reads it at the start of every day, and says so', () {
      final ai = CampaignThreeAi();
      expect(
        ai.playerMostNumerousTroop,
        isNull,
        reason: 'it has not looked yet',
      );

      ai.startDay(
        1,
        playerUnits: 10,
        playerRoster: player(infantry: 8, archer: 2),
      );
      expect(ai.playerMostNumerousTroop, UnitType.infantry);
      expect(ai.counterUnitBeingBuilt, UnitType.archer);

      ai.startDay(
        2,
        playerUnits: 20,
        playerRoster: player(infantry: 8, cavalry: 12),
      );
      expect(ai.playerMostNumerousTroop, UnitType.cavalry);
      expect(ai.counterUnitBeingBuilt, UnitType.infantry);

      ai.startDay(
        3,
        playerUnits: 16,
        playerRoster: player(infantry: 8, cavalry: 8),
      );
      expect(ai.playerMostNumerousTroop, isNull);
      expect(ai.counterUnitBeingBuilt, isNull);
    });

    test('it reads the real GameState roster, not a hand-made map', () {
      final game = GameState.newCampaign(campaign: 3)
        ..addGold(100000)
        ..buyUnits(<UnitType, int>{UnitType.cavalry: 9});

      expect(campaignThreeMostNumerousTroop(game.roster), UnitType.cavalry);
      expect(game.roster[UnitType.archer], 2);
      expect(game.roster[UnitType.infantry], 1);
      expect(game.roster[UnitType.cavalry], 9);
    });
  });

  group('2. 60% of the leftover goes to the countering type', () {
    test('the share is 60, and it is whole percent not 0.6', () {
      expect(campaignThreeCounterPercent, 60);
      expect(5000 * campaignThreeCounterPercent ~/ 100, 3000);
    });

    test('the budget puts 60% on the counter to the biggest threat', () {
      final budget = campaignThreeCounterBudget(
        5000,
        playerRoster: player(infantry: 8, archer: 2),
      );
      expect(budget[UnitType.archer], 3000);
      expect(budget[UnitType.infantry], 1000);
      expect(budget[UnitType.cavalry], 1000);

      expect(
        campaignThreeCounterBudget(
          10000,
          playerRoster: player(archer: 9, cavalry: 1),
        )[UnitType.cavalry],
        6000,
      );
      expect(
        campaignThreeCounterBudget(
          10000,
          playerRoster: player(cavalry: 9),
        )[UnitType.infantry],
        6000,
      );
    });

    test('and the AI really buys the counter with it', () {
      final ai = aiReadyToBuild();
      final bought = boughtOn(ai, 3, playerRoster: player(infantry: 2));

      expect(ai.counterUnitBeingBuilt, UnitType.archer);
      expect(
        bought[UnitType.archer],
        greaterThan(bought[UnitType.infantry]!),
        reason: 'bought $bought against an Infantry-heavy player',
      );
      expect(bought[UnitType.archer], greaterThan(bought[UnitType.cavalry]!));
    });

    test('the same leftover answers a different player differently', () {
      final againstInfantry = boughtOn(
        aiReadyToBuild(),
        3,
        playerRoster: player(infantry: 3),
        playerUnits: 3,
      );
      final againstArchers = boughtOn(
        aiReadyToBuild(),
        3,
        playerRoster: player(archer: 3),
        playerUnits: 3,
      );

      expect(
        againstInfantry[UnitType.archer],
        greaterThan(againstArchers[UnitType.archer]!),
      );
      expect(
        againstArchers[UnitType.cavalry],
        greaterThan(againstInfantry[UnitType.cavalry]!),
      );
    });
  });

  group('3. the other 40% splits evenly between the other two', () {
    test('each of the other two gets 20%', () {
      expect(campaignThreeEachOtherPercent, 20);
      expect(
        campaignThreeCounterPercent + 2 * campaignThreeEachOtherPercent,
        100,
        reason: 'the three shares account for all of it',
      );
    });

    test('the two non-counter types get equal gold, every way round', () {
      for (final roster in <Map<UnitType, int>>[
        player(infantry: 9),
        player(archer: 9),
        player(cavalry: 9),
      ]) {
        final budget = campaignThreeCounterBudget(10000, playerRoster: roster);
        final counter = campaignThreeCounterUnitFor(roster);
        final others = campaignThreeAttackBuildOrder
            .where((type) => type != counter)
            .toList();

        expect(budget[counter], 6000, reason: 'counter $counter');
        expect(budget[others[0]], 2000);
        expect(budget[others[1]], 2000);
        expect(
          budget.values.reduce((a, b) => a + b),
          10000,
          reason: 'nothing is lost in the split',
        );
      }
    });

    test('a slice too small for a unit buys nothing and is kept', () {
      final budget = campaignThreeCounterBudget(
        1000,
        playerRoster: player(infantry: 5),
      );
      expect(budget[UnitType.archer], 600);
      expect(budget[UnitType.infantry], 200);
      expect(budget[UnitType.cavalry], 200);
      for (final type in campaignThreeAttackBuildOrder) {
        expect(budget[type]!, lessThan(priceOf(type)));
      }
    });

    test('a 20% slice that cannot reach Cavalry keeps its gold', () {
      final ai = aiReadyToBuild();
      final goldBefore = ai.gold + campaignThreeDailyGold;
      final bought = boughtOn(
        ai,
        3,
        playerRoster: player(archer: 2),
        playerUnits: 2,
      );

      expect(ai.counterUnitBeingBuilt, UnitType.cavalry);
      expect(ai.gold, greaterThanOrEqualTo(0));
      expect(ai.gold, lessThan(goldBefore));
      expect(bought[UnitType.cavalry], greaterThan(0));
    });
  });

  group('4. a balanced player army gets an even three-way split', () {
    test('no counter type is chosen at all', () {
      final balanced = player(infantry: 4, archer: 4, cavalry: 4);
      expect(campaignThreeCounterUnitFor(balanced), isNull);
      expect(
        campaignThreeCounterUnitFor(player(infantry: 5, archer: 5)),
        isNull,
      );
      expect(campaignThreeCounterUnitFor(const <UnitType, int>{}), isNull);
    });

    test('the gold splits three ways, with no type favoured', () {
      final budget = campaignThreeCounterBudget(
        9000,
        playerRoster: player(infantry: 4, archer: 4, cavalry: 4),
      );
      expect(budget[UnitType.infantry], 3000);
      expect(budget[UnitType.archer], 3000);
      expect(budget[UnitType.cavalry], 3000);
      final odd = campaignThreeCounterBudget(
        5000,
        playerRoster: player(infantry: 4, archer: 4, cavalry: 4),
      );
      expect(odd.values.toSet(), <int>{1666});
    });

    test('an even gold split is NOT an even unit split, and that is why', () {
      final ai = aiReadyToBuild();
      final bought = boughtOn(
        ai,
        3,
        playerRoster: player(infantry: 1, archer: 1, cavalry: 1),
      );

      expect(ai.counterUnitBeingBuilt, isNull);
      expect(
        bought[UnitType.infantry],
        bought[UnitType.archer],
        reason: 'the two 1000-gold types come out level: $bought',
      );
      expect(
        bought[UnitType.cavalry],
        lessThan(bought[UnitType.infantry]!),
        reason: 'the 1600-gold type comes out behind them: $bought',
      );
    });

    test('a tied army is not counter-targeted even over many days', () {
      final ai = CampaignThreeAi();
      final tied = player(infantry: 6, archer: 6, cavalry: 6);
      for (var day = 1; day <= 20; day++) {
        if (ai.startDay(day, playerUnits: 18, playerRoster: tied)) {
          ai.recordAttackSurvivors(const <ArmyGroup>[]);
        }
        expect(ai.counterUnitBeingBuilt, isNull, reason: 'day $day');
      }
      expect(
        ai.attackForceCountOf(UnitType.infantry),
        ai.attackForceCountOf(UnitType.archer),
      );
    });
  });

  group('5. counter-building comes last, never first', () {
    test('the garrison is whole before a counter-unit is bought', () {
      final ai = CampaignThreeAi();
      ai.startDay(1, playerUnits: 9, playerRoster: player(infantry: 9));

      expect(ai.garrisonCountOf(UnitType.infantry), 4);
      expect(ai.garrisonCountOf(UnitType.cavalry), 6);
      expect(
        countsIn(ai.attackForce),
        campaignThreeOpeningForce,
        reason: 'not one counter-unit before the day 2 script has gone',
      );
      expect(ai.gold, campaignThreeDailyGold - 2600);
    });

    test('and it stays whole on every day the AI counter-builds', () {
      final ai = aiReadyToBuild();
      for (var day = 3; day <= 25; day++) {
        if (ai.startDay(
          day,
          playerUnits: 12,
          playerRoster: player(infantry: 10, archer: 2),
        )) {
          ai.recordAttackSurvivors(const <ArmyGroup>[]);
        }
        expect(ai.garrisonCountOf(UnitType.infantry), 4, reason: 'day $day');
        expect(ai.garrisonCountOf(UnitType.archer), 4, reason: 'day $day');
        expect(ai.garrisonCountOf(UnitType.cavalry), 6, reason: 'day $day');
      }
    });

    test('the Onagers an offense needs are bought before counter-units', () {
      final ai = aiReadyToBuild();
      ai.startDay(3, playerUnits: 0, playerRoster: player(infantry: 9));
      ai.recordAttackSurvivors(const <ArmyGroup>[]);
      expect(ai.attacksLaunched, 2);
      expect(ai.onagersOwned, 0);
      expect(ai.onagersNeededNext, campaignThreeFewestOnagersLater);

      final goldOnDay4 = ai.gold + campaignThreeDailyGold;
      ai.startDay(4, playerUnits: 9, playerRoster: player(infantry: 9));

      final onagerSpend = ai.onagersOwned * priceOf(UnitType.onager);
      expect(ai.onagersOwned, greaterThan(0));
      expect(onagerSpend, lessThanOrEqualTo(goldOnDay4));
      final troopSpend = goldOnDay4 - ai.gold - onagerSpend;
      expect(
        troopSpend,
        lessThanOrEqualTo(goldOnDay4 - onagerSpend),
        reason: 'the troops only ever got the Onagers\' leftovers',
      );
    });

    test('the base force is bought before counter-units', () {
      final ai = aiReadyToBuild();
      ai.startDay(3, playerUnits: 60, playerRoster: player(infantry: 60));

      expect(ai.attackTroopCount, greaterThan(0));
      expect(
        ai.gold,
        lessThan(priceOf(UnitType.infantry)),
        reason: 'the base force had first call on it',
      );
      final counts = campaignThreeAttackBuildOrder
          .map(ai.attackForceCountOf)
          .toList();
      expect(
        counts.reduce((a, b) => a > b ? a : b) -
            counts.reduce((a, b) => a < b ? a : b),
        lessThanOrEqualTo(2),
        reason: 'base force only: $counts',
      );
    });

    test('nothing is counter-built before part A\'s day 2 attack', () {
      final ai = CampaignThreeAi();
      final heavy = player(infantry: 30);
      ai.startDay(1, playerUnits: 30, playerRoster: heavy);
      expect(countsIn(ai.attackForce), campaignThreeOpeningForce);

      expect(ai.startDay(2, playerUnits: 30, playerRoster: heavy), isTrue);
      expect(
        countsIn(ai.attackForce),
        campaignThreeOpeningForce,
        reason: 'the scripted force, untouched by part C',
      );
    });

    test('counter-units count towards the attack trigger', () {
      final ai = aiReadyToBuild();
      ai.startDay(3, playerUnits: 2, playerRoster: player(infantry: 2));

      expect(ai.troopsNeededOn(3, playerUnits: 2), 4);
      expect(
        ai.attackTroopCount,
        greaterThan(4),
        reason: 'counter-units pushed it past the base force',
      );
    });
  });

  group('6. part B still holds with part C on top', () {
    test('the gold is still 4900 a day and still piles up', () {
      final ai = CampaignThreeAi();
      ai.startDay(1, playerUnits: 9, playerRoster: player(infantry: 9));
      expect(ai.gold, campaignThreeDailyGold - 2600);
    });

    test('an attack still needs its Onagers, counter-units or not', () {
      final ai = aiReadyToBuild();
      ai.startDay(3, playerUnits: 0, playerRoster: player(infantry: 9));
      ai.recordAttackSurvivors(const <ArmyGroup>[
        ArmyGroup(unit: UnitType.archer, quantity: 20),
      ]);

      expect(ai.attackTroopCount, 20);
      expect(ai.onagersOwned, 0);
      expect(
        ai.isReadyToAttack(4, playerUnits: 0),
        isFalse,
        reason: 'twenty troops and no Onager is still not ready',
      );
    });

    test('it still never marches with siege engines and no troops', () {
      final ai = CampaignThreeAi();
      final heavy = player(infantry: 10, archer: 2);
      for (var day = 1; day <= 40; day++) {
        if (ai.startDay(day, playerUnits: 12, playerRoster: heavy)) {
          expect(
            ai.attackTroopCount,
            greaterThan(0),
            reason: 'day $day marched with no troops in the force',
          );
          ai.recordAttackSurvivors(const <ArmyGroup>[]);
        }
      }
      expect(ai.attacksLaunched, greaterThan(2));
    });

    test('it still always eventually attacks, however big the player', () {
      final ai = CampaignThreeAi();
      final hopeless = player(archer: 1000);
      final marched = <int>[];
      for (var day = 1; day <= 400; day++) {
        if (ai.startDay(day, playerUnits: 1000, playerRoster: hopeless)) {
          marched.add(day);
          ai.recordAttackSurvivors(const <ArmyGroup>[]);
        }
      }

      expect(
        marched.where((day) => day > 2),
        isNotEmpty,
        reason: 'the valve let it march, hopelessly outnumbered or not',
      );
    });

    test('it never spends gold it does not have', () {
      final ai = CampaignThreeAi();
      for (var day = 1; day <= 60; day++) {
        if (ai.startDay(
          day,
          playerUnits: 7,
          playerRoster: player(infantry: 5, cavalry: 2),
        )) {
          ai.recordAttackSurvivors(const <ArmyGroup>[]);
        }
        expect(ai.gold, greaterThanOrEqualTo(0), reason: 'day $day');
      }
    });
  });
}
