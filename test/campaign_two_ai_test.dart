import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_survivors.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/campaign_two_ai.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/game_button.dart';

import 'package:nha_hau_le/widgets/ai_attack_warning_dialog.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

CampaignTwoAi fixedRollAi() =>
    CampaignTwoAi(random: const FixedRandom(intValue: 0));

UnitType get fixedRollExtra => campaignTwoExtraUnitChoices.first;

List<int> runDaysTo(CampaignTwoAi ai, int upTo) {
  final attacked = <int>[];
  for (var day = 1; day <= upTo; day++) {
    if (ai.startDay(day)) {
      attacked.add(day);
    }
  }
  return attacked;
}

Map<UnitType, int> countsIn(List<ArmyGroup> army) {
  final counts = <UnitType, int>{};
  for (final group in army) {
    counts[group.unit] = (counts[group.unit] ?? 0) + group.quantity;
  }
  return counts;
}

Map<UnitType, int> marchingCounts(CampaignTwoAi ai) => countsIn(ai.attackForce);

int extrasIn(Map<UnitType, int> force) {
  var extras = 0;
  for (final type in campaignTwoExtraUnitChoices) {
    extras += (force[type] ?? 0) - (campaignTwoAttackBaseForce[type] ?? 0);
  }
  return extras;
}

BattleUnit playerDefender(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
);

BattleUnit aiAttacker(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
  health: health,
);

const Offset openGround = Offset(100, 150);

({BattleUnit player, BattleUnit ai, BattleState battle}) duelIn(int campaign) {
  final player = playerDefender(UnitType.infantry, openGround);
  final ai = aiAttacker(UnitType.infantry, openGround + const Offset(20, 0));
  return (
    player: player,
    ai: ai,
    battle: BattleState(
      units: <BattleUnit>[player, ai],
      startingSeconds: 300,
      playerSide: BattleRole.defense,
      campaign: campaign,
      random: const FixedRandom(doubleValue: 1),
    ),
  );
}

List<ArmyGroup> groupsFor(Iterable<BattleUnit> units) => <ArmyGroup>[
  for (final unit in units)
    ArmyGroup(unit: unit.type, quantity: 1, healthPercent: unit.health.round()),
];

