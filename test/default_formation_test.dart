import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

import 'test_helpers.dart';

List<FieldUnit> onFieldOfType(DeploymentState state, UnitType type) =>
    state.deployed.where((unit) => unit.type == type).toList();

Offset spotOf(DeploymentState state, FieldUnit unit) =>
    unit.position ?? state.unitById(unit.carrierId!)!.position!;

void main() {
  group('the attacker formation', () {
    late DeploymentState state;

    setUp(() {
      state = DeploymentState(
        roster: <UnitType, int>{
          UnitType.infantry: 3,
          UnitType.archer: 2,
          UnitType.cavalry: 1,
          UnitType.onager: 2,
        },
        role: BattleRole.offense,
      );
    });

    test('Archers stand on line 1, closest to the enemy', () {
      final archers = onFieldOfType(state, UnitType.archer);

      expect(archers, hasLength(2));
      for (final archer in archers) {
        expect(archer.position!.dx, BattleField.lineOneX);
      }
    });

    test('Infantry and Cavalry stand together on line 2', () {
      for (final unit in <UnitType>[UnitType.infantry, UnitType.cavalry]) {
        for (final one in onFieldOfType(state, unit)) {
          expect(
            one.position!.dx,
            BattleField.lineTwoX,
            reason: '${unit.displayName} belongs in the middle line',
          );
        }
      }
    });

    test('Onagers stand on line 3, furthest back', () {
      final onagers = onFieldOfType(state, UnitType.onager);

      expect(onagers, hasLength(2));
      for (final onager in onagers) {
        expect(onager.position!.dx, BattleField.lineThreeX);
      }
    });

    test('line 1 really is nearer the enemy than lines 2 and 3', () {
      expect(BattleField.lineOneX, greaterThan(BattleField.lineTwoX));
      expect(BattleField.lineTwoX, greaterThan(BattleField.lineThreeX));
    });

    test('every unit starts inside the attacker zone', () {
      final zone = BattleField.attackerZone;
      for (final unit in state.deployed) {
        final at = spotOf(state, unit);
        expect(at.dx, inInclusiveRange(zone.left, zone.right));
        expect(at.dy, inInclusiveRange(zone.top, zone.bottom));
        expect(
          BattleField.canDeploy(BattleRole.offense, at),
          isTrue,
          reason: 'never on neutral ground or in the castle',
        );
      }
    });

    test('units on one line are spread out, not stacked up', () {
      final onagers = onFieldOfType(state, UnitType.onager);
      expect(onagers.first.position!.dy, isNot(onagers.last.position!.dy));
    });
  });

  group('the defender formation', () {
    test('Archers go up onto the wall', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.archer: 4},
        role: BattleRole.defense,
      );

      for (final archer in onFieldOfType(state, UnitType.archer)) {
        expect(archer.position!.dx, frontWallStone.center.dx);
      }
    });

    test('Archers past the wall capacity fall back behind the gate', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.archer: 8},
        role: BattleRole.defense,
      );
      final archers = onFieldOfType(state, UnitType.archer);

      final onWall = archers
          .where((unit) => unit.position!.dx == frontWallStone.center.dx)
          .toList();
      final behindGate = archers
          .where((unit) => unit.position!.dx != frontWallStone.center.dx)
          .toList();

      expect(onWall, hasLength(wallArcherCapacity));
      expect(behindGate, hasLength(8 - wallArcherCapacity));
      for (final archer in behindGate) {
        expect(
          archer.position!.dy,
          inInclusiveRange(frontGateway.top, frontGateway.bottom),
        );
        expect(archer.position!.dx, greaterThan(frontGateway.center.dx));
      }
    });

    test('exactly the wall capacity leaves nobody behind the gate', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.archer: wallArcherCapacity},
        role: BattleRole.defense,
      );

      expect(
        onFieldOfType(
          state,
          UnitType.archer,
        ).where((unit) => unit.position!.dx != frontWallStone.center.dx),
        isEmpty,
      );
    });

    test('Infantry, Cavalry and Onagers wait inside the castle', () {
      final state = DeploymentState(
        roster: <UnitType, int>{
          UnitType.infantry: 2,
          UnitType.cavalry: 1,
          UnitType.onager: 1,
        },
        role: BattleRole.defense,
      );
      final yard = BattleField.defenderCastle.courtyard;

      for (final unit in state.deployed) {
        expect(unit.position!.dx, inInclusiveRange(yard.left, yard.right));
        expect(unit.position!.dy, inInclusiveRange(yard.top, yard.bottom));
        expect(
          unit.position!.dx,
          greaterThan(frontWallStone.center.dx),
          reason: 'inside the walls',
        );
      }
    });

    test('every defender starts inside their castle', () {
      final state = DeploymentState(
        roster: placeholderEnemyRoster,
        role: BattleRole.defense,
      );
      final zone = BattleField.defenderZone;

      for (final unit in state.deployed) {
        final at = spotOf(state, unit);
        expect(at.dx, inInclusiveRange(zone.left, zone.right));
        expect(at.dy, inInclusiveRange(zone.top, zone.bottom));
        expect(
          BattleField.canDeploy(BattleRole.defense, at),
          isTrue,
          reason: 'never outside the castle',
        );
      }
    });
  });

  group('the cap at load time', () {
    test('a big army fills 12 slots and the rest become reserve', () {
      final state = DeploymentState(
        roster: <UnitType, int>{
          UnitType.infantry: 5,
          UnitType.archer: 8,
          UnitType.onager: 2,
        },
        role: BattleRole.offense,
      );

      expect(state.slotsUsed, 12);
      expect(state.reserve, hasLength(3));
      expect(state.isFull, isTrue);
      expect(onFieldOfType(state, UnitType.infantry), hasLength(5));
      expect(onFieldOfType(state, UnitType.archer), hasLength(7));
      expect(onFieldOfType(state, UnitType.onager), isEmpty);
    });

    test('a small army is all deployed with nothing in reserve', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 2, UnitType.archer: 1},
        role: BattleRole.offense,
      );

      expect(state.slotsUsed, 3);
      expect(state.reserve, isEmpty);
      expect(state.isFull, isFalse);
      expect(state.hasReserveChoice, isFalse);
    });

    test('an army of exactly 12 has no reserve arranging to do', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 12},
        role: BattleRole.offense,
      );

      expect(state.slotsUsed, 12);
      expect(state.reserve, isEmpty);
      expect(state.hasReserveChoice, isFalse);
    });

    test('more than 12 turns the reserve choice on', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 13},
        role: BattleRole.offense,
      );

      expect(state.hasReserveChoice, isTrue);
    });

    test('an empty roster deploys nothing', () {
      final state = DeploymentState(
        roster: const <UnitType, int>{},
        role: BattleRole.offense,
      );

      expect(state.deployed, isEmpty);
      expect(state.units, isEmpty);
    });
  });

  group('Ladders in the default formation', () {
    test('a Ladder rides with an Infantry', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1},
        role: BattleRole.offense,
      );
      final ladder = state.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );

      expect(ladder.carrierId, isNotNull);
      final carrier = state.unitById(ladder.carrierId!)!;
      expect(carrier.type, UnitType.infantry);
      expect(state.isCarryingLadder(carrier), isTrue);
    });

    test('with no Infantry it rides with an Archer instead', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.archer: 1, UnitType.ladder: 1},
        role: BattleRole.offense,
      );
      final ladder = state.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );

      expect(state.unitById(ladder.carrierId!)!.type, UnitType.archer);
    });

    test('a Ladder with nobody to carry it stays in the tray', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.cavalry: 2, UnitType.ladder: 1},
        role: BattleRole.offense,
      );
      final ladder = state.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );

      expect(ladder.carrierId, isNull);
      expect(ladder.isDeployed, isFalse);
      expect(state.reserve, contains(ladder));
    });

    test('a Ladder has no spot of its own: it goes with its carrier', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 1, UnitType.ladder: 1},
        role: BattleRole.offense,
      );
      final ladder = state.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      final carrier = state.unitById(ladder.carrierId!)!;
      expect(ladder.position, isNull);

      state.place(carrier, const Offset(90, 120));

      expect(ladder.carrierId, carrier.id, reason: 'still riding with it');
      expect(ladder.isDeployed, isTrue);
      expect(spotOf(state, ladder), const Offset(90, 120));
    });

    test('Ladders use no slot, so 12 fighters plus Ladders all fit', () {
      final state = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 12, UnitType.ladder: 2},
        role: BattleRole.offense,
      );

      expect(state.slotsUsed, 12);
      expect(state.deployed, hasLength(14), reason: '12 fighters + 2 Ladders');
      expect(state.reserve, isEmpty);
    });
  });

  group('nothing has moved yet', () {
    test('a freshly loaded formation counts as untouched', () {
      final state = DeploymentState(
        roster: placeholderEnemyRoster,
        role: BattleRole.offense,
      );

      expect(state.hasMovedFromDefault, isFalse);
    });
  });
}
