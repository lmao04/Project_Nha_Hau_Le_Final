import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/wall_route.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/state/campaign_three_ai.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/campaign_circle.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

const CastlePart outerWestWall = CastlePart.wall(
  ring: 0,
  side: CastleSide.west,
);
const CastlePart outerWestGate = CastlePart.gate(
  ring: 0,
  side: CastleSide.west,
);
const CastlePart outerSouthGate = CastlePart.gate(
  ring: 0,
  side: CastleSide.south,
);
const CastlePart innerWestWall = CastlePart.wall(
  ring: 1,
  side: CastleSide.west,
);
const CastlePart innerWestGate = CastlePart.gate(
  ring: 1,
  side: CastleSide.west,
);

Castle get castle => BattleField.defenderCastle;

Rect stoneOf(CastlePart part) => CastleParts(castle).rectOf(part)!;

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
  int ladders = 0,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  laddersCarried: ladders,
);

BattleState battleWith(
  List<BattleUnit> units, {
  BattleRole playerSide = BattleRole.offense,
}) => BattleState(
  units: units,
  startingSeconds: 900,
  playerSide: playerSide,
  campaign: 3,
  random: const FixedRandom(doubleValue: 1),
);

void runFor(BattleState battle, double seconds) {
  for (var i = 0; i < (seconds / 0.2).round(); i++) {
    battle.tick(0.2);
  }
}

Offset outsideBothGates(double away) =>
    Offset(castle.footprint.left - away, castle.footprint.center.dy);

Future<CampaignProgress> pumpSelect(
  WidgetTester tester, {
  List<int> won = const <int>[],
}) async {
  await useLandscapeScreen(tester);
  final progress = CampaignProgress();
  await progress.load();
  for (final campaign in won) {
    await progress.recordVictory(campaign);
  }
  await tester.pumpWidget(
    MaterialApp(
      initialRoute: CampaignSelectScreen.routeName,
      onGenerateRoute: (settings) =>
          CampaignSelectScreen.route(progress: progress),
    ),
  );
  await tester.pumpAndSettle();
  return progress;
}

CampaignCircle circleFor(WidgetTester tester, int campaign) => tester
    .widgetList<CampaignCircle>(find.byType(CampaignCircle))
    .firstWhere((circle) => circle.campaign == campaign);

