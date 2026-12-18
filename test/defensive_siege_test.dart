import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/battle_reserve.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/default_formation.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

BattleUnit defenderUnit(UnitType type, Offset at, {double? health}) =>
    BattleUnit(
      id: nextFieldUnitId(),
      type: type,
      side: BattleRole.defense,
      position: at,
      health: health,
    );

BattleUnit attackerUnit(UnitType type, Offset at, {double? health}) =>
    BattleUnit(
      id: nextFieldUnitId(),
      type: type,
      side: BattleRole.offense,
      position: at,
      health: health,
    );

BattleState defensiveBattle(
  List<BattleUnit> units, {
  int seconds = 300,
  Map<BattleRole, List<ReserveUnit>>? reserves,
}) => BattleState(
  units: units,
  startingSeconds: seconds,
  playerSide: BattleRole.defense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
  reserves: reserves,
);

DeploymentState deployedDefence(Map<UnitType, int> roster) =>
    DeploymentState(roster: roster, role: BattleRole.defense);

DeploymentState deployedSiege() => DeploymentState(
  roster: placeholderAttackerRoster,
  role: BattleRole.offense,
);

void main() {
  setUp(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.defense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('1. the map is mirrored', () {
    test('the player commands the defence, the AI the attack', () {
      expect(playerIsDefending, isTrue);
      expect(playerBattleRole, BattleRole.defense);
      expect(attackerBattleRole, BattleRole.offense);
    });

    test("the player's own castle stands at the LEFT end", () {
      final castle = BattleField.defenderCastle;
      final map = BattleField.whole;

      expect(castle.design.name, startsWith(playerCastleDesign.name));
      expect(castle.footprint.left, map.left + CastleDesign.groundMargin);
      expect(
        castle.footprint.right,
        lessThan(map.center.dx),
        reason: 'wholly in the left half',
      );
      expect(castle.footprint.width, playerCastleDesign.width);
      expect(castle.footprint.height, playerCastleDesign.height);
      expect(castle.footprint.center.dy, map.center.dy);
    });

    test("the attacker's zone is the RIGHT fifth", () {
      final zone = BattleField.attackerZone;
      final map = BattleField.whole;

      expect(zone.right, map.right);
      expect(zone.left, greaterThan(map.center.dx), reason: 'the right half');
      expect(zone.width, closeTo(map.width * attackerZoneFraction, 0.001));
      expect(zone.width, closeTo(map.width / 5, 0.001));
      expect(zone.top, map.top);
      expect(zone.bottom, map.bottom);
    });

    test('the castle and the attacker never share ground', () {
      expect(
        BattleField.defenderCastle.footprint.right,
        lessThan(BattleField.attackerZone.left),
      );
    });

    test('the castle is mirrored, so its gate faces the attacker', () {
      final castle = BattleField.defenderCastle;

      expect(attackerComesFrom, CastleSide.east);
      expect(playerCastleDesign.rings.first.gates.single.side, CastleSide.west);
      expect(
        playerCastleDesign.mirrored.rings.first.gates.single.side,
        CastleSide.east,
      );
      final gate = castle.frontGate;
      expect(gate.side, CastleSide.east);
      expect(
        gate.rect.center.dx,
        greaterThan(castle.footprint.center.dx),
        reason: 'on the attacker-facing face',
      );
      expect(castle.gateFacing(CastleSide.east), gate);
    });

    test('its two stairways are untouched, being north and south', () {
      final mirrored = playerCastleDesign.mirrored.rings.first;

      expect(
        mirrored.stairways.map((steps) => steps.side),
        containsAll(<CastleSide>[CastleSide.north, CastleSide.south]),
      );
      expect(mirrored.stairways, hasLength(2));
    });

    test('the attacker lines run from its own end towards the castle', () {
      final zone = BattleField.attackerZone;

      expect(BattleField.lineOneX, lessThan(BattleField.lineTwoX));
      expect(BattleField.lineTwoX, lessThan(BattleField.lineThreeX));
      for (final x in <double>[
        BattleField.lineOneX,
        BattleField.lineTwoX,
        BattleField.lineThreeX,
      ]) {
        expect(x, greaterThanOrEqualTo(zone.left));
        expect(x, lessThanOrEqualTo(zone.right));
      }
    });

    test('an offensive battle is exactly as it was', () {
      playerBattleRole = BattleRole.offense;

      expect(attackerComesFrom, CastleSide.west);
      expect(BattleField.attackerZone.left, BattleField.whole.left);
      expect(
        BattleField.defenderCastle.footprint.right,
        BattleField.whole.right - CastleDesign.groundMargin,
      );
      expect(BattleField.defenderCastle.design.name, campaignOneCastle.name);
      expect(BattleField.lineOneX, greaterThan(BattleField.lineThreeX));
    });
  });

  group('2. deployment with the roles reversed', () {
    test('the player may stand units anywhere in their own castle', () {
      final castle = BattleField.defenderCastle;

      expect(BattleField.zoneFor(BattleRole.defense), castle.deployZone);
      expect(castle.deployZone, castle.footprint);
      expect(
        BattleField.canDeploy(BattleRole.defense, castle.footprint.center),
        isTrue,
      );
      expect(
        BattleField.canDeploy(
          BattleRole.defense,
          castle.outerRing.wallOn(CastleSide.east).center,
        ),
        isTrue,
      );
      expect(
        BattleField.canDeploy(BattleRole.defense, BattleField.whole.center),
        isFalse,
      );
    });

    test('a unit dropped outside slides back into the castle', () {
      final castle = BattleField.defenderCastle;

      final pulledBack = BattleField.clampIntoZone(
        BattleRole.defense,
        BattleField.whole.centerRight,
      );

      expect(BattleField.canDeploy(BattleRole.defense, pulledBack), isTrue);
      expect(pulledBack.dx, castle.footprint.right);
    });

    test('the default formation mans the EAST wall, the one under threat', () {
      final defence = deployedDefence(const <UnitType, int>{
        UnitType.archer: 6,
        UnitType.infantry: 2,
        UnitType.cavalry: 1,
      });
      final castle = BattleField.defenderCastle;
      final eastWall = castle.outerRing.wallOn(CastleSide.east);
      final westWall = castle.outerRing.wallOn(CastleSide.west);

      final archers = defence.deployed
          .where((unit) => unit.type == UnitType.archer)
          .toList();
      final onTheWall = archers
          .where((unit) => eastWall.inflate(1).contains(unit.position!))
          .toList();

      expect(onTheWall, hasLength(wallArcherCapacity));
      for (final archer in archers) {
        expect(
          westWall.contains(archer.position!),
          isFalse,
          reason: 'nobody mans the wall the attacker never reaches',
        );
      }
      final overflow = archers.where(
        (unit) => !eastWall.inflate(1).contains(unit.position!),
      );
      expect(overflow, hasLength(2));
      for (final archer in overflow) {
        expect(archer.position!.dx, lessThan(castle.frontGate.rect.left));
        expect(castle.footprint.contains(archer.position!), isTrue);
      }
    });

    test('everybody else stands in the courtyard', () {
      final defence = deployedDefence(const <UnitType, int>{
        UnitType.archer: 2,
        UnitType.infantry: 3,
        UnitType.cavalry: 1,
        UnitType.onager: 1,
      });
      final yard = BattleField.defenderCastle.courtyard;

      for (final unit in defence.deployed.where(
        (unit) => unit.type != UnitType.archer && unit.type != UnitType.ladder,
      )) {
        expect(
          yard.inflate(1).contains(unit.position!),
          isTrue,
          reason: '${unit.type.displayName} at ${unit.position}',
        );
      }
    });

    test('the besieging army takes the mirrored fifth, in three lines', () {
      final siege = deployedSiege();
      final zone = BattleField.attackerZone;

      expect(
        siege.deployed.where((unit) => unit.type != UnitType.ladder),
        hasLength(deploymentUnitCap),
      );
      expect(siege.reserve, isEmpty);
      expect(
        siege.deployed.where((unit) => unit.type == UnitType.onager),
        hasLength(1),
        reason: 'the siege has to be able to breach',
      );

      for (final unit in siege.deployed) {
        final at = unit.position;
        if (at == null) {
          continue;
        }
        expect(zone.inflate(1).contains(at), isTrue, reason: '$unit');
      }

      final lines = siege.deployed
          .where((unit) => unit.position != null)
          .map((unit) => unit.position!.dx)
          .toSet();
      expect(lines, hasLength(3));
      final archerX = siege.deployed
          .firstWhere((unit) => unit.type == UnitType.archer)
          .position!
          .dx;
      final onagerX = siege.deployed
          .firstWhere((unit) => unit.type == UnitType.onager)
          .position!
          .dx;
      expect(
        archerX,
        lessThan(onagerX),
        reason: 'the Archers are nearer the castle than the Onager',
      );
    });

    test('its Infantry carry the two Ladders, as always', () {
      final siege = deployedSiege();

      final ladders = siege.deployed
          .where((unit) => unit.type == UnitType.ladder)
          .toList();
      expect(ladders, hasLength(2));
      for (final ladder in ladders) {
        final carrier = siege.deployed.firstWhere(
          (unit) => unit.id == ladder.carrierId,
        );
        expect(carrier.type.canCarryLadder, isTrue);
      }
    });

    test('the defence formation can be asked to face either way', () {
      final units = <FieldUnit>[
        for (var i = 0; i < 4; i++)
          FieldUnit(id: nextFieldUnitId(), type: UnitType.archer),
      ];
      final castle = BattleField.defenderCastle;

      DefaultFormation.apply(
        units,
        BattleRole.defense,
        castle: castle,
        facing: CastleSide.east,
      );
      final facingEast = units.map((unit) => unit.position!.dx).toSet();

      DefaultFormation.apply(
        units,
        BattleRole.defense,
        castle: castle,
        facing: CastleSide.west,
      );
      final facingWest = units.map((unit) => unit.position!.dx).toSet();

      expect(facingEast, isNot(facingWest));
      expect(facingEast.single, greaterThan(facingWest.single));
    });
  });

  group('3. the battle runs with the player defending', () {
    test('both sides fight, and the player commands the defenders', () {
      final defender = defenderUnit(UnitType.infantry, const Offset(300, 176));
      final attacker = attackerUnit(UnitType.infantry, const Offset(320, 176));
      final battle = defensiveBattle(<BattleUnit>[defender, attacker]);

      expect(battle.playerIsAttacking, isFalse);
      expect(battle.isPlayerUnit(defender), isTrue);
      expect(battle.isPlayerUnit(attacker), isFalse);

      battle.tick(3);

      expect(attacker.health, lessThan(fullHealth), reason: 'the player hit');
      expect(defender.health, lessThan(fullHealth), reason: 'and was hit');
    });

    test('only the player can order their own units about', () {
      final defender = defenderUnit(UnitType.infantry, const Offset(300, 176));
      final attacker = attackerUnit(UnitType.cavalry, const Offset(900, 176));
      final battle = defensiveBattle(<BattleUnit>[defender, attacker]);

      expect(battle.select(defender), isTrue);
      expect(battle.orderMove(defender, const Offset(320, 176)), isTrue);
      expect(battle.select(attacker), isFalse);
      expect(battle.orderMove(attacker, const Offset(100, 176)), isFalse);
    });

    test('the castle belongs to the player, so they cannot batter it', () {
      final defender = defenderUnit(UnitType.onager, const Offset(300, 176));
      final attacker = attackerUnit(UnitType.onager, const Offset(900, 176));
      final battle = defensiveBattle(<BattleUnit>[defender, attacker]);
      final wall = battle.castleParts.wallSections.first;

      expect(BattleState.castleOwner, BattleRole.defense);
      expect(battle.isEnemyCastleFor(defender), isFalse);
      expect(battle.isEnemyCastleFor(attacker), isTrue);
      expect(battle.orderAttackCastle(defender, wall), isFalse);
    });

    test('the player cannot be ordered to batter their own castle', () {
      final onager = defenderUnit(UnitType.onager, const Offset(300, 176));
      final carrier = defenderUnit(UnitType.infantry, const Offset(300, 200));
      carrier.laddersCarried = 1;
      final battle = defensiveBattle(<BattleUnit>[
        onager,
        carrier,
        attackerUnit(UnitType.archer, const Offset(1000, 176)),
      ]);
      final ownWall = battle.castleParts.wallSections.first;

      expect(battle.orderAttackCastle(onager, ownWall), isFalse);
      expect(onager.attackTargetPart, isNull);
      expect(battle.orderRaiseLadder(carrier, ownWall), isFalse);
      expect(carrier.isScaling, isFalse);

      final stone = battle.castleParts.rectOf(ownWall)!;
      expect(battle.orderAt(carrier, stone.center), isTrue);
      expect(carrier.attackTargetPart, isNull);
    });

    test('the clock is the defence clock for this campaign', () {
      expect(battleSeconds(campaign: 1, role: BattleRole.defense), 300);
      expect(
        battleSeconds(campaign: currentCampaign, role: playerBattleRole),
        300,
      );
    });

    test(
      "the player's reserves come on at random, the AI's counter-picked",
      () {
        final battle = defensiveBattle(
          <BattleUnit>[
            defenderUnit(UnitType.infantry, const Offset(300, 176)),
            attackerUnit(UnitType.infantry, const Offset(900, 176)),
          ],
          reserves: <BattleRole, List<ReserveUnit>>{
            BattleRole.defense: <ReserveUnit>[
              ReserveUnit(id: nextFieldUnitId(), type: UnitType.archer),
            ],
            BattleRole.offense: <ReserveUnit>[
              ReserveUnit(id: nextFieldUnitId(), type: UnitType.cavalry),
            ],
          },
        );

        expect(battle.reserveCountOf(BattleRole.defense), 1);
        expect(battle.reserveCountOf(BattleRole.offense), 1);
      },
    );

    test('a defender reserve arrives at the back of the yard', () {
      final castle = BattleField.defenderCastle;

      final spot = reserveSpawnSpot(
        BattleRole.defense,
        castle: castle,
        taken: const <Offset>[],
      );

      expect(castle.courtyard.inflate(1).contains(spot), isTrue);
      expect(spot.dx, lessThan(castle.courtyard.center.dx));
    });

    test('an attacker reserve arrives in the mirrored fifth', () {
      final spot = reserveSpawnSpot(
        BattleRole.offense,
        castle: BattleField.defenderCastle,
        taken: const <Offset>[],
      );

      expect(BattleField.attackerZone.inflate(1).contains(spot), isTrue);
      expect(spot.dx, greaterThan(BattleField.whole.center.dx));
    });
  });

  group('4. winning and losing, the other way round', () {
    test('the player WINS when the attackers are all destroyed', () {
      final doomed = attackerUnit(
        UnitType.infantry,
        const Offset(320, 176),
        health: 1,
      );
      final battle = defensiveBattle(<BattleUnit>[
        defenderUnit(UnitType.infantry, const Offset(300, 176)),
        doomed,
      ]);

      battle.tick(1);

      expect(battle.outcome, BattleOutcome.defenderWon);
      expect(battle.playerWon, isTrue);
      expect(battle.endReason, BattleEndReason.armyDestroyed);
    });

    test('the player WINS when the clock runs out', () {
      final battle = defensiveBattle(<BattleUnit>[
        defenderUnit(UnitType.infantry, const Offset(300, 176)),
        attackerUnit(UnitType.archer, const Offset(1000, 176)),
      ], seconds: 2);

      battle.tick(3);

      expect(battle.isTimeUp, isTrue);
      expect(battle.outcome, BattleOutcome.defenderWon);
      expect(battle.playerWon, isTrue, reason: 'the base held');
      expect(battle.endReason, BattleEndReason.timeRanOut);
    });

    test('the player LOSES when every defender is destroyed', () {
      final lastDefender = defenderUnit(
        UnitType.infantry,
        const Offset(320, 176),
        health: 1,
      );
      final battle = defensiveBattle(<BattleUnit>[
        lastDefender,
        attackerUnit(UnitType.infantry, const Offset(300, 176)),
      ]);

      battle.tick(2);

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.playerWon, isFalse);
      expect(battle.endReason, BattleEndReason.armyDestroyed);
    });

    test('the player LOSES when the attacker holds the base for 50 s', () {
      final yard = BattleField.defenderCastle.courtyard;
      final insideTheBase = attackerUnit(
        UnitType.infantry,
        Offset(yard.right - 20, yard.center.dy),
      );
      final battle = defensiveBattle(<BattleUnit>[
        defenderUnit(UnitType.archer, Offset(yard.left + 10, yard.center.dy)),
        insideTheBase,
      ]);

      expect(battle.captureSeconds, enemyCaptureSeconds);
      expect(battle.captureSeconds, 50);
      expect(battle.captureSeconds, isNot(playerCaptureSeconds));

      for (var second = 0; second < 49; second++) {
        battle.tick(1);
      }
      expect(battle.isOver, isFalse, reason: 'still holding at 49 s');
      expect(battle.secondsHoldingBase, closeTo(49, 0.001));

      battle.tick(1);

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.playerWon, isFalse);
      expect(battle.endReason, BattleEndReason.baseCaptured);
    });

    test('the count resets if the attacker is driven out of the base', () {
      final yard = BattleField.defenderCastle.courtyard;
      final raider = attackerUnit(
        UnitType.infantry,
        Offset(yard.right - 20, yard.center.dy),
      );
      final battle = defensiveBattle(<BattleUnit>[
        defenderUnit(UnitType.archer, Offset(yard.left + 10, yard.center.dy)),
        raider,
      ]);
      for (var second = 0; second < 20; second++) {
        battle.tick(1);
      }
      expect(battle.secondsHoldingBase, closeTo(20, 0.001));

      raider.position = BattleField.attackerZone.center;
      battle.tick(1);

      expect(battle.secondsHoldingBase, 0);
      expect(battle.isOver, isFalse);
    });
  });
}