Future<BattleState> startTheBattle(WidgetTester tester) async {
  await tester.tap(find.text(GameStrings.startBattle.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return tester.widget<BattleScreen>(find.byType(BattleScreen)).battle;
}

Future<GameState> pumpCampaignTwoBase(
  WidgetTester tester,
  CampaignTwoAi ai,
) async {
  await useLandscapeScreen(tester);
  final gameState = GameState.newCampaign();
  await tester.pumpWidget(
    MaterialApp(
      home: BaseScreen(gameState: gameState, ai: ai),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return gameState;
}

Future<void> endTurn(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(GameButton, GameStrings.endTurn.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(DayTransitionScreen.visibleFor);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 400));
  await dismissAiAttackWarning(tester);
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 2;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('0. the setup campaign 2 was already given', () {
    test('its map is 2x the original width and 1.2x the height', () {
      final stretch = mapStretchFor(2);
      expect(stretch.width, 2.0);
      expect(stretch.height, 1.2);
      expect(mapSizeFor(2).width, originalMapSize.width * 2);
      expect(mapSizeFor(2).height, originalMapSize.height * 1.2);
    });

    test('its castle is middling: 27-33% of that map', () {
      final share = campaignTwoCastle.areaFractionOf(mapSizeFor(2));
      expect(share, greaterThanOrEqualTo(0.27));
      expect(share, lessThanOrEqualTo(0.33));
    });

    test('its castle has one wall ring, 1 gate and 2 stairways', () {
      expect(campaignTwoCastle.rings, hasLength(1));
      expect(campaignTwoCastle.rings.single.gates, hasLength(1));
      expect(campaignTwoCastle.rings.single.stairways, hasLength(2));
    });

    test('the player starts it with 200 gold and 1 Archer', () {
      final state = GameState.newCampaign();
      expect(state.day, 1);
      expect(state.gold, 200);
      expect(GameState.startingGold, 200);
      expect(state.countOf(UnitType.archer), 1);
      expect(state.totalUnits, 1);
      expect(state.army.single.healthPercent, ArmyGroup.fullHealthPercent);
    });

    test('it uses the DEFAULT Earn Gold timer, not campaign 1 speed', () {
      expect(campaignTimerMultiplier(2), defaultCampaignTimerMultiplier);
      expect(campaignTimerMultiplier(2), 1.0);
      expect(campaignTimerMultiplier(1), 0.7);
      expect(tapTargetLifeSeconds(2), baseTargetLifeSeconds);
      expect(
        tapTargetLifeSeconds(2),
        lessThan(tapTargetLifeSeconds(1)),
        reason: 'campaign 1 gives the player longer; campaign 2 does not',
      );
    });
  });

  group('1. 4900 gold a day, and the day 1-2 attack force', () {
    test('the daily income is 4900', () {
      expect(campaignTwoDailyGold, 4900);
    });

    test('day 1 pays 4900 and spends it on the first attack force', () {
      final ai = fixedRollAi();

      expect(ai.startDay(1), isFalse, reason: 'day 1 is not an attack day');

      expect(marchingCounts(ai), <UnitType, int>{
        UnitType.infantry: 2,
        UnitType.archer: 2,
        UnitType.ladder: 1,
      });
      expect(ai.gold, 300);
    });

    test('by the end of day 2 the force is exactly 2/3/2 and a Ladder', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 2);

      expect(marchingCounts(ai), campaignTwoAttackBaseForce);
      expect(campaignTwoAttackBaseForce, <UnitType, int>{
        UnitType.infantry: 2,
        UnitType.archer: 3,
        UnitType.cavalry: 2,
        UnitType.ladder: 1,
      });
      expect(totalPriceOf(campaignTwoAttackBaseForce), 8800);
      expect(ai.gold, campaignTwoDailyGold * 2 - 8800);
    });

    test('it buys no garrison before the first attack day', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 2);

      expect(ai.garrison, isEmpty);
    });

    test('unspent gold piles up: no cap, no carryover limit', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 6);
      expect(ai.gold, greaterThan(campaignTwoDailyGold));

      final before = ai.gold;
      ai.startDay(7);

      expect(ai.gold, before + campaignTwoDailyGold);
    });
  });

  group('2. the day 3 attack, automatic, through the defensive siege', () {
    test('day 3 is the first attack day and it marches', () {
      final ai = fixedRollAi();

      expect(runDaysTo(ai, 6), <int>[3]);
      expect(ai.attacksLaunched, 1);
      expect(campaignTwoFirstAttackDay, 3);
    });

    test('it marches with 2 Infantry, 3 Archers, 2 Cavalry, 1 Ladder', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 2);

      expect(ai.startDay(3), isTrue);
      expect(marchingCounts(ai), campaignTwoAttackBaseForce);
      expect(totalUnitsIn(marchingCounts(ai)), 8);
      expect(ai.plannedForceFor(3), campaignTwoAttackBaseForce);
    });

    testWidgets('End Turn to day 3 opens the siege with no player input', (
      tester,
    ) async {
      final ai = fixedRollAi();
      final gameState = await pumpCampaignTwoBase(tester, ai);

      expect(ai.dayLastTaken, 1);
      expect(find.byType(DeploymentScreen), findsNothing);

      await endTurn(tester);
      expect(gameState.day, 2);
      expect(find.byType(DeploymentScreen), findsNothing);

      await endTurn(tester);

      expect(gameState.day, 3);
      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
        findsNothing,
      );
      expect(playerIsDefending, isTrue);
      expect(ai.attacksLaunched, 1);
    });

    testWidgets('the army that really marches is the AI\'s attack force', (
      tester,
    ) async {
      final ai = fixedRollAi();
      await pumpCampaignTwoBase(tester, ai);
      await endTurn(tester);
      await endTurn(tester);

      expect(
        tester.widget<DeploymentScreen>(find.byType(DeploymentScreen)).ai,
        same(ai),
      );

      final battle = await startTheBattle(tester);
      final attackers = battle.units
          .where((unit) => unit.side == BattleRole.offense)
          .toList();

      expect(countsIn(groupsFor(attackers)), <UnitType, int>{
        UnitType.infantry: 2,
        UnitType.archer: 3,
        UnitType.cavalry: 2,
      });
      expect(
        attackers.fold<int>(0, (total, unit) => total + unit.laddersCarried),
        1,
      );
      expect(battle.reserveOf(BattleRole.offense), isEmpty);
      expect(attackers, hasLength(7));
    });

    testWidgets('what survives the siege goes back into the AI army', (
      tester,
    ) async {
      final ai = fixedRollAi();
      await pumpCampaignTwoBase(tester, ai);
      await endTurn(tester);
      await endTurn(tester);
      final battle = await startTheBattle(tester);

      final attackers = battle.units
          .where((unit) => unit.side == BattleRole.offense)
          .toList();
      attackers.firstWhere((unit) => unit.type == UnitType.infantry).health =
          40;
      attackers.firstWhere((unit) => unit.type == UnitType.archer).health = 0;
      battle.tick(0.016);
      await tester.pump();

      battle.retreat();
      await tester.pump();

      expect(ai.attackForceCountOf(UnitType.archer), 2);
      expect(ai.attackForceCountOf(UnitType.infantry), 2);
      expect(ai.attackForceCountOf(UnitType.ladder), 1);
      expect(
        ai.attackForce.any(
          (group) =>
              group.unit == UnitType.infantry && group.healthPercent == 40,
        ),
        isTrue,
      );
    });

    testWidgets('the siege is already up when the day card closes', (
      tester,
    ) async {
      final ai = fixedRollAi();
      await pumpCampaignTwoBase(tester, ai);
      await endTurn(tester);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.endTurn.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(DayTransitionScreen), findsOneWidget);

      await tester.pump(DayTransitionScreen.visibleFor);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(DayTransitionScreen), findsNothing);
      expect(find.byType(AiAttackWarningDialog), findsOneWidget);
      expect(
        find.byType(DeploymentScreen),
        findsNothing,
        reason: 'the warning comes first, and OK is what starts the battle',
      );

      await dismissAiAttackWarning(tester);
      expect(find.byType(DeploymentScreen), findsOneWidget);
    });

    test('the AI capture time is the 50 s one, not the player 45 s', () {
      playerBattleRole = BattleRole.defense;
      final duel = duelIn(2);

      expect(duel.battle.captureSeconds, enemyCaptureSeconds);
      expect(enemyCaptureSeconds, 50);
      expect(playerCaptureSeconds, 45);
    });
  });

  group('3. the 4/4/4 garrison, and survivors keep their health', () {
    test('the garrison it keeps is 4 Infantry, 4 Archers, 4 Cavalry', () {
      expect(campaignTwoGarrison, <UnitType, int>{
        UnitType.infantry: 4,
        UnitType.archer: 4,
        UnitType.cavalry: 4,
      });
      expect(totalUnitsIn(campaignTwoGarrison), 12);
    });

    test('it starts on the garrison on day 3 and finishes it by day 5', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 3);

      expect(countsIn(ai.garrison), <UnitType, int>{
        UnitType.infantry: 4,
        UnitType.archer: 1,
      });

      ai.startDay(4);
      expect(ai.garrisonCountOf(UnitType.archer), 4);
      expect(ai.garrisonCountOf(UnitType.cavalry), lessThan(4));

      ai.startDay(5);
      expect(countsIn(ai.garrison), campaignTwoGarrison);
    });

    test('the garrison is topped up before the next attack force', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 3);
      ai.recordAttackSurvivors(const <ArmyGroup>[]);

      ai.startDay(4);

      expect(ai.garrisonCountOf(UnitType.archer), 4);
      expect(ai.garrisonCountOf(UnitType.cavalry), 1);
      expect(totalUnitsIn(marchingCounts(ai)), 1);
      expect(ai.gold, lessThan(priceOf(UnitType.archer)));
    });

    test('survivors come home hurt, and are not healed or counted', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 3);

      ai.recordAttackSurvivors(const <ArmyGroup>[
        ArmyGroup(unit: UnitType.infantry, quantity: 1),
        ArmyGroup(unit: UnitType.infantry, quantity: 1, healthPercent: 40),
      ]);

      expect(ai.attackForceCountOf(UnitType.infantry), 2);
      expect(ai.attackForceCountOf(UnitType.archer), 0);
      final hurt = ai.attackForce.firstWhere(
        (group) => group.healthPercent == 40,
      );
      expect(hurt.quantity, 1);

      runDaysTo(ai, 6);
      expect(countsIn(ai.garrison), campaignTwoGarrison);
      expect(ai.attackForceCountOf(UnitType.infantry), greaterThanOrEqualTo(2));

      expect(
        ai.attackForce.any((group) => group.healthPercent == 40),
        isTrue,
        reason: 'nothing heals the AI army',
      );
    });

    test('the next attack is built on top of the survivors', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 3);
      ai.recordAttackSurvivors(const <ArmyGroup>[]);
      expect(ai.attackForce, isEmpty);

      runDaysTo(ai, 7);
      expect(marchingCounts(ai)[UnitType.infantry], 3);
      expect(marchingCounts(ai)[UnitType.archer], 3);
      expect(marchingCounts(ai)[UnitType.cavalry], 2);
    });

    test("survivorsOf reads a battle's survivors at their real health", () {
      final standing = aiAttacker(UnitType.infantry, openGround, health: 37.9);
      final carrier = aiAttacker(
        UnitType.archer,
        openGround + const Offset(40, 0),
      )..laddersCarried = 1;
      final destroyed = aiAttacker(
        UnitType.cavalry,
        openGround + const Offset(80, 0),
        health: 0,
      );
      final playerUnit = playerDefender(
        UnitType.infantry,
        openGround + const Offset(300, 0),
      );
      final battle = BattleState(
        units: <BattleUnit>[standing, carrier, destroyed, playerUnit],
        startingSeconds: 300,
        playerSide: BattleRole.defense,
        campaign: 2,
      );

      final survivors = countsIn(survivorsOf(battle, BattleRole.offense));

      expect(survivors, <UnitType, int>{
        UnitType.infantry: 1,
        UnitType.archer: 1,
        UnitType.ladder: 1,
      });
      expect(survivorHealthPercent(37.9), 37);
      expect(survivorHealthPercent(0.4), 1);
      expect(survivorHealthPercent(100), 100);
    });

    test('a hurt survivor fights its next battle still hurt', () {
      final hurt = DeploymentState.fromArmy(
        army: const <ArmyGroup>[
          ArmyGroup(unit: UnitType.infantry, quantity: 1, healthPercent: 40),
        ],
        role: BattleRole.offense,
      );
      final player = DeploymentState(
        roster: const <UnitType, int>{UnitType.archer: 1},
        role: BattleRole.defense,
      );
      final battle = BattleState.fromDeployment(
        player: player,
        enemy: hurt,
        startingSeconds: 300,
        campaign: 2,
      );

      final attacker = battle.units.firstWhere(
        (unit) => unit.side == BattleRole.offense,
      );
      expect(attacker.health, 40);
    });
  });

  group('3b. the player attacking the AI meets its home army', () {
    test('the home army is the garrison plus whoever is standing about', () {
      final ai = fixedRollAi();

      runDaysTo(ai, 2);
      expect(ai.homeRoster, campaignTwoAttackBaseForce);

      runDaysTo(ai, 5);
      expect(ai.homeRoster, <UnitType, int>{
        UnitType.infantry: 4 + 3,
        UnitType.archer: 4 + 3,
        UnitType.cavalry: 4 + 2,
        UnitType.ladder: 1,
      });
      expect(
        ai.homeRoster,
        isNot(placeholderEnemyRoster),
        reason: 'the old 12-unit fixture is not what defends any more',
      );
    });

    testWidgets('that is the army the deployment screen really gives it', (
      tester,
    ) async {
      final ai = fixedRollAi();
      runDaysTo(ai, 5);
      await useLandscapeScreen(tester);

      playerBattleRole = BattleRole.offense;
      final gameState = GameState.newCampaign()..addGold(100000);
      gameState.buyUnits(const <UnitType, int>{UnitType.infantry: 1});

      await tester.pumpWidget(
        MaterialApp(
          home: DeploymentScreen(gameState: gameState, ai: ai),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final battle = await startTheBattle(tester);
      final defenders = battle.units
          .where((unit) => unit.side == BattleRole.defense)
          .toList();

      expect(defenders, hasLength(deploymentUnitCap));
      expect(
        defenders.length + battle.reserveOf(BattleRole.defense).length,
        totalUnitsIn(ai.homeRoster) - ai.homeRoster[UnitType.ladder]!,
        reason: 'Ladders are equipment and never join a reserve',
      );
      expect(
        defenders.every((unit) => unit.type != UnitType.onager),
        isTrue,
        reason: "the placeholder's Onager is gone: the AI never built one",
      );
    });
  });

  group('4. day 7, 11 and 15 each add one more random unit', () {
    test('the attack days are 3, then every 4 days', () {
      expect(campaignTwoDaysBetweenAttacks, 4);
      final attackDays = <int>[
        for (var day = 1; day <= 20; day++)
          if (isCampaignTwoAttackDay(day)) day,
      ];
      expect(attackDays, <int>[3, 7, 11, 15, 19]);
    });

    test('attack 1 has no extras, then 1, 2, 3', () {
      final ai = fixedRollAi();

      expect(ai.extraUnitsForAttack(1), isEmpty);
      expect(ai.extraUnitsForAttack(2), hasLength(1));
      expect(ai.extraUnitsForAttack(3), hasLength(2));
      expect(ai.extraUnitsForAttack(4), hasLength(3));

      expect(extrasIn(ai.plannedForceFor(3)), 0);
      expect(extrasIn(ai.plannedForceFor(7)), 1);
      expect(extrasIn(ai.plannedForceFor(11)), 2);
      expect(extrasIn(ai.plannedForceFor(15)), 3);
    });

    test('each attack really marches with one more than the last', () {
      final ai = fixedRollAi();
      final extrasPerAttack = <int>[];
      for (var day = 1; day <= 15; day++) {
        if (ai.startDay(day)) {
          extrasPerAttack.add(extrasIn(marchingCounts(ai)));
          ai.recordAttackSurvivors(ai.attackForce);
        }
      }

      expect(extrasPerAttack, <int>[0, 1, 2, 3]);
    });

    test('an extra is always one of the three troop types', () {
      final ai = CampaignTwoAi(random: Random(20261024));
      final extras = ai.extraUnitsForAttack(60);

      expect(extras, hasLength(59));
      for (final extra in extras) {
        expect(campaignTwoExtraUnitChoices, contains(extra));
      }
      expect(extras, isNot(contains(UnitType.ladder)));
      expect(extras, isNot(contains(UnitType.onager)));
      expect(
        extras.toSet().length,
        greaterThan(1),
        reason: 'it really is random, not one type every time',
      );
    });

    test('an extra once rolled never changes', () {
      final ai = CampaignTwoAi(random: Random(7));
      final firstTwo = ai.extraUnitsForAttack(3);

      expect(ai.extraUnitsForAttack(3), firstTwo);
      expect(ai.extraUnitsForAttack(5).take(2), firstTwo);
      expect(ai.extraUnitsRolled.take(2), firstTwo);
    });
  });

  group('5. exactly one Onager, from day 15 only', () {
    test('no Onager is planned before the day 15 attack', () {
      final ai = fixedRollAi();

      expect(ai.plannedForceFor(3)[UnitType.onager], isNull);
      expect(ai.plannedForceFor(7)[UnitType.onager], isNull);
      expect(ai.plannedForceFor(11)[UnitType.onager], isNull);
      expect(ai.plannedForceFor(15)[UnitType.onager], 1);
      expect(ai.plannedForceFor(19)[UnitType.onager], 1);
      expect(campaignTwoOnagerFromAttack, 4);
      expect(campaignTwoAttackNumberOn(15), 4);
    });

    test('the first three attacks march without one', () {
      final ai = fixedRollAi();
      for (var day = 1; day <= 11; day++) {
        if (ai.startDay(day)) {
          expect(
            marchingCounts(ai)[UnitType.onager],
            isNull,
            reason: 'no Onager before day 15',
          );
          ai.recordAttackSurvivors(ai.attackForce);
        }
      }
      expect(ai.onagersBuilt, 0);
    });

    test('the day 15 attack has exactly one', () {
      final ai = fixedRollAi();
      for (var day = 1; day <= 15; day++) {
        if (ai.startDay(day)) {
          ai.recordAttackSurvivors(ai.attackForce);
        }
      }

      expect(ai.attackForceCountOf(UnitType.onager), 1);
      expect(ai.onagersBuilt, 1);
    });

    test('it never builds a second one, however long the campaign runs', () {
      final ai = fixedRollAi();
      for (var day = 1; day <= 40; day++) {
        if (ai.startDay(day)) {
          ai.recordAttackSurvivors(ai.attackForce);
        }
      }

      expect(ai.onagersBuilt, campaignTwoOnagerLimit);
      expect(ai.onagersBuilt, 1);
      expect(ai.attackForceCountOf(UnitType.onager), 1);
      expect(ai.garrisonCountOf(UnitType.onager), 0);
    });

    test('an Onager lost on day 15 is never replaced', () {
      final ai = fixedRollAi();
      for (var day = 1; day <= 15; day++) {
        if (ai.startDay(day)) {
          ai.recordAttackSurvivors(
            ai.attackForce.where((group) => group.unit != UnitType.onager),
          );
        }
      }
      expect(ai.attackForceCountOf(UnitType.onager), 0);

      runDaysTo(ai, 40);

      expect(ai.attackForceCountOf(UnitType.onager), 0);
      expect(ai.onagersBuilt, 1, reason: 'built once, for the whole campaign');
    });
  });

  group('5b. the growing force against the 12-unit field cap', () {
    test('the 4th attack still fits on the field exactly', () {
      final ai = fixedRollAi();
      for (var day = 1; day <= 15; day++) {
        if (ai.startDay(day)) {
          ai.recordAttackSurvivors(ai.attackForce);
        }
      }
      final force = DeploymentState.fromArmy(
        army: ai.attackForce,
        role: BattleRole.offense,
      );

      expect(force.slotsUsed, lessThanOrEqualTo(deploymentUnitCap));
      expect(force.reserve, isEmpty);
    });

    test('the 6th attack (day 23) is the first to leave the Onager behind', () {
      final ai = fixedRollAi();
      for (var day = 1; day <= 23; day++) {
        if (ai.startDay(day)) {
          ai.recordAttackSurvivors(ai.attackForce);
        }
      }
      final force = DeploymentState.fromArmy(
        army: ai.attackForce,
        role: BattleRole.offense,
      );

      expect(force.slotsUsed, deploymentUnitCap);
      expect(force.reserve.map((unit) => unit.type), <UnitType>[
        UnitType.onager,
      ]);
    });
  });

  group('6. it attacks on schedule even when it cannot afford the force', () {
    CampaignTwoAi latePaidAi() => fixedRollAi()..startDay(3);

    test('it marches anyway, with less than it planned', () {
      final ai = latePaidAi();

      expect(ai.attacksLaunched, 1, reason: 'it did attack on day 3');
      expect(marchingCounts(ai), isNot(campaignTwoAttackBaseForce));
      expect(
        totalUnitsIn(marchingCounts(ai)),
        lessThan(totalUnitsIn(campaignTwoAttackBaseForce)),
      );
      expect(ai.plannedForceFor(3), campaignTwoAttackBaseForce);
    });

    test(
      'the schedule does not slip: the next attacks are still 7, 11, 15',
      () {
        final ai = latePaidAi();
        final attacked = <int>[];
        for (var day = 4; day <= 16; day++) {
          if (ai.startDay(day)) {
            attacked.add(day);
          }
        }

        expect(attacked, <int>[7, 11, 15]);
      },
    );

    test('the attack day is decided by the day, never by the gold', () {
      final ai = fixedRollAi();
      runDaysTo(ai, 4);
      expect(ai.startDay(5), isFalse);
      expect(ai.startDay(6), isFalse);
      expect(ai.startDay(7), isTrue);
    });

    test('a day already taken is never paid or spent twice', () {
      final ai = fixedRollAi();
      ai.startDay(1);
      final gold = ai.gold;
      final force = marchingCounts(ai);

      expect(ai.startDay(1), isFalse);
      expect(ai.gold, gold);
      expect(marchingCounts(ai), force);
    });
  });

  group('7. the reaction speed is 90%, not campaign 1\'s 75%', () {
    test('the multiplier comes from the 90% reaction speed', () {
      expect(campaignTwoAiReactionSpeed, 0.9);
      expect(campaignTwoAiReactionDelayMultiplier, closeTo(10 / 9, 0.0001));
      expect(reactionDelayMultiplierFor(2), closeTo(10 / 9, 0.0001));
      expect(reactionDelaySecondsFor(2), closeTo(1.1111, 0.0001));
    });

    test(
      'it is quicker off the mark than campaign 1, and still slower than normal',
      () {
        expect(reactionDelaySecondsFor(1), closeTo(1.3333, 0.0001));
        expect(
          reactionDelaySecondsFor(2),
          lessThan(reactionDelaySecondsFor(1)),
        );
        expect(reactionDelaySecondsFor(2), greaterThan(attackRate));
      },
    );

    test('it is the AI that waits, never the player army', () {
      final duel = duelIn(2);

      expect(duel.battle.reactionDelayFor(duel.player), 0);
      expect(duel.battle.reactionDelayFor(duel.ai), closeTo(1.1111, 0.0001));
    });

    test('at 1.2 s campaign 2 has answered and campaign 1 has not', () {
      final two = duelIn(2);
      final one = duelIn(1);

      two.battle.tick(1.2);
      one.battle.tick(1.2);

      expect(
        two.player.health,
        lessThan(fullHealth),
        reason: "campaign 2's AI answers after 1.111 s",
      );
      expect(
        one.player.health,
        fullHealth,
        reason: "campaign 1's garrison is still noticing at 1.2 s",
      );

      one.battle.tick(0.2);
      expect(one.player.health, lessThan(fullHealth));
    });

    test('once engaged, both AIs strike at the ordinary rate', () {
      final duel = duelIn(2);
      duel.battle.tick(1.2);
      final afterFirst = duel.player.health;

      duel.battle.tick(attackRate);
      expect(duel.player.health, lessThan(afterFirst));
    });
  });
}
