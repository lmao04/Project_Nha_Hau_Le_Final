import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

import 'test_helpers.dart';

const CastlePart westWall = CastlePart.wall(ring: 0, side: CastleSide.west);
const CastlePart westGate = CastlePart.gate(ring: 0, side: CastleSide.west);

const Offset openGround = Offset(200, 150);

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
  int ladders = 0,
  bool raisedLadder = false,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  laddersCarried: ladders,
  isFixedInPlace: type == UnitType.ladder,
  isRaisedLadder: raisedLadder,
);

BattleState battleWith(List<BattleUnit> units) => BattleState(
  units: units,
  startingSeconds: 600,
  playerSide: BattleRole.offense,
  random: const FixedRandom(doubleValue: 1),
);

void main() {
  group('2. Stop halts the picked unit', () {
    test('it works for every unit type', () {
      for (final type in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
        UnitType.onager,
      ]) {
        final unit = soldier(type, openGround);
        final battle = battleWith(<BattleUnit>[unit]);
        battle.select(unit);
        battle.orderMove(unit, const Offset(600, 150));

        battle.tick(1);
        final stoppedAt = unit.position;
        expect(stoppedAt.dx, greaterThan(openGround.dx), reason: '$type');

        expect(battle.stopSelected(), isTrue, reason: '$type');
        expect(unit.hasOrder, isFalse, reason: '$type');

        battle.tick(10);
        expect(unit.position, stoppedAt, reason: '$type');
      }
    });

    test('it cancels an ordered attack on the castle', () {
      final infantry = soldier(
        UnitType.infantry,
        Offset(frontGateway.left - 20, frontGateway.center.dy),
      );
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.select(infantry);
      battle.orderAttackCastle(infantry, westGate);
      battle.tick(1);
      final hitFor = gateHealth - battle.castleParts.healthOf(westGate);
      expect(hitFor, greaterThan(0), reason: 'it landed one');

      battle.stopSelected();

      expect(infantry.isAttackingCastle, isFalse);
      battle.tick(30);
      expect(
        gateHealth - battle.castleParts.healthOf(westGate),
        hitFor,
        reason: 'no more hits',
      );
    });

    test('an Onager picks its wall up again, because that is automatic', () {
      final stone = frontWallStone;
      final onager = soldier(
        UnitType.onager,
        Offset(stone.left - 175, frontWallSpot.dy),
      );
      final battle = battleWith(<BattleUnit>[onager]);
      battle.select(onager);
      battle.orderAttackCastle(onager, westWall);
      battle.tick(3);
      expect(battle.castleParts.hitsOn(westWall), 1);

      battle.stopSelected();

      expect(onager.isAttackingCastle, isFalse);
      battle.tick(3);
      expect(onager.attackTargetPart, westWall);
      expect(battle.castleParts.hitsOn(westWall), 2);
    });

    test('it cancels a Ladder being raised, and keeps the Ladder', () {
      final carrier = soldier(
        UnitType.infantry,
        Offset(
          frontWallStone.left - BattleField.unitRadius / 2,
          frontWallSpot.dy,
        ),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.select(carrier);
      battle.orderRaiseLadder(carrier, westWall);
      battle.tick(1);
      expect(carrier.isScaling, isTrue);

      battle.stopSelected();

      expect(carrier.isScaling, isFalse);
      expect(carrier.laddersCarried, 1);
      battle.tick(10);
      expect(
        battle.units.where((unit) => unit.type == UnitType.ladder),
        isEmpty,
      );
    });

    test('it leaves the automatic fighting alone', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[infantry, enemy]);
      battle.select(infantry);

      battle.stopSelected();
      battle.tick(1);

      expect(enemy.health, lessThan(fullHealth));
    });

    test('with nothing picked there is nothing to stop', () {
      final battle = battleWith(<BattleUnit>[]);
      expect(battle.stopSelected(), isFalse);
    });
  });

  group('3. the Ladder action swaps between pick up and put down', () {
    test('carrying one offers to put it down', () {
      for (final type in <UnitType>[UnitType.infantry, UnitType.archer]) {
        final unit = soldier(type, openGround, ladders: 1);
        final battle = battleWith(<BattleUnit>[unit]);

        expect(
          battle.ladderActionFor(unit),
          LadderAction.putDown,
          reason: '$type',
        );
      }
    });

    test('standing by one offers to pick it up', () {
      for (final type in <UnitType>[UnitType.infantry, UnitType.archer]) {
        final unit = soldier(type, openGround);
        final ladder = soldier(
          UnitType.ladder,
          openGround + const Offset(20, 0),
        );
        final battle = battleWith(<BattleUnit>[unit, ladder]);

        expect(
          battle.ladderActionFor(unit),
          LadderAction.pickUp,
          reason: '$type',
        );
      }
    });

    test('it swaps the moment the Ladder changes hands', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);
      expect(battle.ladderActionFor(infantry), LadderAction.putDown);

      battle.useLadderAction(infantry);
      expect(battle.ladderActionFor(infantry), LadderAction.pickUp);

      battle.useLadderAction(infantry);
      expect(battle.ladderActionFor(infantry), LadderAction.putDown);
    });
  });

  group('4. Cavalry and Onagers can never use it', () {
    test('the action is off, and using it does nothing', () {
      for (final type in <UnitType>[UnitType.cavalry, UnitType.onager]) {
        final unit = soldier(type, openGround);
        final ladder = soldier(
          UnitType.ladder,
          openGround + const Offset(10, 0),
        );
        final battle = battleWith(<BattleUnit>[unit, ladder]);

        expect(
          battle.ladderActionFor(unit),
          LadderAction.none,
          reason: '$type',
        );
        expect(battle.useLadderAction(unit), isFalse, reason: '$type');
        expect(unit.laddersCarried, 0, reason: '$type');
        expect(battle.units, hasLength(2), reason: '$type');
      }
    });
  });

  group('5. out of reach means the action is off', () {
    test('no Ladder anywhere', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final battle = battleWith(<BattleUnit>[infantry]);

      expect(battle.ladderActionFor(infantry), LadderAction.none);
      expect(battle.useLadderAction(infantry), isFalse);
    });

    test('the reach is about two unit widths', () {
      expect(ladderPickUpReach, 31.2);
      expect(ladderPickUpReach, lessThan(BattleField.unitRadius * 3));
    });

    test('one just too far away', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final ladder = soldier(UnitType.ladder, openGround + const Offset(60, 0));
      final battle = battleWith(<BattleUnit>[infantry, ladder]);

      expect(battle.ladderActionFor(infantry), LadderAction.none);

      ladder.position = openGround + const Offset(ladderPickUpReach, 0);
      expect(battle.ladderActionFor(infantry), LadderAction.pickUp);

      ladder.position = openGround + const Offset(ladderPickUpReach + 0.5, 0);
      expect(battle.ladderActionFor(infantry), LadderAction.none);
    });

    test('the enemy\'s Ladder is no use', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final theirs = soldier(
        UnitType.ladder,
        openGround + const Offset(10, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[infantry, theirs]);

      expect(battle.ladderActionFor(infantry), LadderAction.none);
      expect(battle.units, hasLength(2));
    });

    test('a Ladder already raised cannot be taken back', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final raised = soldier(
        UnitType.ladder,
        openGround + const Offset(10, 0),
        raisedLadder: true,
      );
      final battle = battleWith(<BattleUnit>[infantry, raised]);

      expect(battle.ladderActionFor(infantry), LadderAction.none);
      expect(battle.ladderWithinReachOf(infantry), isNull);
    });

    test('an enemy unit cannot be commanded at all', () {
      final theirs = soldier(
        UnitType.infantry,
        openGround,
        side: BattleRole.defense,
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[theirs]);

      expect(battle.ladderActionFor(theirs), LadderAction.none);
      expect(battle.stopUnit(theirs), isFalse);
    });
  });

  group('6. putting one down and picking it up follow the Ladder rules', () {
    test('putting one down leaves it on the field, carried by nobody', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);

      expect(battle.useLadderAction(infantry), isTrue);

      final ladder = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      expect(infantry.laddersCarried, 0);
      expect(ladder.position, openGround);
      expect(ladder.side, infantry.side);
      expect(ladder.isRaisedLadder, isFalse);
      expect(ladder.isUnraisedLadder, isTrue);
    });

    test('one lying there cannot be targeted or hurt', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.useLadderAction(infantry);
      final ladder = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );

      infantry.position = const Offset(600, 150);
      final enemy = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      battle.units.add(enemy);
      battle.tick(5);

      expect(enemy.isAttacking, isFalse);
      expect(ladder.health, fullHealth);
      ladder.takeAttackDamage(999);
      expect(ladder.health, fullHealth);
    });

    test('one lying there takes no orders and cannot be picked', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.useLadderAction(infantry);
      final ladder = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );

      expect(ladder.canBeMoved, isFalse);
      expect(battle.select(ladder), isFalse);
      expect(battle.orderMove(ladder, const Offset(500, 150)), isFalse);
      expect(battle.stopUnit(ladder), isFalse);
    });

    test('a different unit can pick it up again', () {
      final dropper = soldier(UnitType.infantry, openGround, ladders: 1);
      final taker = soldier(UnitType.archer, openGround + const Offset(20, 0));
      final battle = battleWith(<BattleUnit>[dropper, taker]);

      battle.useLadderAction(dropper);
      expect(battle.units, hasLength(3));

      expect(battle.useLadderAction(taker), isTrue);

      expect(taker.laddersCarried, 1);
      expect(dropper.laddersCarried, 0);
      expect(battle.units, hasLength(2), reason: 'the Ladder is carried now');
    });

    test('the nearest one is the one picked up', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final near = soldier(UnitType.ladder, openGround + const Offset(8, 0));
      final far = soldier(UnitType.ladder, openGround + const Offset(28, 0));
      final battle = battleWith(<BattleUnit>[infantry, near, far]);

      expect(battle.ladderWithinReachOf(infantry), same(near));
      battle.useLadderAction(infantry);
      expect(battle.units, contains(far));
      expect(battle.units, isNot(contains(near)));
    });

    test('a carrier with two can put one down and keep the other', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 2);
      final battle = battleWith(<BattleUnit>[infantry]);

      battle.useLadderAction(infantry);

      expect(infantry.laddersCarried, 1);
      expect(battle.ladderActionFor(infantry), LadderAction.putDown);
    });

    test('a Ladder put down can still be raised by whoever takes it', () {
      final atTheWall = Offset(
        frontWallStone.left - BattleField.unitRadius / 2,
        frontWallSpot.dy,
      );
      final dropper = soldier(UnitType.infantry, atTheWall, ladders: 1);
      final battle = battleWith(<BattleUnit>[dropper]);
      battle.useLadderAction(dropper);

      final taker = soldier(UnitType.archer, atTheWall);
      battle.units.add(taker);
      expect(battle.useLadderAction(taker), isTrue);

      battle.orderRaiseLadder(taker, westWall);
      for (var i = 0; i < 16; i++) {
        battle.tick(0.25);
      }

      final raised = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      expect(raised.isRaisedLadder, isTrue);
      expect(raised.canBeTargeted, isTrue);
      expect(taker.laddersCarried, 0);
    });

    test('the action is off once time is up', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = BattleState(
        units: <BattleUnit>[infantry],
        startingSeconds: 1,
        playerSide: BattleRole.offense,
      );
      battle.tick(2);

      expect(battle.ladderActionFor(infantry), LadderAction.none);
      expect(battle.stopUnit(infantry), isFalse);
    });
  });
}
