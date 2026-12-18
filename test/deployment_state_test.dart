import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

DeploymentState attacker(Map<UnitType, int> roster) =>
    DeploymentState(roster: roster, role: BattleRole.offense);

FieldUnit firstOf(DeploymentState state, UnitType type) =>
    state.units.firstWhere((unit) => unit.type == type);

void main() {
  group('moving a unit about', () {
    test('it goes exactly where it is put inside its own zone', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);

      expect(state.place(unit, const Offset(120, 200)), isTrue);
      expect(unit.position, const Offset(120, 200));
    });

    test('a drop on neutral ground is pulled back to the zone edge', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);

      state.place(unit, const Offset(700, 200));

      expect(
        unit.position!.dx,
        BattleField.attackerZone.right,
        reason: 'never out of its own zone',
      );
      expect(BattleField.isNeutral(unit.position!), isFalse);
      expect(state.canDeployAt(unit.position!), isTrue);
    });

    test('a drop inside the enemy castle is pulled back too', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);

      state.place(unit, BattleField.defenderCastle.courtyard.center);

      expect(unit.position!.dx, BattleField.attackerZone.right);
      expect(
        BattleField.defenderCastle.holds(unit.position!),
        isFalse,
        reason: 'never inside the enemy castle',
      );
    });

    test('a drop off any edge is pulled back inside', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);
      final zone = BattleField.attackerZone;

      state.place(unit, const Offset(-500, -500));
      expect(unit.position, Offset(zone.left, zone.top));

      state.place(unit, const Offset(9999, 9999));
      expect(unit.position, Offset(zone.right, zone.bottom));
    });

    test('a placed unit can be moved again', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);

      state.place(unit, const Offset(100, 100));
      state.place(unit, const Offset(200, 250));

      expect(unit.position, const Offset(200, 250));
    });

    test('moving tells listeners so the field redraws', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      var notifications = 0;
      state.addListener(() => notifications++);

      state.place(firstOf(state, UnitType.infantry), const Offset(90, 90));

      expect(notifications, 1);
    });
  });

  group('picking a unit to move', () {
    test('tapping a unit picks it, and tapping it again lets it go', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);

      expect(state.select(unit), isTrue);
      expect(state.selectedUnit, unit);
      expect(state.isSelected(unit), isTrue);

      state.select(unit);
      expect(state.selectedUnit, isNull);
    });

    test('picking another unit switches to it', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 2});
      final first = state.deployed.first;
      final second = state.deployed.last;

      state.select(first);
      state.select(second);

      expect(state.selectedUnit, second);
      expect(state.isSelected(first), isFalse);
    });

    test('a unit waiting in the tray cannot be picked', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);
      state.sendToReserve(unit);

      expect(state.select(unit), isFalse);
      expect(state.selectedUnit, isNull);
    });

    test('a Ladder cannot be picked: its card is how it is handed about', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);

      expect(ladder.isDeployed, isTrue, reason: 'it is out, on its carrier');
      expect(state.select(ladder), isFalse);
    });

    test('the second tap moves the picked unit and lets go of it', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);
      state.select(unit);

      expect(state.placeSelectedAt(const Offset(150, 220)), isTrue);

      expect(unit.position, const Offset(150, 220));
      expect(state.selectedUnit, isNull, reason: 'put down, so let go');
    });

    test('a tap on the ground with nobody picked changes nothing', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);
      final before = unit.position;

      expect(state.placeSelectedAt(const Offset(150, 220)), isFalse);

      expect(unit.position, before);
    });

    test('the second tap is pulled back into its own zone as well', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);
      state.select(unit);

      state.placeSelectedAt(const Offset(900, 200));

      expect(unit.position!.dx, BattleField.attackerZone.right);
      expect(state.canDeployAt(unit.position!), isTrue);
    });

    test('a picked unit sent back to the tray is let go of', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);
      state.select(unit);

      state.sendToReserve(unit);

      expect(state.selectedUnit, isNull);
    });

    test('the Default button lets go too, since everyone moves', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 2});
      state.select(state.deployed.first);

      state.resetToDefault();

      expect(state.selectedUnit, isNull);
    });

    test('picking and letting go each ask for a redraw', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);
      var redraws = 0;
      state.addListener(() => redraws++);

      state.select(unit);
      state.clearSelection();
      state.clearSelection();

      expect(redraws, 2);
    });
  });

  group('taking a unit off the field', () {
    test('it goes back to the tray', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 2});
      final unit = firstOf(state, UnitType.infantry);

      state.sendToReserve(unit);

      expect(unit.isDeployed, isFalse);
      expect(state.reserve, contains(unit));
      expect(state.slotsUsed, 1);
    });

    test('a carried Ladder comes off with its carrier', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 1,
        UnitType.ladder: 1,
      });
      final carrier = firstOf(state, UnitType.infantry);
      final ladder = firstOf(state, UnitType.ladder);
      expect(ladder.carrierId, carrier.id);

      state.sendToReserve(carrier);

      expect(
        ladder.carrierId,
        isNull,
        reason: 'a Ladder cannot stay out on its own',
      );
      expect(ladder.isDeployed, isFalse);
    });

    test('a unit sent back can be deployed again', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 1});
      final unit = firstOf(state, UnitType.infantry);
      state.sendToReserve(unit);

      expect(state.place(unit, const Offset(200, 150)), isTrue);
      expect(unit.isDeployed, isTrue);
    });
  });

  group('the 12 unit cap', () {
    test('a 13th unit swaps out the one deployed last', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 13});
      expect(state.slotsUsed, 12);
      final waiting = state.reserve.single;
      final lastOut = state.deployed.last;

      expect(state.place(waiting, const Offset(150, 150)), isTrue);

      expect(state.slotsUsed, 12, reason: 'still capped at 12');
      expect(waiting.isDeployed, isTrue);
      expect(
        lastOut.isDeployed,
        isFalse,
        reason: 'the 12th went back to reserve',
      );
      expect(state.reserve.single, lastOut);
    });

    test('swapping back and forth never breaks the count', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 15});

      for (var round = 0; round < 6; round++) {
        final waiting = state.reserve.first;
        state.place(waiting, const Offset(200, 200));
        expect(state.slotsUsed, 12);
        expect(state.units, hasLength(15), reason: 'nothing is ever lost');
      }
    });

    test('the player may leave fewer than 12 out', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 13});

      for (final unit in state.deployed.toList()) {
        state.sendToReserve(unit);
      }

      expect(state.slotsUsed, 0);
      expect(state.reserve, hasLength(13));
    });

    test('moving an already placed unit on a full field swaps nothing', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 13});
      final alreadyOut = state.deployed.first;
      final reserveBefore = state.reserve.length;

      state.place(alreadyOut, const Offset(100, 100));

      expect(state.slotsUsed, 12);
      expect(state.reserve, hasLength(reserveBefore));
      expect(alreadyOut.isDeployed, isTrue);
    });
  });

  group('the Ladder rule', () {
    test('a Ladder cannot be dropped on bare ground', () {
      final state = attacker(<UnitType, int>{
        UnitType.cavalry: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);

      expect(state.place(ladder, const Offset(200, 200)), isFalse);
      expect(ladder.isDeployed, isFalse);
    });

    test('it attaches to a placed Infantry', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final carrier = firstOf(state, UnitType.infantry);
      state.sendToReserve(ladder);

      expect(state.attachLadder(ladder, carrier), isTrue);
      expect(ladder.carrierId, carrier.id);
      expect(state.isCarryingLadder(carrier), isTrue);
    });

    test('it attaches to a placed Archer', () {
      final state = attacker(<UnitType, int>{
        UnitType.archer: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final carrier = firstOf(state, UnitType.archer);

      expect(state.canCarryLadder(carrier), isTrue);
      expect(state.attachLadder(ladder, carrier), isTrue);
    });

    test('it never attaches to Cavalry', () {
      final state = attacker(<UnitType, int>{
        UnitType.cavalry: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final cavalry = firstOf(state, UnitType.cavalry);

      expect(state.canCarryLadder(cavalry), isFalse);
      expect(state.attachLadder(ladder, cavalry), isFalse);
      expect(ladder.isDeployed, isFalse);
    });

    test('it never attaches to an Onager', () {
      final state = attacker(<UnitType, int>{
        UnitType.onager: 1,
        UnitType.ladder: 1,
      });

      expect(
        state.attachLadder(
          firstOf(state, UnitType.ladder),
          firstOf(state, UnitType.onager),
        ),
        isFalse,
      );
    });

    test('it never attaches to a unit still in the tray', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 1,
        UnitType.ladder: 1,
      });
      final carrier = firstOf(state, UnitType.infantry);
      final ladder = firstOf(state, UnitType.ladder);
      state.sendToReserve(carrier);

      expect(state.canCarryLadder(carrier), isFalse);
      expect(state.attachLadder(ladder, carrier), isFalse);
    });

    test('one carrier can take more than one Ladder', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 1,
        UnitType.ladder: 2,
      });
      final carrier = firstOf(state, UnitType.infantry);
      final spare = state.units.lastWhere(
        (unit) => unit.type == UnitType.ladder,
      );

      state.attachLadder(spare, carrier);

      expect(state.laddersCarriedBy(carrier), hasLength(2));
    });

    test('a Ladder can be moved from one carrier to another', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 2,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final other = state.deployed.firstWhere(
        (unit) => unit.type == UnitType.infantry && unit.id != ladder.carrierId,
      );

      state.attachLadder(ladder, other);

      expect(ladder.carrierId, other.id);
      expect(state.laddersCarriedBy(other), hasLength(1));
    });

    test('a carrier moved about keeps its Ladder', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final carrier = firstOf(state, UnitType.infantry);

      state.place(carrier, const Offset(80, 260));

      expect(ladder.carrierId, carrier.id);
      expect(ladder.isDeployed, isTrue);
      expect(ladder.position, isNull, reason: 'it has no spot of its own');
    });
  });

  group('letting a Ladder go over a unit', () {
    test('it goes to the Infantry it was let go on', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final carrier = firstOf(state, UnitType.infantry);
      state.sendToReserve(ladder);

      final near = carrier.position! + const Offset(8, -6);

      expect(state.carrierNear(near), carrier);
      expect(state.attachLadderNear(ladder, near), isTrue);
      expect(ladder.carrierId, carrier.id);
    });

    test('bare ground, Cavalry and Onagers refuse it, changing nothing', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 1,
        UnitType.cavalry: 1,
        UnitType.onager: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      state.sendToReserve(ladder);
      state.place(firstOf(state, UnitType.infantry), const Offset(60, 80));
      final cavalry = firstOf(state, UnitType.cavalry);
      final onager = firstOf(state, UnitType.onager);
      state.place(cavalry, const Offset(230, 200));
      state.place(onager, const Offset(150, 260));

      for (final spot in <Offset>[
        const Offset(160, 150),
        cavalry.position!,
        onager.position!,
      ]) {
        expect(state.carrierNear(spot), isNull, reason: '$spot');
        expect(state.attachLadderNear(ladder, spot), isFalse);
        expect(ladder.isDeployed, isFalse, reason: 'still in the tray');
      }
    });

    test('it has to land close to the unit', () {
      final state = attacker(<UnitType, int>{
        UnitType.archer: 1,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final archer = firstOf(state, UnitType.archer);
      state.sendToReserve(ladder);
      final at = archer.position!;
      const reach = DeploymentState.ladderDropReach;

      expect(state.carrierNear(at + const Offset(reach - 1, 0)), archer);
      expect(state.carrierNear(at + const Offset(reach + 1, 0)), isNull);
    });

    test('with two close by, the nearer one takes it', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 2,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      state.sendToReserve(ladder);
      final infantry = state.deployed
          .where((unit) => unit.type == UnitType.infantry)
          .toList();
      state.place(infantry.first, const Offset(100, 150));
      state.place(infantry.last, const Offset(130, 150));

      state.attachLadderNear(ladder, const Offset(122, 150));

      expect(ladder.carrierId, infantry.last.id);
    });

    test('a deployed Ladder moves across to the unit it is let go on', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 2,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final other = state.deployed.firstWhere(
        (unit) => unit.type == UnitType.infantry && unit.id != ladder.carrierId,
      );

      expect(state.attachLadderNear(ladder, other.position!), isTrue);
      expect(ladder.carrierId, other.id);
    });
  });

  group('the Onager rule', () {
    test('an Onager is placed on its own, attached to nothing', () {
      final state = attacker(<UnitType, int>{UnitType.onager: 1});
      final onager = firstOf(state, UnitType.onager);

      expect(state.place(onager, const Offset(140, 180)), isTrue);
      expect(onager.position, const Offset(140, 180));
      expect(onager.carrierId, isNull);
    });

    test('an Onager alone on the field is still deployed', () {
      final state = attacker(<UnitType, int>{UnitType.onager: 2});

      expect(state.deployed, hasLength(2));
      expect(state.slotsUsed, 2);
    });
  });

  group('the Default button', () {
    test('it stays hidden until something is moved', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 2,
        UnitType.archer: 2,
      });

      expect(state.hasMovedFromDefault, isFalse);
    });

    test('moving a unit makes it appear', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 2});

      state.place(firstOf(state, UnitType.infantry), const Offset(60, 60));

      expect(state.hasMovedFromDefault, isTrue);
    });

    test('taking a unit off the field makes it appear', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 2});

      state.sendToReserve(firstOf(state, UnitType.infantry));

      expect(state.hasMovedFromDefault, isTrue);
    });

    test('moving a Ladder to another carrier makes it appear', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 2,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final other = state.deployed.firstWhere(
        (unit) => unit.type == UnitType.infantry && unit.id != ladder.carrierId,
      );

      state.attachLadder(ladder, other);

      expect(state.hasMovedFromDefault, isTrue);
    });

    test('putting a unit back by hand hides it again', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 2});
      final unit = firstOf(state, UnitType.infantry);
      final home = unit.position;

      state.place(unit, const Offset(60, 60));
      expect(state.hasMovedFromDefault, isTrue);

      state.place(unit, home!);

      expect(state.hasMovedFromDefault, isFalse);
    });
  });

  group('resetToDefault', () {
    test('it puts every moved unit back and hides the button', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 3,
        UnitType.archer: 2,
        UnitType.onager: 1,
      });
      final before = <int, Offset?>{
        for (final unit in state.units) unit.id: unit.position,
      };

      for (final unit in state.deployed.toList()) {
        state.place(unit, const Offset(70, 70));
      }
      state.sendToReserve(state.deployed.first);
      expect(state.hasMovedFromDefault, isTrue);

      state.resetToDefault();

      expect(state.hasMovedFromDefault, isFalse);
      for (final unit in state.units) {
        expect(
          unit.position,
          before[unit.id],
          reason: '${unit.type.displayName} should be home again',
        );
      }
    });

    test('it brings units back out of the reserve', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 3});
      for (final unit in state.deployed.toList()) {
        state.sendToReserve(unit);
      }
      expect(state.deployed, isEmpty);

      state.resetToDefault();

      expect(state.deployed, hasLength(3));
      expect(state.reserve, isEmpty);
    });

    test('it puts Ladders back on their original carriers', () {
      final state = attacker(<UnitType, int>{
        UnitType.infantry: 2,
        UnitType.ladder: 1,
      });
      final ladder = firstOf(state, UnitType.ladder);
      final original = ladder.carrierId;
      final other = state.deployed.firstWhere(
        (unit) => unit.type == UnitType.infantry && unit.id != original,
      );
      state.attachLadder(ladder, other);

      state.resetToDefault();

      expect(ladder.carrierId, original);
    });

    test('it keeps the cap after a big shuffle', () {
      final state = attacker(<UnitType, int>{UnitType.infantry: 15});
      for (var round = 0; round < 4; round++) {
        state.place(state.reserve.first, const Offset(180, 180));
      }

      state.resetToDefault();

      expect(state.slotsUsed, 12);
      expect(state.reserve, hasLength(3));
      expect(state.hasMovedFromDefault, isFalse);
    });
  });
}
