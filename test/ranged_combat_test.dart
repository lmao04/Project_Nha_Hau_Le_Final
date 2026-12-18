import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/combat_rules.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

import 'test_helpers.dart';

const CastlePart westWall = CastlePart.wall(ring: 0, side: CastleSide.west);
const CastlePart westGate = CastlePart.gate(ring: 0, side: CastleSide.west);

const Offset openGround = Offset(200, 150);

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
  double? health,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  health: health,
);

BattleState battleWith(List<BattleUnit> units) => BattleState(
  units: units,
  startingSeconds: 600,
  playerSide: BattleRole.offense,
  campaign: campaignWithoutReactionDelay,
  random: const FixedRandom(doubleValue: 1),
);

void runFor(BattleState battle, double seconds) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(min(0.1, left));
  }
}

Rect rectOf(CastlePart part) =>
    CastleParts(BattleField.defenderCastle).rectOf(part)!;

Offset dueWestOf(CastlePart part, double away) {
  final stone = rectOf(part);
  return Offset(stone.left - away, stone.center.dy);
}

void main() {
  group('the rules behind the fixes', () {
    test('an Archer and an Onager are the units that must stand still', () {
      expect(mustStandStillToFire(UnitType.archer), isTrue);
      expect(mustStandStillToFire(UnitType.onager), isTrue);
      expect(mustStandStillToFire(UnitType.infantry), isFalse);
      expect(mustStandStillToFire(UnitType.cavalry), isFalse);
    });

    test('an Onager is the only type that picks no unit for itself', () {
      expect(autoAttacksUnits(UnitType.onager), isFalse);
      expect(autoAttacksStructures(UnitType.onager), isTrue);
      for (final type in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
      ]) {
        expect(autoAttacksUnits(type), isTrue, reason: '$type');
        expect(autoAttacksStructures(type), isFalse, reason: '$type');
      }
    });

    test('only a ranged unit takes an order to attack a unit', () {
      expect(canBeOrderedToAttackUnit(UnitType.archer), isTrue);
      expect(canBeOrderedToAttackUnit(UnitType.onager), isTrue);
      expect(canBeOrderedToAttackUnit(UnitType.infantry), isFalse);
      expect(canBeOrderedToAttackUnit(UnitType.cavalry), isFalse);
    });

    test('nothing about range, damage or the miss rates moved', () {
      expect(attackRangeOf(UnitType.archer).furthest, 140);
      expect(attackRangeOf(UnitType.archer).nearest, 0);
      expect(attackRangeOf(UnitType.onager).nearest, 130);
      expect(attackRangeOf(UnitType.onager).furthest, 220);
      expect(damagePerHit(UnitType.archer, UnitType.infantry), 7 * 1.5);
      expect(baseDamageOf(UnitType.onager), 13);
      expect(rangedStandoffFraction, 0.9);
    });
  });

  group('1. a ranged unit stops firing the moment it is moved', () {
    test('an Archer mid-attack holds its fire, and resumes on arrival', () {
      final archer = soldier(UnitType.archer, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(60, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[archer, enemy]);

      runFor(battle, 2);
      final hurtBy = fullHealth - enemy.health;
      expect(hurtBy, greaterThan(0), reason: 'it was firing');
      expect(archer.isAttacking, isTrue);

      expect(
        battle.orderMove(archer, openGround + const Offset(0, 40)),
        isTrue,
      );
      expect(archer.isStandingStill, isFalse);
      expect(archer.canFireNow, isFalse);

      battle.tick(0.01);
      expect(archer.isAttacking, isFalse, reason: 'it stopped aiming');
      runFor(battle, 0.9);
      expect(fullHealth - enemy.health, hurtBy, reason: 'nothing while moving');

      runFor(battle, 2);
      expect(archer.isStandingStill, isTrue);
      expect(archer.canFireNow, isTrue);
      expect(fullHealth - enemy.health, greaterThan(hurtBy));
    });

    test('an Onager mid-bombardment holds its fire when it is moved', () {
      final onager = soldier(UnitType.onager, dueWestOf(westWall, 175));
      final battle = battleWith(<BattleUnit>[onager]);
      battle.orderAttackCastle(onager, westWall);
      runFor(battle, 1);
      expect(battle.castleParts.hitsOn(westWall), 1);

      expect(battle.orderMove(onager, dueWestOf(westWall, 300)), isTrue);
      expect(onager.isAttackingCastle, isFalse);
      expect(onager.canFireNow, isFalse);

      runFor(battle, 10);
      expect(
        battle.castleParts.hitsOn(westWall),
        1,
        reason: 'nothing more while it walks, and no order to come back to',
      );
    });

    test('Infantry and Cavalry fight on the move, exactly as before', () {
      for (final type in <UnitType>[UnitType.infantry, UnitType.cavalry]) {
        final melee = soldier(type, openGround);
        final enemy = soldier(
          UnitType.archer,
          openGround + const Offset(20, 0),
          side: BattleRole.defense,
          health: fullHealth,
        );
        final battle = battleWith(<BattleUnit>[melee, enemy]);
        battle.orderMove(melee, openGround + const Offset(18, 400));
        expect(melee.isStandingStill, isFalse);
        expect(melee.canFireNow, isTrue, reason: '$type needs no footing');

        runFor(battle, 2);

        expect(
          enemy.health,
          lessThan(fullHealth),
          reason: '$type kept hitting',
        );
      }
    });

    test('a ranged unit blocked by the wall counts as standing still', () {
      final archer = soldier(UnitType.archer, dueWestOf(westWall, 40));
      final battle = battleWith(<BattleUnit>[archer]);
      battle.orderAttackCastle(archer, westGate);
      runFor(battle, 0.2);

      expect(archer.isStandingStill, isTrue);
      expect(archer.canFireNow, isTrue);
    });
  });

  group('2. an out-of-range order walks into range first', () {
    test('an Archer walks in, then fires only once stopped', () {
      final archer = soldier(UnitType.archer, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(400, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[archer, enemy]);

      expect(battle.orderAttackUnit(archer, enemy), isTrue);
      expect(archer.orderedUnitId, enemy.id);
      expect(archer.target, isNotNull, reason: 'it has somewhere to walk');

      final walkingTo = archer.target!;
      expect(
        (walkingTo - enemy.position).distance,
        closeTo(140 * rangedStandoffFraction, 0.001),
      );
      expect((walkingTo - enemy.position).distance, lessThan(140));

      runFor(battle, 5);
      expect(archer.isStandingStill, isFalse);
      expect(enemy.health, fullHealth, reason: 'nothing fired while walking');

      runFor(battle, 5);
      expect(archer.isStandingStill, isTrue);
      expect(archer.position.dx, closeTo(walkingTo.dx, 0.001));
      expect(enemy.health, lessThan(fullHealth));
    });

    test('an Onager told to shoot a unit walks into its band first', () {
      final onager = soldier(UnitType.onager, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(600, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[onager, enemy]);

      expect(battle.orderAttackUnit(onager, enemy), isTrue);
      final standoff = (onager.target! - enemy.position).distance;
      expect(standoff, closeTo(220 * rangedStandoffFraction, 0.001));
      expect(standoff, greaterThan(130));
      expect(standoff, lessThan(220));
    });

    test('an order on a target already in range starts firing at once', () {
      final archer = soldier(UnitType.archer, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(60, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[archer, enemy]);

      expect(battle.orderAttackUnit(archer, enemy), isTrue);

      expect(archer.target, isNull, reason: 'nowhere to walk');
      runFor(battle, 1.1);
      expect(enemy.health, lessThan(fullHealth));
    });

    test(
      'a melee unit is refused the order, so a tap on an enemy moves it',
      () {
        final infantry = soldier(UnitType.infantry, openGround);
        final enemy = soldier(
          UnitType.archer,
          openGround + const Offset(300, 0),
          side: BattleRole.defense,
        );
        final battle = battleWith(<BattleUnit>[infantry, enemy]);

        expect(battle.orderAttackUnit(infantry, enemy), isFalse);
        expect(infantry.orderedUnitId, isNull);

        expect(battle.orderAt(infantry, enemy.position), isTrue);
        expect(infantry.orderedUnitId, isNull);
        expect(infantry.target, isNotNull);
      },
    );

    test('tapping an enemy is an attack order for a ranged unit', () {
      final archer = soldier(UnitType.archer, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(300, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, enemy]);

      expect(
        battle.orderAt(archer, enemy.position + const Offset(8, 0)),
        isTrue,
      );
      expect(archer.orderedUnitId, enemy.id);

      expect(
        battle.orderAt(archer, openGround + const Offset(100, 100)),
        isTrue,
      );
      expect(archer.orderedUnitId, isNull, reason: 'a new order replaces it');
    });
  });

  group('3. an idle Onager shoots masonry, never a unit', () {
    test('it leaves an enemy unit in range completely alone', () {
      final onager = soldier(UnitType.onager, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(150, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[onager, enemy]);

      runFor(battle, 20);

      expect(enemy.health, fullHealth, reason: 'never shot at');
      expect(onager.isAttacking, isFalse);
      expect(onager.attackTargetId, isNull);
    });

    test('an Archer in the same spot does attack it, as before', () {
      final archer = soldier(UnitType.archer, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(60, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[archer, enemy]);

      runFor(battle, 2);

      expect(enemy.health, lessThan(fullHealth));
    });

    test('it picks the nearest wall or gate within range by itself', () {
      final onager = soldier(UnitType.onager, dueWestOf(westGate, 175));
      final battle = battleWith(<BattleUnit>[onager]);
      expect(rectOf(westGate).left, rectOf(westWall).left);

      battle.tick(0.1);

      expect(onager.isAttackingCastle, isTrue);
      expect(onager.attackTargetPart, westWall, reason: 'the nearest');

      runFor(battle, 4);
      expect(battle.castleParts.hitsOn(westWall), greaterThan(0));
    });

    test('with that wall gone it picks the gate instead', () {
      final onager = soldier(UnitType.onager, dueWestOf(westGate, 175));
      final battle = battleWith(<BattleUnit>[onager]);
      battle.destroyCastlePart(westWall);

      battle.tick(0.1);

      expect(onager.attackTargetPart, westGate);
      runFor(battle, 2);
      expect(battle.castleParts.healthOf(westGate), lessThan(gateHealth));
    });

    test('with no structure in range it simply stays idle', () {
      final onager = soldier(UnitType.onager, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(150, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[onager, enemy]);

      runFor(battle, 20);

      expect(onager.isAttackingCastle, isFalse);
      expect(onager.attackTargetPart, isNull);
      expect(onager.isAttacking, isFalse);
      expect(enemy.health, fullHealth);
    });

    test('a defending Onager never batters its own castle', () {
      final onager = soldier(
        UnitType.onager,
        dueWestOf(westGate, 175),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[onager]);

      runFor(battle, 10);

      expect(onager.isAttackingCastle, isFalse);
      expect(battle.castleParts.healthOf(westGate), gateHealth);
    });

    test('it has to be standing still to batter what it picked', () {
      final onager = soldier(UnitType.onager, dueWestOf(westGate, 175));
      final battle = battleWith(<BattleUnit>[onager]);
      battle.orderMove(onager, dueWestOf(westGate, 600));

      runFor(battle, 3);

      expect(onager.canFireNow, isFalse);
      expect(battle.castleParts.healthOf(westGate), gateHealth);
    });
  });

  group('4. an Onager told to shoot a unit does, order beating masonry', () {
    test('the order wins over the wall it would have picked', () {
      final onager = soldier(UnitType.onager, dueWestOf(westGate, 175));
      final enemy = soldier(
        UnitType.infantry,
        dueWestOf(westGate, 175) + const Offset(0, 150),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[onager, enemy]);

      expect(battle.orderAttackUnit(onager, enemy), isTrue);
      runFor(battle, 4);

      expect(enemy.health, lessThan(fullHealth), reason: 'it shot the unit');
      expect(
        battle.castleParts.healthOf(westGate),
        gateHealth,
        reason: 'and left the gate alone',
      );
      expect(onager.attackTargetPart, isNull);
    });

    test('it keeps the unit it was given until it is told something else', () {
      final onager = soldier(UnitType.onager, openGround);
      final told = soldier(
        UnitType.infantry,
        openGround + const Offset(150, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final nearer = soldier(
        UnitType.infantry,
        openGround + const Offset(135, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[onager, told, nearer]);

      battle.orderAttackUnit(onager, told);
      runFor(battle, 4);

      expect(told.health, lessThan(fullHealth));
      expect(nearer.health, fullHealth, reason: 'not the one it was given');
    });

    test('once its target has fallen it goes back to masonry', () {
      final onager = soldier(UnitType.onager, dueWestOf(westGate, 175));
      final doomed = soldier(
        UnitType.infantry,
        dueWestOf(westGate, 175) + const Offset(0, 150),
        side: BattleRole.defense,
        health: 1,
      );
      final survivor = soldier(
        UnitType.infantry,
        BattleField.defenderCastle.courtyard.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[onager, doomed, survivor]);

      battle.orderAttackUnit(onager, doomed);
      runFor(battle, 2);
      expect(battle.units, isNot(contains(doomed)));

      expect(onager.orderedUnitId, isNull);
      runFor(battle, 2);
      expect(onager.attackTargetPart, westWall);
    });

    test('a new move order drops the unit it was told to shoot', () {
      final onager = soldier(UnitType.onager, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(150, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[onager, enemy]);
      battle.orderAttackUnit(onager, enemy);

      battle.orderMove(onager, openGround + const Offset(0, 300));

      expect(onager.orderedUnitId, isNull);
      runFor(battle, 3);
      expect(enemy.health, fullHealth, reason: 'the order went with it');
    });

    test('an order on a Ladder waiting to be used is refused', () {
      final archer = soldier(UnitType.archer, openGround);
      final ladder = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.ladder,
        side: BattleRole.defense,
        position: openGround + const Offset(60, 0),
        isFixedInPlace: true,
      );
      final battle = battleWith(<BattleUnit>[archer, ladder]);

      expect(battle.orderAttackUnit(archer, ladder), isFalse);
      expect(battle.orderAt(archer, ladder.position), isTrue);
      expect(archer.orderedUnitId, isNull);
      expect(archer.target, isNotNull);
    });

    test('an order on its own side is refused', () {
      final archer = soldier(UnitType.archer, openGround);
      final friend = soldier(
        UnitType.infantry,
        openGround + const Offset(40, 0),
      );
      final battle = battleWith(<BattleUnit>[archer, friend]);

      expect(battle.orderAttackUnit(archer, friend), isFalse);
      expect(archer.orderedUnitId, isNull);
    });
  });
}
