import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/combat_rules.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

import 'test_helpers.dart';

const Random neverMisses = FixedRandom(doubleValue: 1);

const Random alwaysMisses = FixedRandom(doubleValue: 0);

const CastlePart westWall = CastlePart.wall(ring: 0, side: CastleSide.west);

const CastlePart westGate = CastlePart.gate(ring: 0, side: CastleSide.west);

const CastlePart eastWall = CastlePart.wall(ring: 0, side: CastleSide.east);

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
  int ladders = 0,
  double? health,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  laddersCarried: ladders,
  health: health,
);

BattleState battleWith(
  List<BattleUnit> units, {
  Random random = neverMisses,
  int campaign = 1,
  BattleRole playerSide = BattleRole.offense,
}) => BattleState(
  units: units,
  startingSeconds: 600,
  playerSide: playerSide,
  campaign: campaign,
  random: random,
);

Rect rectOf(CastlePart part) =>
    CastleParts(BattleField.defenderCastle).rectOf(part)!;

Offset dueWestOf(CastlePart part, double away) {
  final stone = rectOf(part);
  return Offset(stone.left - away, stone.center.dy);
}

Offset againstTheWestWall() => dueWestOf(westWall, BattleField.unitRadius / 2);

Offset onTheStone(CastlePart wall) {
  final stone = rectOf(wall);
  return Offset(stone.center.dx, stone.top + 25);
}

void runFor(BattleState battle, double seconds) {
  for (var i = 0; i < (seconds / 0.25).round(); i++) {
    battle.tick(0.25);
  }
}