Future<void> tapCircle(WidgetTester tester, int campaign) async {
  await tester.tap(
    find.descendant(
      of: find.byWidget(circleFor(tester, campaign)),
      matching: find.byType(Container),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

BaseScreen baseOnScreen(WidgetTester tester) =>
    tester.widget<BaseScreen>(find.byType(BaseScreen));

CampaignThreeAi aiOf(BaseScreen base) => base.ai! as CampaignThreeAi;

Future<void> endTurn(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(GameButton, GameStrings.endTurn.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(DayTransitionScreen.visibleFor);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 400));
  await dismissAiAttackWarning(tester);
}

Map<UnitType, int> countsIn(List<ArmyGroup> army) {
  final counts = <UnitType, int>{};
  for (final group in army) {
    counts[group.unit] = (counts[group.unit] ?? 0) + group.quantity;
  }
  return counts;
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

  group('1. the double-wall castle', () {
    test('two rings: 2 gates and 3 stairways outside, 1 gate inside', () {
      expect(castle.rings, hasLength(2));
      expect(castle.outerRing.gates, hasLength(2));
      expect(castle.outerRing.stairways, hasLength(3));
      expect(castle.innerRing.gates, hasLength(1));
      expect(castle.innerRing.stairways, isEmpty);
      expect(campaignThreeCastle.stairwayCount, mostStairways);
      expect(castle.wallCount, 8, reason: 'four walls to a ring');
    });

    test('the gates face where they are meant to', () {
      expect(
        castle.outerRing.gates.map((gate) => gate.side),
        containsAll(<CastleSide>[CastleSide.west, CastleSide.south]),
      );
      expect(castle.innerRing.gates.single.side, CastleSide.west);
    });

    test('the inner ring stands inside the bailey, clear of the outer', () {
      final bailey = castle.outerRing.interior;
      final inner = castle.innerRing.footprint;

      expect(bailey.contains(inner.topLeft), isTrue);
      expect(bailey.contains(inner.bottomRight), isTrue);
      expect(inner.left - bailey.left, greaterThan(200));
      expect(inner.top - bailey.top, greaterThan(BattleField.unitRadius * 2));
      expect(
        bailey.bottom - inner.bottom,
        greaterThan(BattleField.unitRadius * 2),
      );
    });

    test('the base itself is inside the inner ring', () {
      expect(
        castle.innerRing.interior.contains(castle.courtyard.center),
        isTrue,
      );
    });

    test('both layers block an attacker, and both gates are shut to it', () {
      final parts = CastleParts(castle);

      for (final wall in <CastlePart>[outerWestWall, innerWestWall]) {
        expect(parts.isPassableFor(wall, BattleRole.offense), isFalse);
        expect(parts.isPassableFor(wall, BattleRole.defense), isFalse);
      }
      for (final gate in <CastlePart>[
        outerWestGate,
        outerSouthGate,
        innerWestGate,
      ]) {
        expect(
          parts.isPassableFor(gate, BattleRole.offense),
          isFalse,
          reason: 'shut to the attacker while it stands',
        );
        expect(
          parts.isPassableFor(gate, BattleRole.defense),
          isTrue,
          reason: "its owner's own way through",
        );
      }
    });

    test('a destroyed gate is open to everybody, like the other castles', () {
      final battle = battleWith(<BattleUnit>[
        soldier(UnitType.infantry, outsideBothGates(60)),
      ]);
      battle.destroyCastlePart(outerWestGate);

      expect(
        battle.castleParts.isPassableFor(outerWestGate, BattleRole.offense),
        isTrue,
      );
      expect(
        battle.castleParts.isPassableFor(outerWestGate, BattleRole.defense),
        isTrue,
      );
    });

    test('reaching the base really does take BOTH layers', () {
      final attacker = soldier(UnitType.infantry, outsideBothGates(80));
      final battle = battleWith(<BattleUnit>[attacker]);
      final base = castle.courtyard.center;

      battle.orderMove(attacker, base);
      runFor(battle, 60);
      expect(
        rectHoldsPoint(castle.rings.first.interior, attacker.position),
        isFalse,
        reason: 'not even into the bailey',
      );

      battle.destroyCastlePart(outerWestGate);
      battle.orderMove(attacker, base);
      runFor(battle, 60);
      expect(
        attacker.position.dx,
        greaterThan(castle.outerRing.interior.left),
        reason: 'through the outer gateway and into the bailey',
      );
      expect(
        rectHoldsPoint(castle.innerRing.interior, attacker.position),
        isFalse,
        reason: 'the inner gate still holds it out of the base',
      );

      battle.destroyCastlePart(innerWestGate);
      battle.orderMove(attacker, base);
      runFor(battle, 60);
      expect(attacker.position, base);
    });
  });

  group('2. the map and the castle it carries', () {
    test('the map is 2.2x the original width and 1.5x the height', () {
      expect(mapStretchFor(3).width, 2.2);
      expect(mapStretchFor(3).height, 1.5);
      expect(mapSizeFor(3).width, originalMapSize.width * 2.2);
      expect(mapSizeFor(3).height, originalMapSize.height * 1.5);
    });

    test('the castle covers close to 40% of it, and never over 41%', () {
      final share = campaignThreeCastle.areaFractionOf(mapSizeFor(3));

      expect(share, greaterThan(0.39));
      expect(share, lessThanOrEqualTo(0.41));
      expect(
        (share * 100).toStringAsFixed(1),
        '40.0',
        reason: 'it should read as 40% to one decimal place',
      );
    });

    test('it is the biggest castle in the game, and still fits its map', () {
      expect(campaignThreeCastle.area, greaterThan(campaignTwoCastle.area));
      expect(castle.footprint.left, greaterThan(BattleField.whole.left));
      expect(castle.footprint.right, lessThan(BattleField.whole.right));
      expect(castle.footprint.top, greaterThan(BattleField.whole.top));
      expect(castle.footprint.bottom, lessThan(BattleField.whole.bottom));
      expect(
        castle.footprint.top - BattleField.whole.top,
        greaterThan(BattleField.unitRadius * 2),
      );
    });
  });

  group('3. picking campaign 3 after a campaign 2 win', () {
    testWidgets('its circle is shut until campaign 2 is won', (tester) async {
      await pumpSelect(tester, won: <int>[1]);

      expect(circleFor(tester, 3).isUnlocked, isFalse);
      expect(find.text(CampaignSelectScreen.lockedHintFor(3)), findsOneWidget);

      await tapCircle(tester, 3);
      expect(find.byType(BaseScreen), findsNothing);
    });

    testWidgets('after a campaign 2 win it opens a real campaign 3', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1, 2]);
      expect(circleFor(tester, 3).isUnlocked, isTrue);

      await tapCircle(tester, 3);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(currentCampaign, 3);
      expect(BattleField.size.width, mapSizeFor(3).width);
      expect(castle.rings, hasLength(2));
    });

    testWidgets('day 1, 200 gold, and 2 Archers with 1 Infantry', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1, 2]);

      await tapCircle(tester, 3);
      final base = baseOnScreen(tester);

      expect(base.gameState.day, 1);
      expect(base.gameState.gold, GameState.startingGold);
      expect(base.gameState.gold, 200);
      expect(base.gameState.countOf(UnitType.archer), 2);
      expect(base.gameState.countOf(UnitType.infantry), 1);
      expect(base.gameState.totalUnits, 3);
      expect(
        find.text(GameStrings.goldOwned.fill(<Object?>[200])),
        findsOneWidget,
      );
      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[1])),
        findsOneWidget,
      );
    });

    test('which is more than campaigns 1 and 2 start with', () {
      expect(GameState.startingArmyFor(1), <UnitType, int>{UnitType.archer: 1});
      expect(GameState.startingArmyFor(2), <UnitType, int>{UnitType.archer: 1});
      expect(GameState.startingArmyFor(3), <UnitType, int>{
        UnitType.archer: 2,
        UnitType.infantry: 1,
      });
    });

    testWidgets('nothing campaign 2 ended with is carried into campaign 3', (
      tester,
    ) async {
      final progress = await pumpSelect(tester, won: <int>[1, 2]);

      await tapCircle(tester, 2);
      final campaignTwo = baseOnScreen(tester).gameState;
      campaignTwo.addGold(40000);
      campaignTwo.buyUnits(const <UnitType, int>{UnitType.cavalry: 4});
      await endTurn(tester);
      expect(campaignTwo.day, 2);

      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'flutter/navigation',
        const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
        (_) {},
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CampaignSelectScreen), findsOneWidget);

      await tapCircle(tester, 3);
      final campaignThree = baseOnScreen(tester).gameState;

      expect(campaignThree, isNot(same(campaignTwo)));
      expect(campaignThree.day, 1);
      expect(campaignThree.gold, 200);
      expect(campaignThree.countOf(UnitType.cavalry), 0);
      expect(campaignThree.totalUnits, 3);
      expect(progress.hasWon(1), isTrue);
      expect(progress.hasWon(2), isTrue);
    });
  });

  group('4. the day 2 scripted attack', () {
    test('the opening force is 1 Infantry, 3 Archers, 1 Cavalry, 1 Ladder', () {
      final ai = CampaignThreeAi();

      expect(countsIn(ai.attackForce), campaignThreeOpeningForce);
      expect(campaignThreeOpeningForce, <UnitType, int>{
        UnitType.infantry: 1,
        UnitType.archer: 3,
        UnitType.cavalry: 1,
        UnitType.ladder: 1,
      });
      expect(ai.dayLastTaken, 0);
      expect(totalUnitsIn(countsIn(ai.attackForce)), 6);
    });

    test('it marches on day 2, and day 2 only', () {
      final ai = CampaignThreeAi();

      expect(ai.startDay(1), isFalse, reason: 'day 1 is quiet');
      expect(ai.startDay(2), isTrue, reason: 'the scripted attack');
      expect(ai.attacksLaunched, 1);
      expect(campaignThreeScriptedAttackDay, 2);
    });

    test('a day already taken is never taken twice', () {
      final ai = CampaignThreeAi();
      expect(ai.startDay(2), isTrue);
      expect(ai.startDay(2), isFalse);
      expect(ai.attacksLaunched, 1);
    });

    testWidgets('one End Turn and the siege is on the screen by itself', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1, 2]);
      await tapCircle(tester, 3);
      final base = baseOnScreen(tester);
      expect(aiOf(base).dayLastTaken, 1);
      expect(find.byType(DeploymentScreen), findsNothing);

      await endTurn(tester);

      expect(base.gameState.day, 2);
      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(playerIsDefending, isTrue, reason: 'the defensive siege flow');
      expect(aiOf(base).attacksLaunched, 1);
      expect(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
        findsNothing,
      );
    });

    testWidgets('and the army that marches is the 1/3/1 with its Ladder', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1, 2]);
      await tapCircle(tester, 3);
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
      final counts = <UnitType, int>{};
      for (final unit in attackers) {
        counts[unit.type] = (counts[unit.type] ?? 0) + 1;
      }

      expect(counts, <UnitType, int>{
        UnitType.infantry: 1,
        UnitType.archer: 3,
        UnitType.cavalry: 1,
      });
      expect(
        attackers.fold<int>(0, (total, unit) => total + unit.laddersCarried),
        1,
      );
      expect(battle.campaign, 3);
      expect(battle.playerSide, BattleRole.defense);
      expect(battle.captureSeconds, enemyCaptureSeconds);
      expect(BattleField.size.width, mapSizeFor(3).width);
      expect(
        BattleField.defenderCastle.design.name,
        contains(playerCastleDesign.name),
      );
    });

    test('a Ladder carrier takes ordinary damage: no shield from it', () {
      final carrier = soldier(
        UnitType.infantry,
        const Offset(400, 200),
        ladders: 1,
      );
      final striker = soldier(
        UnitType.archer,
        const Offset(415, 200),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        carrier,
        striker,
      ], playerSide: BattleRole.defense);

      runFor(battle, 1.4);

      expect(
        carrier.health,
        lessThan(fullHealth),
        reason: 'carrying a Ladder protects the Ladder, never the carrier',
      );
    });
  });

  group('5. the garrison part A placed, and what part B does to it', () {
    test('it is 3 Infantry, 4 Archers, 5 Cavalry and 1 Onager, from day 1', () {
      final ai = CampaignThreeAi();

      expect(countsIn(ai.garrison), campaignThreeGarrison);
      expect(campaignThreeGarrison, <UnitType, int>{
        UnitType.infantry: 3,
        UnitType.archer: 4,
        UnitType.cavalry: 5,
        UnitType.onager: 1,
      });
      expect(totalUnitsIn(campaignThreeGarrison), 13);
      expect(ai.garrisonCountOf(UnitType.onager), 1);
    });

    test('the home army is the garrison plus the force camped outside', () {
      final ai = CampaignThreeAi();

      expect(ai.homeRoster, <UnitType, int>{
        UnitType.infantry: 3 + 1,
        UnitType.archer: 4 + 3,
        UnitType.cavalry: 5 + 1,
        UnitType.ladder: 1,
        UnitType.onager: 1,
      });
    });

    test("the garrison's own troops never march, so an attack cannot cost "
        'them', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      expect(ai.startDay(2), isTrue);
      final garrisonBefore = countsIn(ai.garrison);

      ai.recordAttackSurvivors(const <ArmyGroup>[
        ArmyGroup(unit: UnitType.archer, quantity: 1, healthPercent: 30),
      ]);

      expect(
        countsIn(ai.garrison),
        garrisonBefore,
        reason: 'it stayed at home, so it lost nothing',
      );
      expect(countsIn(ai.attackForce), <UnitType, int>{UnitType.archer: 1});
      expect(ai.attackForce.single.healthPercent, 30);
    });

    test('a wiped-out force leaves the garrison standing', () {
      final ai = CampaignThreeAi();
      ai.startDay(1);
      ai.startDay(2);
      final garrisonBefore = countsIn(ai.garrison);

      ai.recordAttackSurvivors(const <ArmyGroup>[]);

      expect(ai.attackForce, isEmpty);
      expect(countsIn(ai.garrison), garrisonBefore);
    });

    test('part B tops it up, so it does not stay at 3/4/5 for long', () {
      final ai = CampaignThreeAi();
      expect(countsIn(ai.garrison), campaignThreeGarrison);

      ai.startDay(1);

      expect(ai.garrisonCountOf(UnitType.infantry), 4);
      expect(ai.garrisonCountOf(UnitType.cavalry), 6);
    });
  });

  group('6. stairs and Ladders work the same on this castle', () {
    test('any of the 3 outer stairways serves the whole outer ring', () {
      final defender = soldier(
        UnitType.infantry,
        castle.outerRing.interior.centerLeft + const Offset(40, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);

      for (final side in CastleSide.values) {
        expect(
          battle.climbingPointFor(
            defender,
            CastlePart.wall(ring: 0, side: side),
          ),
          isNotNull,
          reason: 'outer ${side.name} wall',
        );
      }
    });

    test('and a unit really walks up and along it', () {
      final bailey = castle.outerRing.interior;
      final defender = soldier(
        UnitType.infantry,
        Offset(bailey.left + 60, bailey.top + 40),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);
      final loop = WallTopLoop.of(castle.outerRing);
      final spot = Offset(
        loop.walkway.left,
        loop.walkway.top + loop.walkway.height * 0.2,
      );

      expect(battle.orderAt(defender, spot), isTrue);
      expect(
        defender.waypoints.any(
          (leg) => castle.outerRing.stairways.any(
            (steps) => (steps.centre - leg).distance <= pathCellSize,
          ),
        ),
        isTrue,
        reason: 'it goes up by one of the three stairways',
      );

      runFor(battle, 90);

      expect(defender.position, spot);
      expect(defender.isClimbing, isFalse);
    });

    test('the inner ring has no steps, so its wall top needs a Ladder', () {
      final defender = soldier(
        UnitType.infantry,
        castle.innerRing.interior.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);

      expect(battle.climbingPointFor(defender, innerWestWall), isNull);
      expect(battle.climbingPointFor(defender, outerWestWall), isNotNull);
    });

    test('an attacker in the bailey can scale the inner wall', () {
      final stone = stoneOf(innerWestWall);
      final carrier = soldier(
        UnitType.infantry,
        Offset(stone.left - BattleField.unitRadius / 2, stone.center.dy - 60),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[carrier]);

      expect(battle.orderRaiseLadder(carrier, innerWestWall), isTrue);
      runFor(battle, 4);
      final ladder = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      expect(ladder.isRaisedLadder, isTrue);

      final climber = soldier(
        UnitType.infantry,
        Offset(stone.left - 80, stone.center.dy - 60),
      );
      battle.units.add(climber);

      expect(
        battle.climbingPointFor(climber, innerWestWall),
        ladder.position,
        reason: 'the Ladder it raised, at the spot it stands',
      );
      expect(
        battle.climbingPointFor(
          climber,
          const CastlePart.wall(ring: 1, side: CastleSide.east),
        ),
        isNull,
      );
      expect(battle.climbingPointFor(climber, outerWestWall), isNotNull);
    });

    test('an attacker outside the walls can use neither ring\'s steps', () {
      final attacker = soldier(UnitType.infantry, outsideBothGates(120));
      final battle = battleWith(<BattleUnit>[attacker]);

      for (var ring = 0; ring < castle.rings.length; ring++) {
        for (final side in CastleSide.values) {
          expect(
            battle.climbingPointFor(
              attacker,
              CastlePart.wall(ring: ring, side: side),
            ),
            isNull,
            reason: 'ring $ring, ${side.name}',
          );
        }
      }
    });
  });
}
