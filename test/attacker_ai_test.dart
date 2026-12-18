import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/attacker_ai.dart';
import 'package:nha_hau_le/battle/attacker_ai_config.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_reserve.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

BattleUnit attacker(
  UnitType type,
  Offset at, {
  double? health,
  int laddersCarried = 0,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
  health: health,
  laddersCarried: laddersCarried,
);

BattleUnit defender(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
  health: health,
);

BattleState siege(
  List<BattleUnit> units, {
  int seconds = 300,
  Map<BattleRole, List<ReserveUnit>>? reserves,
}) => BattleState(
  units: units,
  startingSeconds: seconds,
  playerSide: BattleRole.defense,
  campaign: 2,
  random: const FixedRandom(doubleValue: 1),
  reserves: reserves,
);

Offset get muster => Offset(BattleField.attackerZone.center.dx, 180);

Castle get castle => BattleField.defenderCastle;

CastlePart get frontWall => CastlePart.wall(ring: 0, side: attackerComesFrom);

CastlePart get frontGate => CastlePart.gate(ring: 0, side: attackerComesFrom);

BattleUnit standLadderAgainstFrontWall(BattleState battle) {
  final stone = battle.castleParts.rectOf(frontWall)!;
  final ladder = BattleUnit(
    id: nextFieldUnitId(),
    type: UnitType.ladder,
    side: BattleRole.offense,
    position: nearestPointOn(stone, muster),
    isFixedInPlace: true,
    isRaisedLadder: true,
  );
  battle.units.add(ladder);
  return ladder;
}

void run(BattleState battle, double seconds) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (battle.isStopped) {
      return;
    }
  }
}

