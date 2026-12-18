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
}) => BattleState(units: units, startingSeconds: 600, playerSide: playerSide);

void runFor(BattleState battle, double seconds) {
  for (var i = 0; i < (seconds / 0.25).round(); i++) {
    battle.tick(0.25);
  }
}

Offset insideAt(double y) =>
    Offset(BattleField.defenderCastle.courtyard.left + 40, y);

void main() {
  group('1. a destroyed wall or gate is open to everybody', () {
    test('the attacker walks straight through a breached wall', () {
      final y = frontWallSpot.dy;
      final infantry = soldier(UnitType.infantry, Offset(700, y));
      final battle = battleWith(<BattleUnit>[infantry]);

      battle.orderMove(infantry, insideAt(y));
      runFor(battle, 20);
      expect(
        rectHoldsPoint(BattleField.defenderCastle.courtyard, infantry.position),
        isFalse,
        reason: 'an intact wall keeps it out',
      );

      expect(battle.destroyCastlePart(westWall), isTrue);
      battle.orderMove(infantry, insideAt(y));
      runFor(battle, 30);

      expect(infantry.position, insideAt(y));
    });

    test('the attacker walks through a broken gate', () {
      final y = frontGateway.center.dy;
      final cavalry = soldier(UnitType.cavalry, Offset(700, y));
      final battle = battleWith(<BattleUnit>[cavalry]);

      battle.orderMove(cavalry, insideAt(y));
      runFor(battle, 20);
      expect(
        rectHoldsPoint(BattleField.defenderCastle.courtyard, cavalry.position),
        isFalse,
        reason: 'an intact gate keeps the enemy out',
      );

      expect(battle.destroyCastlePart(westGate), isTrue);
      battle.orderMove(cavalry, insideAt(y));
      runFor(battle, 30);

      expect(cavalry.position, insideAt(y));
    });

    test('an Onager gets in too, and it can never climb', () {
      final y = frontWallSpot.dy;
      final onager = soldier(UnitType.onager, Offset(700, y));
      final battle = battleWith(<BattleUnit>[onager]);
      battle.destroyCastlePart(westWall);

      battle.orderMove(onager, insideAt(y));
      runFor(battle, 60);

      expect(onager.position, insideAt(y));
    });

    test('the defender walks out through a breach as well', () {
      final y = frontWallSpot.dy;
      final archer = soldier(
        UnitType.archer,
        insideAt(y),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        archer,
      ], playerSide: BattleRole.defense);

      battle.orderMove(archer, Offset(700, y));
      runFor(battle, 20);
      expect(archer.position, Offset(700, y), reason: 'out through its gate');

      battle.destroyCastlePart(westWall);
      battle.orderMove(archer, Offset(700, y));
      runFor(battle, 30);

      expect(archer.position, Offset(700, y));
    });

    test('a breach in one wall does not open the others', () {
      final battle = battleWith(<BattleUnit>[]);
      final middle = frontWallStone.center;

      bool anyBarHolds(Offset point) => battle.castleParts
          .barsAgainst(BattleRole.offense)
          .any((bar) => rectHoldsPoint(bar, point));

      expect(anyBarHolds(middle), isTrue);
      battle.destroyCastlePart(westWall);
      expect(anyBarHolds(middle), isFalse);

      expect(battle.castleParts.barsAgainst(BattleRole.offense), hasLength(3));
    });
  });

  group('1b. an intact gate is its owner\'s alone', () {
    test('its owner may pass it, its enemy may not', () {
      final parts = battleWith(<BattleUnit>[]).castleParts;

      expect(parts.isPassableFor(westGate, BattleRole.defense), isTrue);
      expect(parts.isPassableFor(westGate, BattleRole.offense), isFalse);
      expect(parts.isPassableFor(westWall, BattleRole.defense), isFalse);
      expect(parts.isPassableFor(westWall, BattleRole.offense), isFalse);
    });

    test('once broken it is open to both', () {
      final battle = battleWith(<BattleUnit>[]);
      battle.destroyCastlePart(westGate);

      for (final side in BattleRole.values) {
        expect(
          battle.castleParts.isPassableFor(westGate, side),
          isTrue,
          reason: side.name,
        );
      }
    });

    test('the owner gets a gap in the wall, the enemy gets solid stone', () {
      final parts = battleWith(<BattleUnit>[]).castleParts;

      final enemyBars = parts
          .barsAgainst(BattleRole.offense)
          .where((bar) => bar.overlaps(frontGateway))
          .toList();
      expect(enemyBars, hasLength(1));
      expect(enemyBars.single, frontWallStone);

      final ownerBars = parts
          .barsAgainst(BattleRole.defense)
          .where(
            (bar) =>
                bar.left == frontWallStone.left &&
                bar.right == frontWallStone.right,
          )
          .toList();
      expect(ownerBars, hasLength(2));
      for (final bar in ownerBars) {
        expect(bar.overlaps(frontGateway), isFalse);
      }
      expect(ownerBars.first.bottom, frontGateway.top);
      expect(ownerBars.last.top, frontGateway.bottom);
    });

    test('a defender on its own wall walks down into its courtyard', () {
      final onTheWall = soldier(
        UnitType.archer,
        Offset(frontWallStone.center.dx, frontWallSpot.dy),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        onTheWall,
      ], playerSide: BattleRole.defense);
      final yard = BattleField.defenderCastle.courtyard.center;

      battle.orderMove(onTheWall, yard);
      runFor(battle, 40);

      expect(onTheWall.position, yard);
      expect(onTheWall.isClimbing, isFalse, reason: 'the climb is finished');
    });

    test('an ATTACKER on the wall cannot step off into the field', () {
      final onTheWall = soldier(
        UnitType.archer,
        Offset(frontWallStone.center.dx, frontWallSpot.dy),
      );
      final battle = battleWith(<BattleUnit>[onTheWall]);

      battle.orderMove(onTheWall, Offset(700, frontWallSpot.dy));
      runFor(battle, 40);

      expect(
        onTheWall.position.dx,
        greaterThan(frontWallStone.left),
        reason: 'it never got out into the field',
      );
      expect(rectHoldsPoint(BattleField.whole, onTheWall.position), isTrue);
    });

    test('a DEFENDER on the wall walks down and out of its own gate', () {
      final onTheWall = soldier(
        UnitType.archer,
        Offset(frontWallStone.center.dx, frontWallSpot.dy),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        onTheWall,
      ], playerSide: BattleRole.defense);

      battle.orderMove(onTheWall, Offset(700, frontWallSpot.dy));
      runFor(battle, 60);

      expect(
        onTheWall.position,
        Offset(700, frontWallSpot.dy),
        reason: 'down the steps, across the yard, out of its own gate',
      );
    });

    test('a unit stopped at a wall can be ordered away from it again', () {
      final y = frontWallSpot.dy;
      final infantry = soldier(UnitType.infantry, Offset(700, y));
      final battle = battleWith(<BattleUnit>[infantry]);

      battle.orderMove(infantry, insideAt(y));
      runFor(battle, 20);
      expect(
        rectHoldsPoint(BattleField.defenderCastle.courtyard, infantry.position),
        isFalse,
      );

      battle.orderMove(infantry, Offset(500, y));
      runFor(battle, 30);

      expect(infantry.position, Offset(500, y));
    });

    test('a climbing unit is stopped by none of it', () {
      final y = frontWallSpot.dy;
      final infantry = soldier(UnitType.infantry, Offset(700, y));
      final battle = battleWith(<BattleUnit>[infantry]);
      infantry.isClimbing = true;

      expect(
        battle.stopBeforeCastle(infantry, Offset(700, y), insideAt(y)),
        isNull,
      );
    });
  });
}
