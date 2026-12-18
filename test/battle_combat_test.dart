import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/combat_rules.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';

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

const Random neverMisses = FixedRandom(doubleValue: 1);

const Random alwaysMisses = FixedRandom(doubleValue: 0);

BattleState battleWith(
  List<BattleUnit> units, {
  int seconds = 300,
  Random random = neverMisses,
  int campaign = campaignWithoutReactionDelay,
}) => BattleState(
  units: units,
  startingSeconds: seconds,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: random,
);

const Offset openGround = Offset(100, 150);

void main() {
  group('1. units attack by themselves, and stop when paused', () {
    test('an enemy inside reach is struck once a second', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      expect(defender.health, fullHealth);

      battle.tick(1);

      expect(attacker.isAttacking, isTrue);
      expect(attacker.attackTargetId, defender.id);
      expect(
        defender.health,
        fullHealth - damagePerHit(UnitType.infantry, UnitType.infantry),
      );
      expect(attacker.health, lessThan(fullHealth));
    });

    test('three seconds of fighting is three strikes', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.archer,
        openGround + const Offset(25, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      for (var i = 0; i < 12; i++) {
        battle.tick(0.25);
      }

      final perStrike = damagePerHit(UnitType.infantry, UnitType.archer);
      expect(defender.health, closeTo(fullHealth - perStrike * 3, 0.0001));
    });

    test('an enemy out of reach is left alone', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final far = soldier(
        UnitType.infantry,
        openGround + const Offset(200, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, far]);

      battle.tick(5);

      expect(far.health, fullHealth);
      expect(attacker.isAttacking, isFalse);
    });

    test('an enemy walking into reach is struck from then on', () {
      final archer = soldier(UnitType.archer, openGround);
      final walker = soldier(
        UnitType.infantry,
        openGround + const Offset(300, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, walker]);

      battle.tick(1);
      expect(walker.health, fullHealth);

      walker.position = openGround + const Offset(60, 0);
      battle.tick(1);

      expect(walker.health, lessThan(fullHealth));
      expect(archer.attackTargetId, walker.id);
    });

    test('nobody strikes while the battle is paused', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      battle.pause();
      battle.tick(10);

      expect(defender.health, fullHealth);
      expect(attacker.health, fullHealth);
      expect(attacker.isAttacking, isFalse);
    });

    test('pausing part way through keeps the damage already done', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      battle.tick(1);
      final hurtBy = fullHealth - defender.health;
      expect(hurtBy, greaterThan(0));

      battle.pause();
      battle.tick(10);
      expect(fullHealth - defender.health, hurtBy);

      battle.resume();
      battle.tick(1);
      expect(fullHealth - defender.health, closeTo(hurtBy * 2, 0.0001));
    });

    test('no strike can be banked up while there is nothing in reach', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.infantry,
        openGround + const Offset(400, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      battle.tick(10);
      expect(defender.health, fullHealth);

      defender.position = openGround + const Offset(20, 0);
      battle.tick(1);
      expect(
        fullHealth - defender.health,
        closeTo(damagePerHit(UnitType.infantry, UnitType.infantry), 0.0001),
      );
    });

    test('a half-finished countdown is dropped when the target leaves', () {
      final archer = soldier(UnitType.archer, openGround);
      final leaving = soldier(
        UnitType.archer,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, leaving]);

      battle.tick(0.5);
      expect(leaving.health, lessThan(fullHealth));

      leaving.position = openGround + const Offset(400, 0);
      battle.tick(0.01);

      final fresh = soldier(
        UnitType.infantry,
        openGround + const Offset(50, 0),
        side: BattleRole.defense,
      );
      battle.units.add(fresh);
      battle.tick(0.4);

      expect(fresh.health, lessThan(fullHealth));
    });

    test('strikes left over from a kill are not saved up', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final doomed = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 2,
      );
      final next = soldier(
        UnitType.infantry,
        openGround + const Offset(400, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, doomed, next]);

      battle.tick(5);
      expect(battle.units, <BattleUnit>[attacker, next]);

      next.position = openGround + const Offset(20, 0);
      battle.tick(0.5);

      expect(
        fullHealth - next.health,
        closeTo(damagePerHit(UnitType.infantry, UnitType.infantry), 0.0001),
      );
    });

    test('a friend standing in reach is never struck', () {
      final one = soldier(UnitType.infantry, openGround);
      final two = soldier(UnitType.infantry, openGround + const Offset(15, 0));
      final battle = battleWith(<BattleUnit>[one, two]);

      battle.tick(5);

      expect(one.health, fullHealth);
      expect(two.health, fullHealth);
    });

    test('an Onager cannot hit an enemy that has got in close', () {
      final onager = soldier(UnitType.onager, openGround);
      final close = soldier(
        UnitType.infantry,
        openGround + const Offset(40, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[onager, close]);

      battle.tick(2);

      expect(close.health, fullHealth);
      expect(onager.isAttacking, isFalse);
    });

    test('an Onager hits an enemy out in its band, once told to', () {
      final onager = soldier(UnitType.onager, openGround);
      final far = soldier(
        UnitType.infantry,
        openGround + const Offset(150, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[onager, far]);
      expect(battle.orderAttackUnit(onager, far), isTrue);

      battle.tick(1);

      expect(
        far.health,
        fullHealth - damagePerHit(UnitType.onager, UnitType.infantry),
      );
    });

    test('a unit strikes the nearest enemy it can reach', () {
      final archer = soldier(UnitType.archer, openGround);
      final near = soldier(
        UnitType.infantry,
        openGround + const Offset(30, 0),
        side: BattleRole.defense,
      );
      final far = soldier(
        UnitType.infantry,
        openGround + const Offset(120, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, far, near]);

      battle.tick(1);

      expect(archer.attackTargetId, near.id);
      expect(near.health, lessThan(fullHealth));
      expect(far.health, fullHealth);
    });

    test('a unit sticks with its target instead of swapping about', () {
      final archer = soldier(UnitType.archer, openGround);
      final first = soldier(
        UnitType.infantry,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, first]);
      battle.tick(1);
      expect(archer.attackTargetId, first.id);

      final closer = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      battle.units.add(closer);
      battle.tick(1);

      expect(archer.attackTargetId, first.id);
      expect(closer.health, fullHealth);
    });

    test('a Ladder on a wall never strikes anything', () {
      final ladder = soldier(UnitType.ladder, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(10, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[ladder, enemy]);

      battle.tick(5);

      expect(enemy.health, fullHealth);
      expect(ladder.isAttacking, isFalse);
    });
  });

  group('2. damage follows the counter system', () {
    test('Infantry does more to Cavalry than to an Archer', () {
      final cavalryHurt = _oneStrike(UnitType.infantry, UnitType.cavalry);
      final archerHurt = _oneStrike(UnitType.infantry, UnitType.archer);

      expect(cavalryHurt, greaterThan(archerHurt));
      expect(cavalryHurt, closeTo(8 * 1.35, 0.0001));
      expect(archerHurt, closeTo(8 * 0.75, 0.0001));
    });

    test('each matchup in the ring lands its own multiplier', () {
      expect(
        _oneStrike(UnitType.cavalry, UnitType.archer),
        closeTo(10 * 1.5, 0.0001),
      );
      expect(
        _oneStrike(UnitType.archer, UnitType.infantry),
        closeTo(7 * 1.5, 0.0001),
      );
      expect(
        _oneStrike(UnitType.infantry, UnitType.infantry),
        closeTo(8, 0.0001),
      );
    });

    test('a battle strike takes off exactly what the rules say', () {
      for (final attacker in UnitType.values) {
        for (final target in UnitType.values) {
          if (attacker == UnitType.ladder || target == UnitType.ladder) {
            continue;
          }
          expect(
            _oneStrike(attacker, target),
            closeTo(damagePerHit(attacker, target), 0.0001),
            reason: '$attacker striking $target',
          );
        }
      }
    });
  });

  group('3. a carried Ladder never protects its carrier', () {
    test('a carrier is targeted and hurt like anybody else', () {
      final attacker = soldier(
        UnitType.archer,
        openGround,
        side: BattleRole.defense,
      );
      final carrier = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[attacker, carrier]);

      battle.tick(1);

      expect(attacker.attackTargetId, carrier.id);
      expect(carrier.health, lessThan(fullHealth));
    });

    test('an enemy picks the nearer unit, Ladder or no Ladder', () {
      final attacker = soldier(
        UnitType.archer,
        openGround,
        side: BattleRole.defense,
      );
      final carrier = soldier(
        UnitType.infantry,
        openGround + const Offset(15, 0),
        ladders: 1,
      );
      final plain = soldier(
        UnitType.infantry,
        openGround + const Offset(100, 0),
      );
      final battle = battleWith(<BattleUnit>[attacker, carrier, plain]);

      battle.tick(1);

      expect(attacker.attackTargetId, carrier.id);
      expect(carrier.health, lessThan(fullHealth));
      expect(plain.health, fullHealth);
    });

    test('damage aimed at a carrier lands in full', () {
      final carrier = soldier(UnitType.infantry, openGround, ladders: 1);

      carrier.takeAttackDamage(40);

      expect(carrier.health, fullHealth - 40);
    });

    test('a carrier can be killed outright, Ladder and all', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final carrier = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        ladders: 1,
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[attacker, carrier]);

      battle.tick(1);

      expect(battle.units, <BattleUnit>[attacker]);
      expect(
        battle.units.where((unit) => unit.type == UnitType.ladder),
        isEmpty,
      );
    });

    test(
      'the Ladder it carries is never hurt by the fire the carrier takes',
      () {
        final attacker = soldier(
          UnitType.archer,
          openGround,
          side: BattleRole.defense,
        );
        final carrier = soldier(
          UnitType.infantry,
          openGround + const Offset(20, 0),
          ladders: 2,
        );
        final battle = battleWith(<BattleUnit>[attacker, carrier]);

        battle.tick(3);

        expect(carrier.health, lessThan(fullHealth));
        expect(carrier.laddersCarried, 2);
        expect(battle.units.length, 2);
      },
    );

    test('a carrier still strikes back while it carries one', () {
      final carrier = soldier(UnitType.infantry, openGround, ladders: 1);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[carrier, enemy]);

      battle.tick(1);

      expect(enemy.health, lessThan(fullHealth));
    });
  });

  group('4. raising a Ladder takes 2.5 seconds', () {
    test('it only finishes once the time is up', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 1);
      final battle = battleWith(<BattleUnit>[carrier]);

      expect(battle.orderRaiseLadder(carrier, _westWall), isTrue);
      expect(carrier.isScaling, isTrue);

      battle.tick(2.4);
      expect(carrier.laddersCarried, 1);
      expect(battle.units.length, 1);
      expect(carrier.scalingProgress, closeTo(2.4 / 2.5, 0.0001));

      battle.tick(0.2);
      expect(carrier.laddersCarried, 0);
      expect(carrier.isScaling, isFalse);
      expect(battle.units.length, 2);
    });

    test('the carrier walks to the wall first, then raises it', () {
      final carrier = soldier(
        UnitType.infantry,
        const Offset(700, 176),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[carrier]);

      expect(battle.orderRaiseLadder(carrier, _westWall), isTrue);
      expect(carrier.hasOrder, isTrue);

      battle.tick(1);
      expect(carrier.isScaling, isTrue);
      expect(carrier.scalingProgress, 0);

      for (var i = 0; i < 20; i++) {
        battle.tick(0.5);
      }
      expect(carrier.laddersCarried, 0);
      expect(
        battle.units.where((unit) => unit.type == UnitType.ladder).length,
        1,
      );
    });

    test('a carrier that dies part way through raises nothing', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 1);
      final killer = soldier(
        UnitType.cavalry,
        _againstTheWall() + const Offset(-20, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      final battle = battleWith(<BattleUnit>[carrier, killer]);
      battle.orderRaiseLadder(carrier, _westWall);

      battle.tick(1);
      expect(carrier.isScaling, isTrue);
      expect(carrier.health, lessThan(fullHealth));

      carrier.health = 1;
      battle.tick(1);
      expect(battle.units, isNot(contains(carrier)));

      battle.tick(5);
      expect(
        battle.units.where((unit) => unit.type == UnitType.ladder),
        isEmpty,
      );
    });

    test('a new order cancels the attempt, and the Ladder is kept', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 1);
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, _westWall);
      battle.tick(1);

      expect(battle.orderMove(carrier, openGround), isTrue);

      expect(carrier.isScaling, isFalse);
      expect(carrier.laddersCarried, 1);
      battle.tick(5);
      expect(
        battle.units.where((unit) => unit.type == UnitType.ladder),
        isEmpty,
      );
    });

    test('walking away from the wall stops the clock, coming back resumes', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 1);
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, _westWall);

      battle.tick(1);
      final doneSoFar = carrier.scalingProgress;
      expect(doneSoFar, greaterThan(0));

      carrier.position = openGround;
      battle.tick(5);
      expect(carrier.scalingProgress, doneSoFar);
      expect(carrier.isScaling, isTrue);

      carrier.position = _againstTheWall();
      battle.tick(2);
      expect(carrier.laddersCarried, 0);
    });

    test('a carrier with two Ladders keeps one and can raise it later', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 2);
      final battle = battleWith(<BattleUnit>[carrier]);

      battle.orderRaiseLadder(carrier, _westWall);
      battle.tick(3);
      expect(carrier.laddersCarried, 1);

      expect(battle.orderRaiseLadder(carrier, _westWall), isTrue);
      battle.tick(3);
      expect(carrier.laddersCarried, 0);
      expect(
        battle.units.where((unit) => unit.type == UnitType.ladder).length,
        2,
      );
    });

    test('a carrier with nothing left cannot be ordered to raise one', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall());
      final battle = battleWith(<BattleUnit>[carrier]);

      expect(battle.orderRaiseLadder(carrier, _westWall), isFalse);
      expect(carrier.isScaling, isFalse);
    });
  });

  group('4b. a raised Ladder is on its own, and pinned there', () {
    test('it stands where it was raised, on its carrier\'s side', () {
      final spot = _againstTheWall();
      final carrier = soldier(UnitType.infantry, spot, ladders: 1);
      final battle = battleWith(<BattleUnit>[carrier]);

      battle.orderRaiseLadder(carrier, _westWall);
      battle.tick(3);

      final ladder = _ladderIn(battle);
      expect(ladder.position, spot);
      expect(ladder.side, carrier.side);
      expect(ladder.isFixedInPlace, isTrue);
    });

    test('it can be targeted and hurt', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 1);
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, _westWall);
      battle.tick(3);
      final ladder = _ladderIn(battle);

      carrier.position = openGround;
      final enemy = soldier(
        UnitType.infantry,
        ladder.position + const Offset(20, 0),
        side: BattleRole.defense,
      );
      battle.units.add(enemy);
      battle.tick(1);

      expect(enemy.attackTargetId, ladder.id);
      expect(
        ladder.health,
        closeTo(
          fullHealth - damagePerHit(UnitType.infantry, UnitType.ladder),
          0.0001,
        ),
      );
    });

    test('it cannot be picked, ordered or moved', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 1);
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, _westWall);
      battle.tick(3);
      final ladder = _ladderIn(battle);
      final wasAt = ladder.position;

      expect(ladder.canBeMoved, isFalse);
      expect(battle.select(ladder), isFalse);
      expect(battle.selectedUnit, isNull);
      expect(battle.orderMove(ladder, openGround), isFalse);
      expect(ladder.target, isNull);

      ladder.target = openGround;
      battle.tick(5);
      expect(ladder.position, wasAt);
    });

    test('it never strikes anything', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 1);
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, _westWall);
      battle.tick(3);
      final ladder = _ladderIn(battle);

      final enemy = soldier(
        UnitType.infantry,
        ladder.position + const Offset(10, 0),
        side: BattleRole.defense,
        health: fullHealth,
      );
      battle.units.add(enemy);
      carrier.position = openGround;
      battle.tick(1);

      expect(ladder.isAttacking, isFalse);
      expect(enemy.health, fullHealth);
    });

    test('its carrier can still be commanded afterwards', () {
      final carrier = soldier(UnitType.infantry, _againstTheWall(), ladders: 1);
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, _westWall);
      battle.tick(3);

      expect(battle.select(carrier), isTrue);
      expect(battle.orderMove(carrier, openGround), isTrue);
    });
  });
  group('5. a wall breaking under a unit', () {
    test('a unit on that section loses 30 health, once', () {
      final battle = battleWith(<BattleUnit>[]);
      final section = battle.castleParts.wallSections.first;
      final stone = battle.castleParts.rectOf(section)!;
      final onTheWall = soldier(UnitType.archer, stone.center);
      battle.units.add(onTheWall);

      expect(battle.destroyCastlePart(section), isTrue);

      expect(onTheWall.health, fullHealth - wallBreakFallDamage);
      expect(battle.castleParts.isDestroyed(section), isTrue);
    });

    test('breaking the same section again does nothing', () {
      final battle = battleWith(<BattleUnit>[]);
      final section = battle.castleParts.wallSections.first;
      final onTheWall = soldier(
        UnitType.archer,
        battle.castleParts.rectOf(section)!.center,
      );
      battle.units.add(onTheWall);

      battle.destroyCastlePart(section);
      final afterTheFall = onTheWall.health;

      expect(battle.destroyCastlePart(section), isFalse);
      expect(onTheWall.health, afterTheFall);
    });

    test('a unit on another section is untouched', () {
      final battle = battleWith(<BattleUnit>[]);
      final breaking = battle.castleParts.wallSections.first;
      final standing = battle.castleParts.wallSections.firstWhere(
        (section) => !_overlaps(
          battle.castleParts.rectOf(section)!,
          battle.castleParts.rectOf(breaking)!,
        ),
      );
      final safe = soldier(
        UnitType.archer,
        battle.castleParts.rectOf(standing)!.center,
      );
      battle.units.add(safe);

      battle.destroyCastlePart(breaking);

      expect(safe.health, fullHealth);
      expect(battle.castleParts.isIntact(standing), isTrue);
    });

    test('a unit on open ground is untouched', () {
      final onTheGrass = soldier(UnitType.infantry, openGround);
      final battle = battleWith(<BattleUnit>[onTheGrass]);

      battle.destroyCastlePart(battle.castleParts.wallSections.first);

      expect(onTheGrass.health, fullHealth);
    });

    test('the fall ignores a carried Ladder: the wall goes either way', () {
      final battle = battleWith(<BattleUnit>[]);
      final section = battle.castleParts.wallSections.first;
      final carrier = soldier(
        UnitType.infantry,
        battle.castleParts.rectOf(section)!.center,
        ladders: 1,
      );
      battle.units.add(carrier);

      battle.destroyCastlePart(section);

      expect(carrier.health, fullHealth - wallBreakFallDamage);
    });

    test('a unit already hurt can be finished off by the fall', () {
      final battle = battleWith(<BattleUnit>[]);
      final section = battle.castleParts.wallSections.first;
      final nearlyGone = soldier(
        UnitType.archer,
        battle.castleParts.rectOf(section)!.center,
        health: 20,
      );
      battle.units.add(nearlyGone);

      battle.destroyCastlePart(section);

      expect(nearlyGone.health, 0);
      expect(battle.units, isNot(contains(nearlyGone)));
    });

    test('it takes the same 30 off however hurt the unit already was', () {
      final battle = battleWith(<BattleUnit>[]);
      final section = battle.castleParts.wallSections.first;
      final hurt = soldier(
        UnitType.archer,
        battle.castleParts.rectOf(section)!.center,
        health: 80,
      );
      battle.units.add(hurt);

      battle.destroyCastlePart(section);

      expect(hurt.health, 50);
    });

    test('every section of every ring can be knocked down on its own', () {
      final battle = battleWith(<BattleUnit>[]);
      final sections = battle.castleParts.wallSections;

      expect(
        sections.length,
        BattleField.defenderCastle.rings.length * CastleSide.values.length,
      );
      for (final section in sections) {
        expect(
          battle.castleParts.isIntact(section),
          isTrue,
          reason: '$section',
        );
        expect(battle.destroyCastlePart(section), isTrue, reason: '$section');
      }
      expect(battle.castleParts.destroyedParts.length, sections.length);
    });

    test('a section that is not part of the castle cannot break', () {
      final battle = battleWith(<BattleUnit>[]);

      expect(
        battle.destroyCastlePart(
          const CastlePart.wall(ring: 99, side: CastleSide.north),
        ),
        isFalse,
      );
      expect(battle.castleParts.destroyedParts, isEmpty);
    });
  });

  group('6. a unit at 0 health leaves the field', () {
    test('it is taken off the unit list the moment it falls', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final doomed = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[attacker, doomed]);

      battle.tick(1);

      expect(doomed.health, 0);
      expect(doomed.isDestroyed, isTrue);
      expect(battle.units, isNot(contains(doomed)));
      expect(battle.unitById(doomed.id), isNull);
    });

    test('a fight carries on to the end and nobody overkills', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 10,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      battle.tick(5);

      expect(defender.health, 0);
      expect(battle.units, <BattleUnit>[attacker]);
    });

    test('its killer goes idle, ready for the next enemy', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final doomed = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final next = soldier(
        UnitType.archer,
        openGround + const Offset(400, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, doomed, next]);

      battle.tick(1);
      expect(attacker.isAttacking, isFalse);
      expect(attacker.attackTargetId, isNull);

      next.position = openGround + const Offset(25, 0);
      battle.tick(1);

      expect(attacker.attackTargetId, next.id);
      expect(next.health, lessThan(fullHealth));
    });

    test('a unit whose target dies keeps the order it was given', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final doomed = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[attacker, doomed]);
      battle.orderMove(attacker, const Offset(400, 150));

      battle.tick(1);

      expect(attacker.isAttacking, isFalse);
      expect(attacker.hasOrder, isTrue);
    });

    test('a destroyed unit the player had picked is let go of', () {
      final enemy = soldier(
        UnitType.cavalry,
        openGround,
        side: BattleRole.defense,
      );
      final doomed = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[enemy, doomed]);

      expect(battle.select(doomed), isTrue);
      battle.tick(1);

      expect(battle.selectedUnit, isNull);
      expect(battle.units, <BattleUnit>[enemy]);
    });

    test('the screen is told, so the HUD drops it too', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final doomed = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[attacker, doomed]);
      var redraws = 0;
      battle.addListener(() => redraws++);

      battle.tick(0.5);

      expect(battle.units, <BattleUnit>[attacker]);
      expect(redraws, 1);
    });

    test('health never goes below 0 and never comes back', () {
      final unit = soldier(UnitType.infantry, openGround, health: 4);

      unit.takeAttackDamage(100);
      expect(unit.health, 0);

      unit.takeAttackDamage(100);
      expect(unit.health, 0);
      unit.takeCollapseDamage();
      expect(unit.health, 0);
      unit.takeAttackDamage(-50);
      expect(unit.health, 0);
    });

    test('a unit sitting at full health stays there', () {
      final unit = soldier(UnitType.infantry, openGround);

      unit.takeAttackDamage(0);
      unit.takeAttackDamage(-20);

      expect(unit.health, fullHealth);
    });
  });
}

double _oneStrike(UnitType attacker, UnitType target) {
  final reach = attackRangeOf(attacker);
  final apart = reach.nearest > 0 ? reach.nearest + 1 : 1.0;
  final hitter = soldier(attacker, openGround);
  final hit = soldier(
    target,
    openGround + Offset(apart, 0),
    side: BattleRole.defense,
    health: fullHealth,
  );
  final battle = battleWith(<BattleUnit>[hitter, hit]);
  if (!autoAttacksUnits(attacker)) {
    battle.orderAttackUnit(hitter, hit);
  }
  battle.tick(1);
  return fullHealth - hit.health;
}

const CastlePart _westWall = CastlePart.wall(ring: 0, side: CastleSide.west);

Offset _againstTheWall() {
  final wall = BattleField.defenderCastle.outerRing.wallOn(CastleSide.west);
  return Offset(wall.left - BattleField.unitRadius / 2, wall.center.dy);
}

BattleUnit _ladderIn(BattleState battle) =>
    battle.units.firstWhere((unit) => unit.type == UnitType.ladder);

bool _overlaps(Rect one, Rect other) => one.overlaps(other);