void main() {
  group('3. an Onager battering a wall', () {
    test('it lands one hit every 3 seconds, not every second', () {
      final onager = soldier(UnitType.onager, dueWestOf(westWall, 175));
      final battle = battleWith(<BattleUnit>[onager]);
      expect(battle.orderAttackCastle(onager, westWall), isTrue);

      runFor(battle, 2.75);
      expect(battle.castleParts.hitsOn(westWall), 1);

      runFor(battle, 6);
      expect(battle.castleParts.hitsOn(westWall), 3);
    });

    test('an Archer would have had three times as many goes', () {
      final archer = soldier(UnitType.archer, dueWestOf(westGate, 70));
      final battle = battleWith(<BattleUnit>[archer]);
      battle.orderAttackCastle(archer, westGate);

      runFor(battle, 8.75);

      final landed =
          (gateHealth - battle.castleParts.healthOf(westGate)) /
          gateDamageFrom(UnitType.archer);
      expect(landed, 9);
      expect(landed, wallAttackRateFor(UnitType.onager) * 3);
    });

    test('exactly 5 hits bring it down, and the 4th does not', () {
      final onager = soldier(UnitType.onager, dueWestOf(westWall, 175));
      final battle = battleWith(<BattleUnit>[onager]);
      battle.orderAttackCastle(onager, westWall);

      runFor(battle, 12);
      expect(battle.castleParts.hitsOn(westWall), 4);
      expect(battle.castleParts.isIntact(westWall), isTrue);
      expect(battle.castleParts.hitsLeftOn(westWall), 1);

      runFor(battle, 3);
      expect(battle.castleParts.isDestroyed(westWall), isTrue);
      expect(onager.attackTargetPart, isNot(westWall));
      expect(onager.attackTargetPart, westGate);
    });

    test('a missed hit costs the 3 seconds and does not count', () {
      final onager = soldier(UnitType.onager, dueWestOf(westWall, 175));
      final battle = battleWith(<BattleUnit>[onager], random: alwaysMisses);
      battle.orderAttackCastle(onager, westWall);

      runFor(battle, 60);

      expect(battle.castleParts.hitsOn(westWall), 0);
      expect(battle.castleParts.isIntact(westWall), isTrue);
      expect(onager.isAttackingCastle, isTrue);
    });

    test('a wall coming down takes 30 health off whoever stood on it', () {
      final onager = soldier(UnitType.onager, dueWestOf(westWall, 175));
      final onTheWall = soldier(
        UnitType.archer,
        rectOf(westWall).center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[onager, onTheWall]);
      battle.orderAttackCastle(onager, westWall);

      runFor(battle, 15);

      expect(battle.castleParts.isDestroyed(westWall), isTrue);
      expect(onTheWall.health, fullHealth - wallBreakFallDamage);
    });

    test('a wall coming down can finish off whoever stood on it', () {
      final onager = soldier(UnitType.onager, dueWestOf(westWall, 175));
      final nearlyGone = soldier(
        UnitType.archer,
        rectOf(westWall).center,
        side: BattleRole.defense,
        health: 20,
      );
      final battle = battleWith(<BattleUnit>[onager, nearlyGone]);
      battle.orderAttackCastle(onager, westWall);

      runFor(battle, 15);

      expect(battle.castleParts.isDestroyed(westWall), isTrue);
      expect(nearlyGone.health, 0);
      expect(battle.units, <BattleUnit>[onager]);
    });

    test('every wall section is battered on its own', () {
      final onager = soldier(UnitType.onager, dueWestOf(westWall, 175));
      final battle = battleWith(<BattleUnit>[onager]);
      battle.orderAttackCastle(onager, westWall);

      runFor(battle, 15);

      expect(battle.castleParts.isDestroyed(westWall), isTrue);
      expect(battle.castleParts.isIntact(eastWall), isTrue);
      expect(battle.castleParts.hitsOn(eastWall), 0);
      expect(battle.castleParts.isIntact(westGate), isTrue);
      expect(battle.castleParts.healthOf(westGate), gateHealth);
    });
  });

  group('4. only an Onager can damage a wall', () {
    test('the other three cannot even be ordered to', () {
      for (final type in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
      ]) {
        final unit = soldier(type, dueWestOf(westWall, 20));
        final battle = battleWith(<BattleUnit>[unit]);

        expect(
          battle.orderAttackCastle(unit, westWall),
          isFalse,
          reason: '$type',
        );
        expect(unit.isAttackingCastle, isFalse, reason: '$type');
      }
    });

    test('and an order forced onto one does nothing at all', () {
      for (final type in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
      ]) {
        final unit = soldier(type, dueWestOf(westWall, 20));
        final battle = battleWith(<BattleUnit>[unit]);
        unit.attackTargetPart = westWall;

        runFor(battle, 30);

        expect(battle.castleParts.hitsOn(westWall), 0, reason: '$type');
        expect(battle.castleParts.isIntact(westWall), isTrue, reason: '$type');
        expect(unit.isAttackingCastle, isFalse, reason: '$type');
      }
    });

    test('tapping a wall with an Infantry is a move order, not an attack', () {
      final infantry = soldier(UnitType.infantry, dueWestOf(westWall, 200));
      final battle = battleWith(<BattleUnit>[infantry]);

      expect(battle.orderAt(infantry, onTheStone(westWall)), isTrue);

      expect(infantry.isAttackingCastle, isFalse);
      expect(infantry.hasOrder, isTrue);
      runFor(battle, 30);
      expect(battle.castleParts.hitsOn(westWall), 0);
    });
  });

  group('5. walking to the wall', () {
    test('an Onager out of range walks into range, then attacks', () {
      final farOff = dueWestOf(westWall, 420);
      final onager = soldier(UnitType.onager, farOff);
      final battle = battleWith(<BattleUnit>[onager]);

      expect(battle.orderAttackCastle(onager, westWall), isTrue);
      expect(onager.hasOrder, isTrue);
      expect(battle.isPartInRange(onager, westWall), isFalse);

      runFor(battle, 5);
      expect(battle.castleParts.hitsOn(westWall), 0);
      expect(onager.position.dx, greaterThan(farOff.dx));

      runFor(battle, 40);
      expect(battle.isPartInRange(onager, westWall), isTrue);
      expect(battle.castleParts.isDestroyed(westWall), isTrue);
    });

    test('an Onager that has let an enemy in close backs off instead', () {
      final tooClose = dueWestOf(westWall, 40);
      final onager = soldier(UnitType.onager, tooClose);
      final battle = battleWith(<BattleUnit>[onager]);

      battle.orderAttackCastle(onager, westWall);
      runFor(battle, 40);

      expect(onager.position.dx, lessThan(tooClose.dx));
      expect(battle.isPartInRange(onager, westWall), isTrue);
      expect(battle.castleParts.isDestroyed(westWall), isTrue);
    });

    test('an Infantry climbs by a Ladder its side has already raised', () {
      final carrier = soldier(
        UnitType.infantry,
        againstTheWestWall(),
        ladders: 1,
      );
      final climber = soldier(UnitType.infantry, dueWestOf(westWall, 120));
      final battle = battleWith(<BattleUnit>[carrier, climber]);

      battle.orderRaiseLadder(carrier, westWall);
      runFor(battle, 3);
      final ladder = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );

      final spot = onTheStone(westWall);
      expect(battle.orderAt(climber, spot), isTrue);

      expect(climber.isClimbing, isTrue);
      expectNearSpot(climber.waypoint, ladder.position, reason: 'the Ladder');
      expect(climber.target, spot);

      runFor(battle, 40);
      expect(climber.position, spot);
      expect(climber.isClimbing, isFalse);
    });

    test('a defender climbs its own wall by the stairway', () {
      final stairway = BattleField.defenderCastle.outerRing.stairways
          .firstWhere((steps) => steps.side == CastleSide.east);
      final defender = soldier(
        UnitType.infantry,
        BattleField.defenderCastle.courtyard.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);

      final spot = onTheStone(eastWall);
      expect(battle.orderAt(defender, spot), isTrue);

      expect(defender.isClimbing, isTrue);
      expectNearSpot(defender.waypoint, stairway.centre, reason: 'the steps');
      expect(defender.target, spot);
    });

    test('an attacker outside cannot use the stairway inside', () {
      final attacker = soldier(UnitType.infantry, dueWestOf(westWall, 120));
      final battle = battleWith(<BattleUnit>[attacker]);

      expect(battle.climbingPointFor(attacker, eastWall), isNull);
    });

    test('with no way up, a unit stands on the ground beside the wall', () {
      final infantry = soldier(UnitType.infantry, dueWestOf(westWall, 200));
      final battle = battleWith(<BattleUnit>[infantry]);

      expect(battle.orderAt(infantry, onTheStone(westWall)), isTrue);

      expect(infantry.isClimbing, isFalse);
      expect(infantry.waypoint, isNull);
      final stone = rectOf(westWall);
      expect(infantry.target!.dx, lessThan(stone.left));
      expect(infantry.target!.dx, greaterThan(stone.left - 20));
      expect(
        infantry.target!.dy,
        closeTo(onTheStone(westWall).dy, pathCellSize),
        reason: 'level with the spot tapped, to within a grid cell',
      );
    });

    test('Cavalry and Onagers never climb, even at a raised Ladder', () {
      final carrier = soldier(
        UnitType.infantry,
        againstTheWestWall(),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, westWall);
      runFor(battle, 3);

      for (final type in <UnitType>[UnitType.cavalry, UnitType.onager]) {
        final unit = soldier(type, dueWestOf(westWall, 120));
        battle.units.add(unit);
        expect(
          battle.climbingPointFor(unit, westWall),
          isNull,
          reason: '$type',
        );
      }
    });

    test('a unit cannot climb by the enemy\'s Ladder', () {
      final carrier = soldier(
        UnitType.infantry,
        againstTheWestWall(),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, westWall);
      runFor(battle, 3);
      expect(battle.climbingPointFor(carrier, westWall), isNotNull);

      final defender = soldier(
        UnitType.infantry,
        dueWestOf(westWall, 120),
        side: BattleRole.defense,
      );
      battle.units.add(defender);

      final ladder = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      final stairway = BattleField.defenderCastle.outerRing.stairways.single;

      expect(battle.climbingPointFor(defender, westWall), stairway.centre);
      expect(
        battle.climbingPointFor(defender, westWall),
        isNot(ladder.position),
      );
      expect(battle.climbingPointFor(defender, eastWall), stairway.centre);
    });
  });

  group('8. castle gates', () {
    test('a gate starts on 1100 health', () {
      final battle = battleWith(<BattleUnit>[]);

      expect(gateHealth, 1100);
      expect(battle.castleParts.healthOf(westGate), 1100);
      expect(battle.castleParts.isIntact(westGate), isTrue);
    });

    test('all four unit types can damage it', () {
      for (final type in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
        UnitType.onager,
      ]) {
        final unit = soldier(type, dueWestOf(westGate, 300));
        final battle = battleWith(<BattleUnit>[unit]);

        expect(
          battle.orderAttackCastle(unit, westGate),
          isTrue,
          reason: '$type',
        );
        runFor(battle, 40);

        expect(
          battle.castleParts.healthOf(westGate),
          lessThan(gateHealth),
          reason: '$type',
        );
      }
    });

    test('each type takes off its own damage, with no matchup bonus', () {
      for (final type in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
      ]) {
        final unit = soldier(type, dueWestOf(westGate, 20));
        final battle = battleWith(<BattleUnit>[unit]);
        battle.orderAttackCastle(unit, westGate);

        runFor(battle, 2.75);

        expect(
          gateHealth - battle.castleParts.healthOf(westGate),
          closeTo(baseDamageOf(type) * 3, 0.0001),
          reason: '$type',
        );
      }
    });

    test('an Onager breaks it in 5 hits', () {
      final onager = soldier(UnitType.onager, dueWestOf(westGate, 175));
      final battle = battleWith(<BattleUnit>[onager]);
      battle.orderAttackCastle(onager, westGate);

      runFor(battle, 3.75);
      expect(battle.castleParts.isIntact(westGate), isTrue);
      expect(battle.castleParts.healthOf(westGate), gateHealth - 4 * 247);

      runFor(battle, 1);
      expect(battle.castleParts.isDestroyed(westGate), isTrue);
      expect(battle.castleParts.healthOf(westGate), 0);
      expect(onager.attackTargetPart, isNot(westGate));
      expect(onager.attackTargetPart, westWall);
    });

    test('a Ladder cannot be raised against a gate', () {
      final carrier = soldier(
        UnitType.infantry,
        dueWestOf(westGate, BattleField.unitRadius / 2),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[carrier]);

      expect(battle.orderRaiseLadder(carrier, westGate), isFalse);
      expect(carrier.isScaling, isFalse);
    });

    test('tapping a gate with a Ladder carrier batters it instead', () {
      final carrier = soldier(
        UnitType.infantry,
        dueWestOf(westGate, 200),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[carrier]);

      expect(battle.orderAt(carrier, rectOf(westGate).center), isTrue);

      expect(carrier.isScaling, isFalse);
      expect(carrier.attackTargetPart, westGate);
      expect(carrier.laddersCarried, 1);
    });

    test('a gate coming down takes 30 health off whoever stood in it', () {
      final battle = battleWith(<BattleUnit>[]);
      final inTheGateway = soldier(
        UnitType.infantry,
        rectOf(westGate).center,
        side: BattleRole.defense,
      );
      battle.units.add(inTheGateway);

      expect(battle.destroyCastlePart(westGate), isTrue);

      expect(inTheGateway.health, fullHealth - wallBreakFallDamage);
      expect(battle.destroyCastlePart(westGate), isFalse);
      expect(inTheGateway.health, fullHealth - wallBreakFallDamage);
    });

    test('tapping a hole where a gate was is just a move order', () {
      final infantry = soldier(UnitType.infantry, dueWestOf(westGate, 200));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.destroyCastlePart(westGate);

      final hole = rectOf(westGate).center;
      expect(battle.orderAt(infantry, hole), isTrue);

      expect(infantry.isAttackingCastle, isFalse);
      expect(infantry.target, hole);
    });
  });

  group('6 and 7. how often attacks miss', () {
    test('a player Archer misses about a quarter of its shots at Cavalry', () {
      expect(
        _missRate(
          attacker: UnitType.archer,
          target: UnitType.cavalry,
          tries: 4000,
        ),
        closeTo(0.25, 0.03),
      );
    });

    test('a player Archer misses about a tenth of its shots at Infantry', () {
      expect(
        _missRate(
          attacker: UnitType.archer,
          target: UnitType.infantry,
          tries: 4000,
        ),
        closeTo(0.10, 0.02),
      );
    });

    test('a player Onager misses about a third of its shots at a unit', () {
      expect(
        _missRate(
          attacker: UnitType.onager,
          target: UnitType.infantry,
          tries: 4000,
        ),
        closeTo(0.30, 0.03),
      );
    });

    test('the campaign 1 and 2 enemy uses those same rates', () {
      for (final campaign in <int>[1, 2]) {
        expect(
          _missRate(
            attacker: UnitType.archer,
            target: UnitType.cavalry,
            tries: 4000,
            campaign: campaign,
            byTheEnemy: true,
          ),
          closeTo(0.25, 0.03),
          reason: 'campaign $campaign',
        );
      }
    });

    test('the campaign 3 enemy Archer misses only about 15%', () {
      expect(
        _missRate(
          attacker: UnitType.archer,
          target: UnitType.cavalry,
          tries: 4000,
          campaign: 3,
          byTheEnemy: true,
        ),
        closeTo(0.15, 0.03),
      );
    });

    test('but still about 10% against Infantry, like everybody else', () {
      expect(
        _missRate(
          attacker: UnitType.archer,
          target: UnitType.infantry,
          tries: 4000,
          campaign: 3,
          byTheEnemy: true,
        ),
        closeTo(0.10, 0.02),
      );
    });

    test('the player keeps the ordinary rates in campaign 3', () {
      expect(
        _missRate(
          attacker: UnitType.archer,
          target: UnitType.cavalry,
          tries: 4000,
          campaign: 3,
        ),
        closeTo(0.25, 0.03),
      );
    });

    test('the player\'s Onager keeps its 30% against walls in campaign 3', () {
      expect(_wallMissRate(tries: 3000, campaign: 3), closeTo(0.30, 0.03));
    });

    test('the campaign 3 enemy Onager is no better against units', () {
      expect(
        _missRate(
          attacker: UnitType.onager,
          target: UnitType.infantry,
          tries: 4000,
          campaign: 3,
          byTheEnemy: true,
        ),
        closeTo(0.30, 0.03),
      );
    });

    test('a player Onager misses about a third of its shots at a wall', () {
      expect(_wallMissRate(tries: 3000), closeTo(0.30, 0.03));
    });

    test('the campaign 3 enemy Onager hardly ever misses a wall', () {
      expect(
        _wallMissRate(tries: 3000, campaign: 3, byTheEnemy: true),
        closeTo(0.05, 0.02),
      );
    });

    test('an Infantry attacking a gate never misses', () {
      expect(_gateMissRate(attacker: UnitType.infantry, tries: 500), 0);
    });

    test('a miss does nothing but use up the attack', () {
      final archer = soldier(UnitType.archer, dueWestOf(westGate, 70));
      final battle = battleWith(<BattleUnit>[archer], random: alwaysMisses);
      battle.orderAttackCastle(archer, westGate);

      runFor(battle, 30);

      expect(battle.castleParts.healthOf(westGate), gateHealth);
      expect(archer.isAttackingCastle, isTrue);
    });
  });
}

