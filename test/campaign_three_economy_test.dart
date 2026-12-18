import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/campaign_three_ai.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

Map<UnitType, int> countsIn(List<ArmyGroup> army) {
  final counts = <UnitType, int>{};
  for (final group in army) {
    counts[group.unit] = (counts[group.unit] ?? 0) + group.quantity;
  }
  return counts;
}

List<int> runDays(
  CampaignThreeAi ai,
  int upTo, {
  int playerUnits = 0,
  List<ArmyGroup> survivors = const <ArmyGroup>[],
}) {
  final marched = <int>[];
  for (var day = 1; day <= upTo; day++) {
    if (ai.startDay(day, playerUnits: playerUnits)) {
      marched.add(day);
      ai.recordAttackSurvivors(survivors);
    }
  }
  return marched;
}

int incomeSoFar(CampaignThreeAi ai) =>
    ai.gold + totalPriceOf(countsIn(ai.homeArmy));

Future<void> endTurn(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(GameButton, GameStrings.endTurn.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(DayTransitionScreen.visibleFor);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 400));
  await dismissAiAttackWarning(tester);
}

Future<({GameState gameState, CampaignThreeAi ai})> pumpCampaignThree(
  WidgetTester tester,
) async {
  await useLandscapeScreen(tester);
  final gameState = GameState.newCampaign(campaign: 3);
  final ai = CampaignThreeAi();
  await tester.pumpWidget(
    MaterialApp(
      home: BaseScreen(gameState: gameState, ai: ai),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return (gameState: gameState, ai: ai);
}

Future<void> beatOffTheSiege(WidgetTester tester) async {
  await tester.tap(find.text(GameStrings.startBattle.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  final battle = tester.widget<BattleScreen>(find.byType(BattleScreen)).battle;
  for (final attacker
      in battle.units
          .where((unit) => unit.side == BattleRole.offense)
          .toList()) {
    attacker.health = 0;
  }
  battle.tick(0.016);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tapVictoryScreen(tester);
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentCampaign = 3;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('1. 4900 a day, and what it is spent on first', () {
    test('the income is 4900, the same as campaign 2', () {
      expect(campaignThreeDailyGold, 4900);
      expect(campaignThreeDailyGold, campaignTwoDailyGold);
    });

    test('day 1 goes on the garrison before anything else', () {
      final ai = CampaignThreeAi();
      expect(ai.gold, 0);

      ai.startDay(1);

      expect(ai.garrisonCountOf(UnitType.infantry), 4);
      expect(ai.garrisonCountOf(UnitType.cavalry), 6);
      expect(ai.gold, campaignThreeDailyGold - 2600);
    });

    test('unspent gold piles up, with no cap', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);

      expect(ai.gold, campaignThreeDailyGold * 2 - 2600);
      expect(incomeSoFar(ai), greaterThan(campaignThreeDailyGold));
    });

    test('nothing is built towards the day 2 attack: part A fixed it', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);

      expect(
        countsIn(ai.attackForce),
        campaignThreeOpeningForce,
        reason: 'exactly what part A placed, not a coin more',
      );
    });

    test('after day 2 the leftovers go on the attack force', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);
      ai.recordAttackSurvivors(const <ArmyGroup>[]);

      ai.startDay(3);

      final force = countsIn(ai.attackForce);
      final counts = campaignThreeAttackBuildOrder
          .map((type) => force[type] ?? 0)
          .toList();
      expect(counts.reduce((a, b) => a < b ? a : b), greaterThan(0));
      expect(force[UnitType.infantry], force[UnitType.archer]);
      expect(
        force[UnitType.cavalry],
        lessThan(force[UnitType.infantry]!),
        reason: 'the dearest type gets fewest out of an even gold split',
      );
      expect(force[UnitType.ladder], isNull);
    });

    test("the base force is still part B's even thirds, up to its cap", () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);
      ai.recordAttackSurvivors(const <ArmyGroup>[]);

      ai.startDay(3, playerUnits: 40);

      final counts = campaignThreeAttackBuildOrder
          .map(ai.attackForceCountOf)
          .toList();
      expect(counts.reduce((a, b) => a < b ? a : b), greaterThan(0));
      expect(
        counts.reduce((a, b) => a > b ? a : b) -
            counts.reduce((a, b) => a < b ? a : b),
        lessThanOrEqualTo(2),
        reason: 'roughly even thirds: $counts',
      );
      expect(
        ai.gold,
        lessThan(priceOf(UnitType.infantry)),
        reason: 'step 3 spent it down, leaving nothing to counter-build with',
      );
    });

    test('the garrison is paid for before the attack force, every day', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      expect(ai.gold, campaignThreeDailyGold - 2600);
      expect(countsIn(ai.attackForce), campaignThreeOpeningForce);

      ai.startDay(2);
      ai.recordAttackSurvivors(const <ArmyGroup>[]);
      for (var day = 3; day <= 12; day++) {
        ai.startDay(day, playerUnits: 40);
        expect(ai.garrisonCountOf(UnitType.infantry), 4, reason: 'day $day');
        expect(ai.garrisonCountOf(UnitType.archer), 4, reason: 'day $day');
        expect(ai.garrisonCountOf(UnitType.cavalry), 6, reason: 'day $day');
        expect(ai.attackTroopCount, greaterThan(0), reason: 'day $day');
      }
    });
  });

  group('2. the garrison reaches 4/4/6 and stays there', () {
    test('the target is 4 Infantry, 4 Archers, 6 Cavalry', () {
      expect(campaignThreeGarrisonTarget, <UnitType, int>{
        UnitType.infantry: 4,
        UnitType.archer: 4,
        UnitType.cavalry: 6,
      });
      expect(campaignThreeGarrison[UnitType.infantry], 3);
      expect(campaignThreeGarrison[UnitType.cavalry], 5);
    });

    test('it is reached on the first day and held for forty', () {
      final ai = CampaignThreeAi();
      runDays(ai, 40, playerUnits: 3);

      expect(ai.garrisonCountOf(UnitType.infantry), 4);
      expect(ai.garrisonCountOf(UnitType.archer), 4);
      expect(ai.garrisonCountOf(UnitType.cavalry), 6);
    });

    test('it never buys past the target, however rich it gets', () {
      final ai = CampaignThreeAi();
      runDays(ai, 30, playerUnits: 0);

      expect(ai.garrisonCountOf(UnitType.infantry), 4);
      expect(ai.garrisonCountOf(UnitType.archer), 4);
      expect(ai.garrisonCountOf(UnitType.cavalry), 6);
    });

    test('the garrison keeps no Onager once one has marched', () {
      final ai = CampaignThreeAi();
      expect(ai.garrisonCountOf(UnitType.onager), 1);
      expect(ai.onagersOwned, 1);

      runDays(ai, 3, playerUnits: 0);

      expect(ai.attacksLaunched, 2, reason: 'day 2 script, then day 3');
      expect(
        ai.garrisonCountOf(UnitType.onager),
        0,
        reason: 'it marched out with the second offense',
      );
    });
  });

  group('3. the Onager each offense calls for', () {
    test('the second offense wants exactly one', () {
      expect(campaignThreeOnagersForOffense(1), 1);
      expect(campaignThreeOnagersForSecondOffense, 1);
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);
      expect(ai.attacksLaunched, 1);
      expect(ai.onagersNeededNext, 1);
      expect(ai.onagersOwned, 1);
      expect(ai.hasItsOnagers, isTrue, reason: 'nothing to buy');
    });

    test('the day 2 script itself wants none, and marches without one', () {
      expect(campaignThreeOnagersForOffense(0), 0);
      final ai = CampaignThreeAi();
      ai.startDay(1);

      expect(ai.startDay(2), isTrue);

      expect(
        countsIn(ai.attackForce)[UnitType.onager],
        isNull,
        reason: "part A's force, siege engine left at home",
      );
    });

    test('every offense after that wants 2, and buys up to 4', () {
      expect(campaignThreeOnagersForOffense(2), 2);
      expect(campaignThreeOnagersForOffense(5), 2);
      expect(campaignThreeFewestOnagersLater, 2);
      expect(campaignThreeMostOnagers, 4);
      expect(campaignThreeOnagersWantedForOffense(2), 4);
    });

    test('so a third offense marches with between 2 and 4 of them', () {
      final ai = CampaignThreeAi();
      runDays(ai, 3, playerUnits: 0);
      expect(ai.attacksLaunched, 2);
      expect(ai.onagersOwned, 0, reason: 'the first one marched and fell');
      expect(ai.onagersNeededNext, 2);
      expect(ai.hasItsOnagers, isFalse);

      runDays(ai, 6, playerUnits: 0);

      final marchedWith = countsIn(ai.homeArmy)[UnitType.onager] ?? 0;
      expect(ai.attacksLaunched, greaterThan(2));
      expect(campaignThreeMostOnagers, greaterThanOrEqualTo(marchedWith));
    });

    test('and every offense from the third on marches with 2, 3 or 4', () {
      final ai = CampaignThreeAi();
      final onagersPerOffense = <int, int>{};
      for (var day = 1; day <= 40; day++) {
        if (ai.startDay(day, playerUnits: 4)) {
          onagersPerOffense[ai.attacksLaunched] = ai.attackForceCountOf(
            UnitType.onager,
          );
          ai.recordAttackSurvivors(const <ArmyGroup>[]);
        }
      }

      expect(
        onagersPerOffense.length,
        greaterThan(4),
        reason: 'enough offenses to be worth checking',
      );
      onagersPerOffense.forEach((offense, onagers) {
        switch (offense) {
          case 1:
            expect(onagers, 0, reason: "part A's script leaves it at home");
          case 2:
            expect(onagers, campaignThreeOnagersForSecondOffense);
          default:
            expect(
              onagers,
              inInclusiveRange(
                campaignThreeFewestOnagersLater,
                campaignThreeMostOnagers,
              ),
              reason: 'offense $offense marched with $onagers',
            );
        }
      });
    });

    test('it will not march an Onager short, however many troops it has', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);
      expect(ai.startDay(3, playerUnits: 0), isTrue);
      ai.recordAttackSurvivors(const <ArmyGroup>[
        ArmyGroup(unit: UnitType.infantry, quantity: 20),
      ]);

      expect(ai.attacksLaunched, 2);
      expect(ai.attackTroopCount, 20);
      expect(ai.onagersOwned, 0);
      expect(ai.onagersNeededNext, 2);
      expect(ai.troopsNeededOn(4, playerUnits: 0), 2);
      expect(ai.hasItsOnagers, isFalse);
      expect(
        ai.isReadyToAttack(4, playerUnits: 0),
        isFalse,
        reason: 'twenty troops and no Onager is not ready',
      );

      ai.recordAttackSurvivors(const <ArmyGroup>[
        ArmyGroup(unit: UnitType.infantry, quantity: 20),
        ArmyGroup(unit: UnitType.onager, quantity: 2),
      ]);

      expect(ai.hasItsOnagers, isTrue);
      expect(ai.isReadyToAttack(4, playerUnits: 0), isTrue);
    });

    test('and the same holds for the second offense and its one Onager', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);
      expect(ai.onagersNeededNext, 1);
      expect(ai.hasItsOnagers, isTrue);

      expect(ai.garrisonCountOf(UnitType.onager), 1);
      expect(ai.attackForceCountOf(UnitType.onager), 0);
      expect(ai.isReadyToAttack(3, playerUnits: 0), isTrue);
    });
  });

  group('4. it waits until it outnumbers the player by 2', () {
    test('the lead it wants is 2 before the valve opens', () {
      expect(campaignThreeAttackLeadNeeded, 2);
      expect(campaignThreeLeadNeededOn(3), 2);
      expect(campaignThreeLeadNeededOn(4), 2);
      expect(campaignThreeLeadNeededOn(5), 2);
    });

    test('an attack force one short of the lead does not go', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);
      ai.recordAttackSurvivors(const <ArmyGroup>[]);

      expect(ai.startDay(3, playerUnits: 12), isFalse);
      expect(ai.attackTroopCount, lessThan(12 + campaignThreeAttackLeadNeeded));
      expect(ai.hasItsOnagers, isTrue, reason: 'the Onagers were never why');
    });

    test('and it goes the moment the lead is there', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);
      ai.recordAttackSurvivors(const <ArmyGroup>[]);

      expect(ai.startDay(3, playerUnits: 3), isTrue);
      expect(
        ai.attackTroopCount,
        greaterThanOrEqualTo(3 + campaignThreeAttackLeadNeeded),
      );
    });

    test('it never marches with siege engines and no troops', () {
      final ai = CampaignThreeAi();
      for (var day = 1; day <= 40; day++) {
        if (ai.startDay(day, playerUnits: 2)) {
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

    test('Onagers and Ladders are not counted in that lead', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);

      expect(ai.attackTroopCount, 5);
      expect(countsIn(ai.attackForce)[UnitType.ladder], 1);
    });
  });

  group('5. the safety valve', () {
    test('it opens on day 5 and takes a unit off the lead each day', () {
      expect(campaignThreeValveFirstDay, 5);
      expect(campaignThreeLeadNeededOn(5), 2, reason: '+2, as it starts');
      expect(campaignThreeLeadNeededOn(6), 1, reason: '+1 more');
      expect(campaignThreeLeadNeededOn(7), 0, reason: 'just match');
      expect(campaignThreeLeadNeededOn(8), -1);
      expect(campaignThreeLeadNeededOn(20), -13);
    });

    test('the relief is one unit per day, and that is a config value', () {
      expect(campaignThreeValveReliefPerDay, 1);
      expect(campaignThreeValveReliefOn(5), 0);
      expect(campaignThreeValveReliefOn(6), 1);
      expect(campaignThreeValveReliefOn(8), 3);
      expect(campaignThreeValveReliefOn(25), 20);
      expect(
        campaignThreeLeadNeededOn(6) - campaignThreeLeadNeededOn(7),
        campaignThreeValveReliefPerDay,
      );
    });

    test('what it needs in hand follows, and never goes below nothing', () {
      expect(campaignThreeTroopsNeededOn(5, playerUnits: 10), 12);
      expect(campaignThreeTroopsNeededOn(6, playerUnits: 10), 11);
      expect(campaignThreeTroopsNeededOn(7, playerUnits: 10), 10);
      expect(campaignThreeTroopsNeededOn(12, playerUnits: 10), 5);
      expect(campaignThreeTroopsNeededOn(17, playerUnits: 10), 0);
      expect(campaignThreeTroopsNeededOn(40, playerUnits: 10), 0);
      expect(campaignThreeTroopsNeededOn(200, playerUnits: 100), 0);
      expect(campaignThreeTroopsNeededOn(2000, playerUnits: 1000), 0);
    });

    test('an attack resets it, so the lead climbs back to 2', () {
      expect(campaignThreeValveReliefOn(11, lastAttackDay: 10), 0);
      expect(campaignThreeLeadNeededOn(11, lastAttackDay: 10), 2);
      expect(campaignThreeLeadNeededOn(12, lastAttackDay: 10), 1);
      expect(campaignThreeLeadNeededOn(13, lastAttackDay: 10), 0);
      expect(campaignThreeLeadNeededOn(5, lastAttackDay: 3), 2);
      expect(campaignThreeLeadNeededOn(6, lastAttackDay: 3), 1);
    });

    test('the AI reads its own valve the same way', () {
      final ai = CampaignThreeAi();
      expect(ai.leadNeededOn(5), 2);
      expect(ai.leadNeededOn(7), 0);
      expect(ai.troopsNeededOn(7, playerUnits: 9), 9);

      runDays(ai, 3, playerUnits: 0);

      expect(ai.dayOfLastAttack, 3);
      expect(ai.leadNeededOn(7), 0, reason: 'the day 5 gate still governs');
      expect(ai.troopsNeededOn(5, playerUnits: 9), 11);
    });

    test('a big player army holds it back, but never for good', () {
      final ai = CampaignThreeAi();
      final marched = runDays(ai, 30, playerUnits: 30);

      expect(marched, contains(2), reason: "part A's script ignores it");
      expect(marched, isNot(contains(3)));
      expect(marched, isNot(contains(4)));

      final goldGated = marched.where((day) => day > 2).toList();
      expect(goldGated, isNotEmpty);
      expect(goldGated.first, greaterThan(4));
    });

    test('and it marches even on an army it could never out-build', () {
      final ai = CampaignThreeAi();
      final marched = runDays(ai, 1200, playerUnits: 1000);
      final goldGated = marched.where((day) => day > 2).toList();

      expect(
        goldGated,
        isNotEmpty,
        reason: 'the valve let it march, hopelessly outnumbered or not',
      );
      expect(ai.attacksLaunched, greaterThan(1));
    });
  });

  group('6. a triggered attack is the ordinary defensive siege', () {
    testWidgets('the gold-gated attack opens the siege by itself', (
      tester,
    ) async {
      final game = await pumpCampaignThree(tester);
      expect(game.ai.dayLastTaken, 1);

      await endTurn(tester);
      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(game.ai.attacksLaunched, 1);
      await beatOffTheSiege(tester);
      expect(find.byType(BaseScreen), findsOneWidget);

      await endTurn(tester);

      expect(game.gameState.day, 3);
      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(playerIsDefending, isTrue);
      expect(game.ai.attacksLaunched, 2);
    });

    testWidgets('and it marches with its troops and its Onager', (
      tester,
    ) async {
      await pumpCampaignThree(tester);
      await endTurn(tester);
      await beatOffTheSiege(tester);
      await endTurn(tester);
      expect(find.byType(DeploymentScreen), findsOneWidget);

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final battle = tester
          .widget<BattleScreen>(find.byType(BattleScreen))
          .battle;

      final attackers = battle.units
          .where((unit) => unit.side == BattleRole.offense)
          .toList();
      expect(
        attackers.where((unit) => unit.type == UnitType.onager),
        hasLength(1),
        reason: "the garrison's Onager marched, as one shared pool",
      );
      expect(attackers.length, greaterThan(5));
      expect(battle.campaign, 3);
      expect(battle.playerSide, BattleRole.defense);
      expect(battle.captureSeconds, enemyCaptureSeconds);
    });

    testWidgets('a bigger player army keeps the AI at home', (tester) async {
      final game = await pumpCampaignThree(tester);
      game.gameState.addGold(100000);
      game.gameState.buyUnits(const <UnitType, int>{
        UnitType.infantry: 12,
        UnitType.archer: 13,
      });

      await endTurn(tester);
      expect(find.byType(DeploymentScreen), findsOneWidget, reason: 'day 2');
      await beatOffTheSiege(tester);

      for (final day in <int>[3, 4]) {
        await endTurn(tester);
        expect(game.gameState.day, day);
        expect(
          find.byType(DeploymentScreen),
          findsNothing,
          reason: 'still out-numbered on day $day',
        );
      }
      expect(game.ai.attacksLaunched, 1);
    });
  });
}