void main() {
  setUp(() {
    currentCampaign = 2;
    playerBattleRole = BattleRole.defense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('0. the AI exists on the attacking side only', () {
    test('a battle the AI attacks in has a brain behind the siege', () {
      final battle = siege(<BattleUnit>[attacker(UnitType.infantry, muster)]);

      expect(battle.playerIsAttacking, isFalse);
      expect(battle.attackerAi, isNotNull);
      expect(AttackerAi.side, BattleState.attackerSide);
    });

    test('a battle the PLAYER attacks in has none', () {
      playerBattleRole = BattleRole.offense;
      final battle = BattleState(
        units: <BattleUnit>[
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.infantry,
            side: BattleRole.offense,
            position: const Offset(200, 180),
          ),
        ],
        startingSeconds: 300,
        playerSide: BattleRole.offense,
        campaign: 2,
      );

      expect(
        battle.attackerAi,
        isNull,
        reason: 'the attacking side is the player\'s to command',
      );
    });

    test('it never commands the player, and the player never commands it', () {
      final mine = attacker(UnitType.infantry, muster);
      final theirs = defender(UnitType.infantry, castle.courtyard.center);
      final battle = siege(<BattleUnit>[mine, theirs]);

      expect(battle.orderMove(theirs, muster), isTrue);
      expect(battle.orderMove(mine, muster), isFalse);
      expect(battle.orderMove(mine, muster, byAi: true), isTrue);
      expect(
        battle.orderMove(theirs, muster, byAi: true),
        isFalse,
        reason: 'the AI must never be able to command the player',
      );
    });
  });

  group('1. it picks the branch its siege equipment allows', () {
    test('a Ladder and somebody to carry it is branch A', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster, laddersCarried: 1),
        attacker(UnitType.onager, muster),
      ]);

      expect(
        battle.attackerAi!.plan,
        AttackPlan.ladderEscalade,
        reason: 'a Ladder wins even with an Onager standing there',
      );
    });

    test('an Onager and no Ladder is branch B', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster),
        attacker(UnitType.onager, muster),
      ]);

      expect(battle.attackerAi!.plan, AttackPlan.onagerBombardment);
    });

    test('no siege equipment at all is branch C', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster),
        attacker(UnitType.cavalry, muster),
      ]);

      expect(battle.attackerAi!.plan, AttackPlan.gateRush);
    });

    test('a Ladder nobody can carry is no Ladder at all', () {
      expect(UnitType.cavalry.canCarryLadder, isFalse);
      final battle = siege(<BattleUnit>[
        attacker(UnitType.cavalry, muster, laddersCarried: 1),
        attacker(UnitType.onager, muster),
      ]);

      expect(battle.attackerAi!.plan, AttackPlan.onagerBombardment);
    });

    test('losing the carrier mid-battle drops branch A to branch B', () {
      final carrier = attacker(
        UnitType.infantry,
        muster,
        laddersCarried: 1,
        health: 1,
      );
      final battle = siege(<BattleUnit>[
        carrier,
        attacker(UnitType.onager, muster),
        attacker(UnitType.infantry, muster),
      ]);
      expect(battle.attackerAi!.plan, AttackPlan.ladderEscalade);

      carrier.health = 0;
      battle.tick(0.1);

      expect(battle.attackerAi!.plan, AttackPlan.onagerBombardment);
    });

    test('losing the Onager too drops it all the way to branch C', () {
      final onager = attacker(UnitType.onager, muster, health: 1);
      final battle = siege(<BattleUnit>[
        onager,
        attacker(UnitType.infantry, muster),
      ]);
      expect(battle.attackerAi!.plan, AttackPlan.onagerBombardment);

      onager.health = 0;
      battle.tick(0.1);

      expect(battle.attackerAi!.plan, AttackPlan.gateRush);
    });

    test('a Ladder already RAISED keeps it in branch A', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster, laddersCarried: 1),
        attacker(UnitType.onager, muster),
      ]);
      final wallStone = battle.castleParts.rectOf(frontWall)!;
      battle.units.add(
        BattleUnit(
          id: nextFieldUnitId(),
          type: UnitType.ladder,
          side: BattleRole.offense,
          position: nearestPointOn(wallStone, muster),
          isFixedInPlace: true,
          isRaisedLadder: true,
        ),
      );
      for (final unit in battle.units) {
        unit.laddersCarried = 0;
      }

      expect(battle.attackerAi!.plan, AttackPlan.ladderEscalade);
      expect(battle.attackerAi!.scaledWall, isNull, reason: 'not read yet');
    });

    test('a branch only ever falls back, never climbs', () {
      final battle = siege(<BattleUnit>[attacker(UnitType.infantry, muster)]);
      final seen = <AttackPlan>{};
      run(battle, 5);
      seen.add(battle.attackerAi!.plan);

      expect(seen, <AttackPlan>{AttackPlan.gateRush});
    });
  });

  group('2. branch A: over the wall, then the gate', () {
    test('the Archers line up a full shot from the front wall', () {
      final archer = attacker(UnitType.archer, muster);
      final battle = siege(<BattleUnit>[
        archer,
        attacker(UnitType.infantry, muster, laddersCarried: 1),
      ]);

      run(battle, 60);

      final stone = battle.castleParts.rectOf(frontWall)!;
      final away = distanceToRect(stone, archer.position);
      expect(
        away,
        closeTo(attackRangeOf(UnitType.archer).furthest, lineSpacing),
        reason: 'stood off at its maximum reach, not in melee range',
      );
      expect(
        away,
        greaterThan(attackRangeOf(UnitType.infantry).furthest),
        reason: 'well outside the reach of anything that sallies out',
      );
    });

    test('a carrier walks to the wall and raises its Ladder', () {
      final carrier = attacker(UnitType.infantry, muster, laddersCarried: 1);
      final battle = siege(<BattleUnit>[carrier]);

      run(battle, 60);

      expect(
        battle.units.where((unit) => unit.isRaisedLadder),
        isNotEmpty,
        reason: 'the Ladder went up',
      );
      expect(carrier.laddersCarried, 0);
      expect(battle.attackerAi!.scaledWall, isNotNull);
      expect(battle.attackerAi!.step, isNot(AttackStep.formingUp));
    });

    test('Infantry pour over a raised Ladder at a defended wall', () {
      final climber = attacker(UnitType.infantry, muster);
      final inside = castle.rings.first.interior;
      final holdingTheWall = defender(
        UnitType.infantry,
        inside.centerRight - const Offset(20, 0),
      );
      final battle = siege(<BattleUnit>[climber, holdingTheWall]);
      final ladder = standLadderAgainstFrontWall(battle);
      expect(
        distanceToRect(
          battle.castleParts.rectOf(frontWall)!,
          holdingTheWall.position,
        ),
        lessThan(wallDistrictReach),
        reason: 'it really is defending that stretch of wall',
      );

      run(battle, 1);

      expect(battle.attackerAi!.plan, AttackPlan.ladderEscalade);
      expect(battle.attackerAi!.scaledWall, frontWall);
      expect(
        battle.attackerAi!.step,
        AttackStep.overTheWall,
        reason: 'somebody is defending that stretch, so they go for them',
      );
      expect(
        climber.isClimbing || climber.hasOrder,
        isTrue,
        reason: 'the Infantry was sent up',
      );
      expect(ladder.isRaisedLadder, isTrue);
    });

    test('an undefended wall sends the Archers and Infantry at the gate', () {
      final climber = attacker(UnitType.infantry, muster);
      final archer = attacker(UnitType.archer, muster);
      final inside = castle.rings.first.interior;
      final faraway = defender(
        UnitType.infantry,
        inside.centerLeft + const Offset(20, 0),
      );
      final battle = siege(<BattleUnit>[climber, archer, faraway]);
      standLadderAgainstFrontWall(battle);
      expect(
        distanceToRect(battle.castleParts.rectOf(frontWall)!, faraway.position),
        greaterThan(wallDistrictReach),
        reason: 'nowhere near the wall that was scaled',
      );

      run(battle, 1);

      expect(battle.attackerAi!.step, AttackStep.breakingTheGate);
      final gateIsTargeted = battle.units
          .where((unit) => unit.side == BattleRole.offense)
          .any((unit) => unit.attackTargetPart == frontGate);
      expect(
        gateIsTargeted,
        isTrue,
        reason: 'with nobody to fight they force the gate instead',
      );
    });

    test('the reach that counts as defending a wall is half the castle', () {
      expect(wallDistrictReach, 105);
      expect(
        wallDistrictReach,
        closeTo(playerCastleHeight / 2, 3),
        reason: 'half of 204, rounded to a round number',
      );
    });

    test('once the gate is open the Infantry and Cavalry walk in', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster, laddersCarried: 1),
        attacker(UnitType.cavalry, muster),
      ]);

      battle.destroyCastlePart(frontGate);
      run(battle, 1);

      expect(
        battle.attackerAi!.step,
        anyOf(AttackStep.throughTheGate, AttackStep.done),
      );
      final gateway = battle.castleParts.rectOf(frontGate)!.center;
      for (final unit in battle.units.where(
        (unit) => unit.side == BattleRole.offense && unit.canFight,
      )) {
        expect(unit.target, isNotNull, reason: '${unit.type.name} was sent in');
        expect(
          (unit.target! - gateway).distance,
          lessThan(lineSpacing * 2),
          reason: '${unit.type.name} was sent at the gateway',
        );
      }
    });
  });

  group('3. branch B: two holes, then walk in through them', () {
    test('the army advances to the line and forms up there', () {
      final infantry = attacker(UnitType.infantry, muster);
      final onager = attacker(UnitType.onager, muster);
      final battle = siege(<BattleUnit>[infantry, onager]);
      battle.tick(0.1);
      expect(battle.attackerAi!.step, AttackStep.advancing);

      run(battle, 40);

      final whole = BattleField.whole;
      final line = whole.right - whole.width * advanceLineShare;
      expect(advanceLineShare, 0.40);
      expect(
        infantry.position.dx,
        closeTo(line, lineSpacing * 2),
        reason: 'the melee formed up on the advance line',
      );
      expect(
        line,
        greaterThan(whole.center.dx),
        reason: 'roughly the middle, biased to the AI\'s own side',
      );
    });

    test('the Onager gets in range and batters the front wall', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster),
        attacker(UnitType.onager, muster),
      ]);
      final onager = battle.units.firstWhere(
        (unit) => unit.type == UnitType.onager,
      );

      run(battle, 40);

      expect(battle.attackerAi!.step, AttackStep.bombarding);
      expect(
        onager.attackTargetPart,
        isNotNull,
        reason: 'it picked a structure to batter',
      );
      expect(onager.attackTargetPart!.ring, 0);
      final stone = battle.castleParts.rectOf(onager.attackTargetPart!)!;
      expect(
        distanceToRect(stone, onager.position),
        lessThanOrEqualTo(attackRangeOf(UnitType.onager).furthest),
        reason: 'it walked into its own reach',
      );
    });

    test('the Archers harass from a full shot away while it batters', () {
      final archer = attacker(UnitType.archer, muster);
      final battle = siege(<BattleUnit>[
        archer,
        attacker(UnitType.onager, muster),
      ]);

      run(battle, 40);

      expect(battle.attackerAi!.step, AttackStep.bombarding);
      final stone = battle.castleParts.rectOf(frontWall)!;
      expect(
        distanceToRect(stone, archer.position),
        closeTo(attackRangeOf(UnitType.archer).furthest, lineSpacing),
      );
    });

    test('two structures down splits the army between the two holes', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster),
        attacker(UnitType.infantry, muster),
        attacker(UnitType.infantry, muster),
        attacker(UnitType.infantry, muster),
        attacker(UnitType.cavalry, muster),
        attacker(UnitType.cavalry, muster),
        attacker(UnitType.onager, muster),
      ]);

      battle.destroyCastlePart(frontGate);
      battle.destroyCastlePart(
        CastlePart.wall(ring: 0, side: CastleSide.north),
      );
      expect(breachesBeforeThePush, 2);
      run(battle, 1);

      expect(
        battle.attackerAi!.step,
        anyOf(AttackStep.pushingThrough, AttackStep.done),
      );
      final goals = <Offset>{};
      for (final unit in battle.units.where(
        (unit) =>
            unit.side == BattleRole.offense &&
            unit.type != UnitType.onager &&
            unit.target != null,
      )) {
        goals.add(unit.target!);
      }
      expect(
        goals.length,
        greaterThanOrEqualTo(2),
        reason: 'the army was split between the holes, not sent at one',
      );
    });

    test('two WALLS down is the other combination, and also triggers it', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster),
        attacker(UnitType.onager, muster),
      ]);

      battle.destroyCastlePart(
        CastlePart.wall(ring: 0, side: CastleSide.north),
      );
      battle.destroyCastlePart(
        CastlePart.wall(ring: 0, side: CastleSide.south),
      );
      run(battle, 1);

      expect(
        battle.attackerAi!.step,
        anyOf(AttackStep.pushingThrough, AttackStep.done),
      );
    });

    test('ONE structure down is not enough to push through', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster),
        attacker(UnitType.onager, muster),
      ]);

      battle.destroyCastlePart(frontGate);
      run(battle, 1);

      expect(
        battle.castleParts.all.where(battle.castleParts.isDestroyed),
        hasLength(1),
      );
      expect(
        battle.attackerAi!.step,
        isNot(AttackStep.pushingThrough),
        reason: 'it waits for the second hole',
      );
    });

    test('the Archers are the last through each hole', () {
      final slowpoke = attacker(UnitType.infantry, muster);
      final archer = attacker(UnitType.archer, muster);
      final battle = siege(<BattleUnit>[
        slowpoke,
        archer,
        attacker(UnitType.onager, muster),
      ]);

      battle.destroyCastlePart(frontGate);
      battle.destroyCastlePart(
        CastlePart.wall(ring: 0, side: CastleSide.north),
      );
      run(battle, 1);

      expect(slowpoke.target, isNotNull, reason: 'the Infantry leads');
      expect(
        archer.target,
        isNull,
        reason: 'the Archer follows, so it has no order yet',
      );
    });
  });

  group('4. branch C: batter the gate down', () {
    test('three or four melee units go at the gate, not all of them', () {
      final battle = siege(<BattleUnit>[
        for (var i = 0; i < 6; i++) attacker(UnitType.infantry, muster),
        attacker(UnitType.cavalry, muster),
      ]);
      expect(battle.attackerAi!.plan, AttackPlan.gateRush);

      run(battle, 1);

      final onTheGate = battle.units
          .where((unit) => unit.attackTargetPart == frontGate)
          .length;
      expect(onTheGate, gateBatteringParty);
      expect(gateBatteringParty, inInclusiveRange(fewestGateBatteringParty, 4));
      expect(onTheGate, lessThan(7), reason: 'not the whole army');
    });

    test('a small army sends everybody it has', () {
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster),
        attacker(UnitType.infantry, muster),
      ]);

      run(battle, 1);

      expect(
        battle.units.where((unit) => unit.attackTargetPart == frontGate).length,
        2,
        reason: 'fewer than the party size means all of them',
      );
    });

    test('the Archers support from a full shot behind the melee', () {
      final archer = attacker(UnitType.archer, muster);
      final battle = siege(<BattleUnit>[
        archer,
        attacker(UnitType.infantry, muster),
      ]);

      run(battle, 40);

      expect(battle.attackerAi!.step, AttackStep.batteringTheGate);
      final stone = battle.castleParts.rectOf(frontGate)!;
      final away = distanceToRect(stone, archer.position);
      expect(
        away,
        closeTo(attackRangeOf(UnitType.archer).furthest, lineSpacing),
      );
      expect(
        archer.attackTargetPart,
        isNull,
        reason: 'it is supporting from range, not battering stone',
      );
    });

    test('once the gate falls the Infantry and Cavalry pour through', () {
      final cavalry = attacker(UnitType.cavalry, muster);
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, muster),
        cavalry,
      ]);

      battle.destroyCastlePart(frontGate);
      run(battle, 1);

      final gateway = battle.castleParts.rectOf(frontGate)!.center;
      expect(cavalry.target, isNotNull);
      expect((cavalry.target! - gateway).distance, lessThan(lineSpacing * 2));
    });
  });

  group('5. the unit-count decision', () {
    BattleState inside({required int mine, required int theirs}) {
      final yard = BattleField.defenderCastle.courtyard;
      final units = <BattleUnit>[
        for (var i = 0; i < mine; i++)
          attacker(UnitType.infantry, yard.center + Offset(0, i * 2)),
        for (var i = 0; i < theirs; i++)
          defender(
            UnitType.infantry,
            Offset(castle.footprint.left + 5, castle.footprint.top + 5 + i * 2),
          ),
      ];
      final battle = siege(units);
      battle.destroyCastlePart(frontGate);
      return battle;
    }

    test('as many troops as the player means search and destroy', () {
      final battle = inside(mine: 3, theirs: 3);

      run(battle, 1);

      expect(battle.attackerAi!.hasDecided, isTrue);
      expect(battle.attackerAi!.stance, AttackStance.searchAndDestroy);
    });

    test('and it really walks at them', () {
      final battle = inside(mine: 3, theirs: 1);
      final hunter = battle.units.firstWhere(
        (unit) => unit.side == BattleRole.offense,
      );
      final prey = battle.units.firstWhere(
        (unit) => unit.side == BattleRole.defense,
      );
      final startedAway = (prey.position - hunter.position).distance;

      run(battle, 5);

      expect(battle.attackerAi!.stance, AttackStance.searchAndDestroy);
      expect(
        (prey.position - hunter.position).distance,
        lessThan(startedAway),
        reason: 'it closed on the enemy',
      );
    });

    test('fewer troops than the player means rush for the base', () {
      final battle = inside(mine: 1, theirs: 5);

      run(battle, 1);

      expect(battle.attackerAi!.hasDecided, isTrue);
      expect(battle.attackerAi!.stance, AttackStance.rushToCapture);
    });

    test('rushing to capture does not go hunting', () {
      final battle = inside(mine: 1, theirs: 5);
      final rusher = battle.units.firstWhere(
        (unit) => unit.side == BattleRole.offense,
      );
      final prey = battle.units.firstWhere(
        (unit) => unit.side == BattleRole.defense,
      );
      final startedAway = (prey.position - rusher.position).distance;

      run(battle, 3);

      expect(
        (prey.position - rusher.position).distance,
        greaterThanOrEqualTo(startedAway - lineSpacing),
        reason: 'it did not go looking for a fight',
      );
      expect(
        rectHoldsPoint(battle.baseArea, rusher.position),
        isTrue,
        reason: 'it went and stood in the base instead',
      );
    });

    test('rushing to capture still fights back when it is blocked', () {
      final yard = BattleField.defenderCastle.courtyard;
      final rusher = attacker(UnitType.infantry, yard.center);
      final blocker = defender(
        UnitType.infantry,
        yard.center + const Offset(20, 0),
      );
      final battle = siege(<BattleUnit>[
        rusher,
        blocker,
        for (var i = 0; i < 4; i++)
          defender(
            UnitType.infantry,
            Offset(castle.footprint.left + 5, 120.0 + i),
          ),
      ]);
      battle.destroyCastlePart(frontGate);

      run(battle, 3);

      expect(battle.attackerAi!.stance, AttackStance.rushToCapture);
      expect(
        blocker.health,
        lessThan(fullHealth),
        reason: 'blocked, so it fought back rather than standing there dying',
      );
    });

    test('it counts troops, not Ladders or anything destroyed', () {
      final yard = BattleField.defenderCastle.courtyard;
      final battle = siege(<BattleUnit>[
        attacker(UnitType.infantry, yard.center),
        BattleUnit(
          id: nextFieldUnitId(),
          type: UnitType.ladder,
          side: BattleRole.offense,
          position: yard.center,
          isFixedInPlace: true,
          isRaisedLadder: true,
        ),
        defender(UnitType.infantry, yard.center + const Offset(200, 0)),
        defender(UnitType.infantry, yard.center + const Offset(210, 0)),
      ]);
      battle.destroyCastlePart(frontGate);

      run(battle, 1);

      expect(
        battle.attackerAi!.stance,
        AttackStance.rushToCapture,
        reason: '1 troop against 2: the Ladder does not even the odds',
      );
    });

    test('the decision is re-read as the counts change', () {
      final battle = inside(mine: 2, theirs: 4);
      run(battle, 1);
      expect(battle.attackerAi!.stance, AttackStance.rushToCapture);

      for (final unit
          in battle.units
              .where((unit) => unit.side == BattleRole.defense)
              .take(3)) {
        unit.health = 0;
      }
      run(battle, 1);

      expect(battle.attackerAi!.stance, AttackStance.searchAndDestroy);
    });

    test('once decided it never goes back to following the plan', () {
      final battle = inside(mine: 3, theirs: 3);
      run(battle, 1);
      expect(battle.attackerAi!.step, AttackStep.done);

      run(battle, 5);

      expect(battle.attackerAi!.step, AttackStep.done);
      expect(battle.attackerAi!.hasDecided, isTrue);
    });
  });

  group('6. ranged units stop at their maximum range', () {
    test('that is the rule for the whole stage, not the 0.9 standoff', () {
      expect(aiFiringRangeOf(UnitType.archer), 140);
      expect(aiFiringRangeOf(UnitType.onager), 220);
      expect(
        aiFiringRangeOf(UnitType.archer),
        greaterThan(
          attackRangeOf(UnitType.archer).furthest * rangedStandoffFraction,
        ),
        reason: 'the AI stands further off than a hand-ordered unit does',
      );
    });

    test('an Archer hunting an enemy stops at its full reach', () {
      final yard = BattleField.defenderCastle.courtyard;
      final archer = attacker(UnitType.archer, yard.center);
      final prey = defender(
        UnitType.infantry,
        yard.center + const Offset(300, 0),
      );
      final battle = siege(<BattleUnit>[
        archer,
        attacker(UnitType.infantry, yard.center),
        prey,
      ]);
      battle.destroyCastlePart(frontGate);

      run(battle, 20);

      expect(battle.attackerAi!.stance, AttackStance.searchAndDestroy);
      final away = (prey.position - archer.position).distance;
      expect(
        away,
        lessThanOrEqualTo(attackRangeOf(UnitType.archer).furthest + 1),
        reason: 'it closed to within its reach',
      );
      expect(
        away,
        greaterThan(attackRangeOf(UnitType.infantry).furthest),
        reason: 'and no nearer: it never walked into melee range',
      );
    });

    test('an Archer with an enemy already in reach is not walked about', () {
      final yard = BattleField.defenderCastle.courtyard;
      final archer = attacker(UnitType.archer, yard.center);
      final prey = defender(
        UnitType.infantry,
        yard.center + const Offset(100, 0),
      );
      final battle = siege(<BattleUnit>[
        archer,
        attacker(UnitType.infantry, yard.center),
        prey,
      ]);
      battle.destroyCastlePart(frontGate);

      run(battle, 2);

      expect(
        archer.isStandingStill,
        isTrue,
        reason: 'a walking Archer cannot fire at all, so it stays put',
      );
      expect(prey.health, lessThan(fullHealth), reason: 'and it fired');
    });

    test('the AI never pulls a unit out of a fight to follow the plan', () {
      final fighter = attacker(UnitType.infantry, const Offset(700, 180));
      final foe = defender(UnitType.infantry, const Offset(715, 180));
      final battle = siege(<BattleUnit>[fighter, foe]);
      final startedAt = fighter.position;

      run(battle, 2);

      expect(fighter.position, startedAt, reason: 'it stood and fought');
      expect(foe.health, lessThan(fullHealth));
      expect(fighter.health, lessThan(fullHealth));
    });
  });
}