double _missRate({
  required UnitType attacker,
  required UnitType target,
  required int tries,
  int campaign = 1,
  bool byTheEnemy = false,
}) {
  final die = Random(20261012);
  final shooterSide = byTheEnemy ? BattleRole.defense : BattleRole.offense;
  final targetSide = byTheEnemy ? BattleRole.offense : BattleRole.defense;
  final range = attackRangeOf(attacker);
  final apart = range.nearest > 0 ? range.nearest + 1 : 1.0;

  var missed = 0;
  for (var i = 0; i < tries; i++) {
    final shooter = soldier(
      attacker,
      const Offset(300, 150),
      side: shooterSide,
    );
    final victim = soldier(target, Offset(300 + apart, 150), side: targetSide);
    final battle = battleWith(
      <BattleUnit>[shooter, victim],
      random: die,
      campaign: campaign,
      playerSide: BattleRole.offense,
    );
    if (!autoAttacksUnits(attacker)) {
      if (byTheEnemy) {
        shooter.orderedUnitId = victim.id;
      } else {
        battle.orderAttackUnit(shooter, victim);
      }
    }

    final before = victim.health;
    battle.tick(battle.reactionDelayFor(shooter) + 0.5);
    if (victim.health == before) {
      missed++;
    }
  }
  return missed / tries;
}

double _wallMissRate({
  required int tries,
  int campaign = 1,
  bool byTheEnemy = false,
}) {
  final die = Random(20261012);
  var missed = 0;
  for (var i = 0; i < tries; i++) {
    final onager = soldier(
      UnitType.onager,
      dueWestOf(westWall, 175),
      side: byTheEnemy ? BattleRole.defense : BattleRole.offense,
    );
    final battle = battleWith(
      <BattleUnit>[onager],
      random: die,
      campaign: campaign,
    );
    onager.attackTargetPart = westWall;
    battle.tick(3);
    if (battle.castleParts.hitsOn(westWall) == 0) {
      missed++;
    }
  }
  return missed / tries;
}

double _gateMissRate({required UnitType attacker, required int tries}) {
  final die = Random(20261012);
  var missed = 0;
  for (var i = 0; i < tries; i++) {
    final unit = soldier(attacker, dueWestOf(westGate, 20));
    final battle = battleWith(<BattleUnit>[unit], random: die);
    battle.orderAttackCastle(unit, westGate);
    battle.tick(1);
    if (battle.castleParts.healthOf(westGate) == gateHealth) {
      missed++;
    }
  }
  return missed / tries;
}
