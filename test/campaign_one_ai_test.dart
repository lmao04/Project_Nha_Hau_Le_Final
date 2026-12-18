import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/launch_attack_dialog.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

BattleUnit playerUnit(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
);

BattleUnit garrisonUnit(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
);

const Random neverMisses = FixedRandom(doubleValue: 1);

BattleState campaignOneBattle(List<BattleUnit> units) => BattleState(
  units: units,
  startingSeconds: 300,
  playerSide: BattleRole.offense,
  campaign: 1,
  random: neverMisses,
);

const Offset openGround = Offset(100, 150);

Future<({GameState gameState, BattleState battle})> pumpIntoBattle(
  WidgetTester tester, {
  Map<UnitType, int> army = const <UnitType, int>{UnitType.infantry: 2},
}) async {
  await useLandscapeScreen(tester);
  final gameState = GameState()..addGold(1000000);
  gameState.buyUnits(army);

  await tester.pumpWidget(MaterialApp(home: BaseScreen(gameState: gameState)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  await tester.tap(
    find.widgetWithText(GameButton, GameStrings.launchAttack.text),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await pressLaunchAttackButton(tester, Icons.check);

  await tester.tap(find.text(GameStrings.startBattle.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));

  final battle = tester.widget<BattleScreen>(find.byType(BattleScreen)).battle;
  return (gameState: gameState, battle: battle);
}

DeploymentState deployedGarrison() =>
    DeploymentState(roster: enemyRosterFor(1), role: BattleRole.defense);

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('1. the garrison is always 2 Infantry, 2 Archers, 1 Cavalry', () {
    test('that is what the config says, and it is five units', () {
      expect(campaignOneGarrison, <UnitType, int>{
        UnitType.infantry: 2,
        UnitType.archer: 2,
        UnitType.cavalry: 1,
      });
      expect(totalUnitsIn(campaignOneGarrison), 5);
      expect(campaignOneGarrison[UnitType.onager], isNull);
      expect(campaignOneGarrison[UnitType.ladder], isNull);
    });

    test('campaign 1 fields it, and the other campaigns do not', () {
      expect(enemyRosterFor(1), campaignOneGarrison);
      expect(enemyRosterFor(2), placeholderEnemyRoster);
      expect(enemyRosterFor(3), placeholderEnemyRoster);
    });

    test('every unit of it starts on the field, so there is no reserve', () {
      final garrison = deployedGarrison();

      expect(garrison.deployed, hasLength(5));
      expect(garrison.reserve, isEmpty);
      expect(
        totalUnitsIn(campaignOneGarrison),
        lessThan(deploymentUnitCap),
        reason: 'five units never fill the 12 slots',
      );
    });

    test('with an empty reserve, no reinforcement can ever walk on', () {
      final player = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 2},
        role: BattleRole.offense,
      );
      final battle = BattleState.fromDeployment(
        player: player,
        enemy: deployedGarrison(),
        startingSeconds: 300,
        campaign: 1,
      );

      expect(battle.reserveCountOf(BattleRole.defense), 0);
      expect(battle.troopsOn(BattleRole.defense), 5);

      for (final unit
          in battle.units
              .where((unit) => unit.side == BattleRole.defense)
              .take(4)
              .toList()) {
        unit.health = 0;
      }
      battle.tick(0.1);

      expect(battle.reserveCountOf(BattleRole.defense), 0);
      expect(battle.troopsOn(BattleRole.defense), 1, reason: 'nobody came');
    });

    testWidgets('it is the same garrison on day 1 and on day 6', (
      tester,
    ) async {
      final gameState = GameState();
      for (var day = 1; day <= 6; day++) {
        expect(gameState.day, day);
        expect(enemyRosterFor(currentCampaign), campaignOneGarrison);
        gameState.advanceToNextDay();
      }
      gameState.addGold(50000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 10});
      expect(enemyRosterFor(currentCampaign), campaignOneGarrison);
    });

    testWidgets('the real deployment screen puts those five on the field', (
      tester,
    ) async {
      final run = await pumpIntoBattle(tester);

      final garrison = run.battle.units
          .where((unit) => unit.side == BattleRole.defense)
          .toList();
      expect(garrison, hasLength(5));
      expect(
        garrison.where((unit) => unit.type == UnitType.infantry),
        hasLength(2),
      );
      expect(
        garrison.where((unit) => unit.type == UnitType.archer),
        hasLength(2),
      );
      expect(
        garrison.where((unit) => unit.type == UnitType.cavalry),
        hasLength(1),
      );
    });

    testWidgets('it defends campaign 1 own small castle', (tester) async {
      final run = await pumpIntoBattle(tester);
      final castle = BattleField.defenderCastle;

      expect(castle.design.name, enemyCastleFor(1).name);
      expect(castle.rings, hasLength(1), reason: 'one wall ring');
      expect(castle.gateCount, 1);
      expect(castle.stairwayCount, 1);
      for (final unit in run.battle.units.where(
        (unit) => unit.side == BattleRole.defense,
      )) {
        expect(
          castle.footprint.inflate(1).contains(unit.position),
          isTrue,
          reason: '${unit.type.displayName} at ${unit.position}',
        );
      }
    });

    test('the default formation puts its Archers on the wall', () {
      final castle = BattleField.defenderCastle;
      final wall = castle.outerRing.wallOn(CastleSide.west);
      final garrison = deployedGarrison();

      final archers = garrison.deployed
          .where((unit) => unit.type == UnitType.archer)
          .toList();
      expect(archers, hasLength(2));
      for (final archer in archers) {
        expect(
          wall.contains(archer.position!),
          isTrue,
          reason: 'Archer at ${archer.position} is not on the wall',
        );
      }
      expect(archers.length, lessThanOrEqualTo(wallArcherCapacity));

      for (final unit in garrison.deployed.where(
        (unit) => unit.type != UnitType.archer,
      )) {
        final where = unit.position!;
        expect(
          wall.contains(where),
          isFalse,
          reason: '${unit.type.displayName} is on the wall',
        );
        expect(
          castle.courtyard.inflate(1).contains(where),
          isTrue,
          reason: '${unit.type.displayName} at $where is not in the yard',
        );
      }
    });
  });

  group('2. the garrison never attacks the player base', () {
    testWidgets('ending six turns never starts a battle', (tester) async {
      await useLandscapeScreen(tester);
      final gameState = GameState();
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      for (var turn = 0; turn < 6; turn++) {
        await tester.tap(
          find.widgetWithText(GameButton, GameStrings.endTurn.text),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(DayTransitionScreen), findsOneWidget);
        expect(find.byType(BattleScreen), findsNothing);
        expect(find.byType(DeploymentScreen), findsNothing);

        await tester.pump(DayTransitionScreen.visibleFor);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(BattleScreen), findsNothing);
        expect(find.byType(DeploymentScreen), findsNothing);
      }

      expect(gameState.day, 7);
      expect(find.byType(BattleScreen), findsNothing);
      expect(find.byType(DeploymentScreen), findsNothing);
    });

    testWidgets('the player is the attacker in every battle it can start', (
      tester,
    ) async {
      final run = await pumpIntoBattle(tester);

      expect(run.battle.playerSide, BattleRole.offense);
      expect(run.battle.playerIsAttacking, isTrue);
      expect(BattleState.castleOwner, BattleRole.defense);
    });
  });

  group('3. the garrison fights back but never moves', () {
    test('it strikes a player unit that walks into its reach', () {
      final attacker = playerUnit(UnitType.infantry, openGround);
      final defender = garrisonUnit(
        UnitType.infantry,
        openGround + const Offset(20, 0),
      );
      final battle = campaignOneBattle(<BattleUnit>[attacker, defender]);

      battle.tick(5);

      expect(
        attacker.health,
        lessThan(fullHealth),
        reason: 'the garrison hit back',
      );
      expect(defender.isAttacking, isTrue);
    });

    test('it never leaves the spot it was deployed on', () {
      final attacker = playerUnit(UnitType.infantry, openGround);
      final defender = garrisonUnit(
        UnitType.infantry,
        openGround + const Offset(20, 0),
      );
      final stoodAt = defender.position;
      final battle = campaignOneBattle(<BattleUnit>[attacker, defender]);

      for (var second = 0; second < 60; second++) {
        battle.tick(1);
      }

      expect(defender.position, stoodAt, reason: 'no chasing, no flanking');
      expect(defender.hasOrder, isFalse);
      expect(defender.target, isNull);
      expect(defender.waypoint, isNull);
      expect(defender.isClimbing, isFalse);
    });

    test('a player unit out of reach is not chased', () {
      final faraway = playerUnit(UnitType.infantry, openGround);
      final defender = garrisonUnit(
        UnitType.infantry,
        openGround + const Offset(400, 0),
      );
      final stoodAt = defender.position;
      final battle = campaignOneBattle(<BattleUnit>[faraway, defender]);

      battle.tick(30);

      expect(defender.position, stoodAt);
      expect(defender.isAttacking, isFalse);
      expect(faraway.health, fullHealth, reason: 'never reached');
    });

    test('the garrison cannot be given an order, so nothing can move it', () {
      final defender = garrisonUnit(UnitType.infantry, openGround);
      final battle = campaignOneBattle(<BattleUnit>[
        playerUnit(UnitType.infantry, openGround + const Offset(200, 0)),
        defender,
      ]);

      expect(battle.select(defender), isFalse);
      expect(battle.orderMove(defender, const Offset(300, 200)), isFalse);
      expect(battle.stopUnit(defender), isFalse);
      expect(defender.target, isNull);
    });

    testWidgets('a whole real battle leaves the garrison where it stood', (
      tester,
    ) async {
      final run = await pumpIntoBattle(tester);
      final garrison = run.battle.units
          .where((unit) => unit.side == BattleRole.defense)
          .toList();
      final stoodAt = <int, Offset>{
        for (final unit in garrison) unit.id: unit.position,
      };

      for (var minute = 0; minute < 2; minute++) {
        await tester.pump(const Duration(minutes: 1));
      }

      for (final unit in garrison) {
        expect(
          unit.position,
          stoodAt[unit.id],
          reason: '${unit.type.displayName} moved',
        );
      }
    });
  });

  group('4. the reaction delay is 75% speed', () {
    test('the multiplier comes from the 75% reaction speed', () {
      expect(passiveAiReactionSpeed, 0.75);
      expect(passiveAiReactionDelayMultiplier, closeTo(4 / 3, 0.0001));
      expect(reactionDelayMultiplierFor(1), closeTo(4 / 3, 0.0001));
      expect(reactionDelaySecondsFor(1), closeTo(1.3333, 0.0001));
      expect(
        reactionDelaySecondsFor(1),
        greaterThan(attackRate),
        reason: 'longer than the gap between two ordinary strikes',
      );
    });

    test("campaign 1's is the slowest of the three", () {
      expect(
        reactionDelaySecondsFor(1),
        greaterThan(reactionDelaySecondsFor(2)),
      );
      expect(reactionDelaySecondsFor(2), greaterThan(0));
      expect(reactionDelayMultiplierFor(3), instantReactionDelayMultiplier);
      expect(reactionDelaySecondsFor(3), 0);
    });

    test('it is the AI that waits, never the player army', () {
      final attacker = playerUnit(UnitType.infantry, openGround);
      final defender = garrisonUnit(
        UnitType.infantry,
        openGround + const Offset(20, 0),
      );
      final battle = campaignOneBattle(<BattleUnit>[attacker, defender]);

      expect(battle.reactionDelayFor(attacker), 0);
      expect(battle.reactionDelayFor(defender), closeTo(1.3333, 0.0001));
    });

    test(
      'the garrison needs 1.333 s to answer, the player strikes at once',
      () {
        final attacker = playerUnit(UnitType.infantry, openGround);
        final defender = garrisonUnit(
          UnitType.infantry,
          openGround + const Offset(20, 0),
        );
        final battle = campaignOneBattle(<BattleUnit>[attacker, defender]);

        battle.tick(1);
        expect(defender.health, lessThan(fullHealth), reason: 'player struck');
        expect(
          attacker.health,
          fullHealth,
          reason: 'the garrison is still reacting at 1 s',
        );

        battle.tick(0.5);
        expect(attacker.health, lessThan(fullHealth));
      },
    );

    test('a normal-speed enemy answers inside that first second', () {
      final attacker = playerUnit(UnitType.infantry, openGround);
      final defender = garrisonUnit(
        UnitType.infantry,
        openGround + const Offset(20, 0),
      );
      final battle = BattleState(
        units: <BattleUnit>[attacker, defender],
        startingSeconds: 300,
        playerSide: BattleRole.offense,
        campaign: campaignWithoutReactionDelay,
        random: neverMisses,
      );

      battle.tick(1);

      expect(
        attacker.health,
        lessThan(fullHealth),
        reason: 'a normal unit has already hit back after 1 s',
      );
    });

    test('once engaged it strikes at the ordinary rate, not slower', () {
      final attacker = playerUnit(UnitType.infantry, openGround);
      final defender = garrisonUnit(
        UnitType.archer,
        openGround + const Offset(20, 0),
      );
      final battle = campaignOneBattle(<BattleUnit>[attacker, defender]);

      battle.tick(1.4);
      final afterFirst = attacker.health;
      battle.tick(3);

      final archerOnInfantry = damagePerHitArcherOnInfantry;
      expect(
        afterFirst - attacker.health,
        closeTo(3 * archerOnInfantry, 0.001),
      );
    });

    test('a threat that leaves and comes back is noticed again', () {
      final attacker = playerUnit(UnitType.infantry, openGround);
      final defender = garrisonUnit(
        UnitType.infantry,
        openGround + const Offset(20, 0),
      );
      final battle = campaignOneBattle(<BattleUnit>[attacker, defender]);

      battle.tick(2);
      expect(attacker.health, lessThan(fullHealth));

      attacker.position = openGround + const Offset(-400, 0);
      battle.tick(1);
      expect(defender.isAttacking, isFalse);

      attacker.position = openGround + const Offset(20, 0);
      final healthOnReturn = attacker.health;
      battle.tick(1);
      expect(
        attacker.health,
        healthOnReturn,
        reason: 'noticing a new threat starts over',
      );
      battle.tick(0.5);
      expect(attacker.health, lessThan(healthOnReturn));
    });

    test('the delay does not slow down how fast anything walks', () {
      final walker = playerUnit(UnitType.infantry, openGround);
      final battle = campaignOneBattle(<BattleUnit>[
        walker,
        garrisonUnit(UnitType.infantry, openGround + const Offset(600, 0)),
      ]);
      battle.orderMove(walker, openGround + const Offset(200, 0));

      battle.tick(1);

      expect(walker.position.dx, closeTo(openGround.dx + unitSpeed, 0.001));
    });
  });

  group('5. the Launch Attack popup reads the garrison', () {
    testWidgets('it lists 2 Infantry, 2 Archers, 1 Cavalry and totals 5', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(1000000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 2});

      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final popup = tester.widget<LaunchAttackDialog>(
        find.byType(LaunchAttackDialog),
      );
      expect(popup.enemyRoster, campaignOneGarrison);
      expect(popup.enemyUnits, 5);

      expect(find.text(UnitType.infantry.displayName), findsOneWidget);
      expect(find.text(UnitType.archer.displayName), findsOneWidget);
      expect(find.text(UnitType.cavalry.displayName), findsOneWidget);
      expect(find.text('2'), findsNWidgets(2), reason: 'Infantry and Archers');
      expect(find.text('1'), findsOneWidget, reason: 'the Cavalry');
      expect(find.text(UnitType.onager.displayName), findsNothing);
      expect(find.text(UnitType.ladder.displayName), findsNothing);
      expect(
        find.text(GameStrings.totalEnemyUnits.fill(<Object?>[5])),
        findsOneWidget,
      );
    });

    testWidgets('the wording turns over at seven player units', (tester) async {
      await pumpIntoBattle(tester);
      expect(
        playerArmyIsLower(playerUnits: 6, enemyUnits: 5),
        isTrue,
        reason: 'one ahead is not enough',
      );
      expect(playerArmyIsLower(playerUnits: 7, enemyUnits: 5), isFalse);
    });

    testWidgets('a six-unit army still reads as the lower one', (tester) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(1000000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 6});

      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(LaunchAttackDialog.lowerArmyMessage), findsOneWidget);
    });

    testWidgets('a seven-unit army reads as engaging the enemy', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(1000000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 7});

      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(LaunchAttackDialog.engagingMessage), findsOneWidget);
    });
  });

  group('6. the Earn Gold timer is still slowed to 0.7', () {
    test('campaign 1 runs its minigame at 0.7 speed', () {
      expect(campaignTimerMultiplier(1), 0.7);
      expect(campaignTimerMultiplier(2), 1.0);
      expect(campaignTimerMultiplier(3), 1.0);
    });

    test('which gives the longer times on screen', () {
      expect(tapTargetLifeSeconds(1), closeTo(2.29, 0.01));
      expect(slideTargetLifeSeconds(1), closeTo(2.69, 0.01));
      expect(tapTargetLifeSeconds(1), greaterThan(tapTargetLifeSeconds(2)));
      expect(slideTargetLifeSeconds(1), greaterThan(slideTargetLifeSeconds(2)));
    });

    test('the campaign the game starts on is 1, so that is what applies', () {
      expect(currentCampaign, 1);
      expect(campaignTimerMultiplier(currentCampaign), 0.7);
    });
  });

  group('the campaign 1 map is the one that was already built', () {
    test('1.5x wide, 1.0x tall', () {
      expect(mapStretchFor(1).width, 1.5);
      expect(mapStretchFor(1).height, 1.0);
      expect(mapSizeFor(1).width, 1140);
      expect(mapSizeFor(1).height, 248);
    });

    test('its castle is the small one, 20-25% of that map', () {
      final castle = enemyCastleFor(1);
      final share = (castle.width * castle.height) / mapSizeFor(1).area;

      expect(share, greaterThanOrEqualTo(0.20));
      expect(share, lessThanOrEqualTo(0.25));
      expect(castle.rings, hasLength(1), reason: 'one wall ring');
      expect(castle.gateCount, 1);
      expect(castle.stairwayCount, 1);
    });
  });
}

const double damagePerHitArcherOnInfantry = 7 * 1.5;
