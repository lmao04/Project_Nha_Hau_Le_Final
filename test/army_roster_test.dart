import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/army_roster.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/state/game_state.dart';

void main() {
  group('a new army', () {
    test('starts empty', () {
      final state = GameState();

      expect(state.army, isEmpty);
      expect(state.hasArmy, isFalse);
      for (final unit in UnitType.values) {
        expect(state.countOf(unit), 0);
      }
    });
  });

  group('buyUnits', () {
    test('spends the gold and adds the units', () {
      final state = GameState()..addGold(5000);

      final bought = state.buyUnits(<UnitType, int>{
        UnitType.infantry: 3,
        UnitType.onager: 1,
      });

      expect(bought, isTrue);
      expect(state.gold, 5000 - (3 * 1000 + 2000));
      expect(state.countOf(UnitType.infantry), 3);
      expect(state.countOf(UnitType.onager), 1);
      expect(state.hasArmy, isTrue);
    });

    test('new units join at full health', () {
      final state = GameState()..addGold(2000);

      state.buyUnits(<UnitType, int>{UnitType.infantry: 2});

      expect(state.army, hasLength(1));
      expect(state.army.single.healthPercent, ArmyGroup.fullHealthPercent);
      expect(state.army.single.quantity, 2);
    });

    test('buying the same unit again adds to the group', () {
      final state = GameState()..addGold(4000);

      state.buyUnits(<UnitType, int>{UnitType.infantry: 1});
      state.buyUnits(<UnitType, int>{UnitType.infantry: 2});

      expect(state.army, hasLength(1), reason: 'same type, same health');
      expect(state.countOf(UnitType.infantry), 3);
    });

    test('too dear a basket changes nothing at all', () {
      final state = GameState()..addGold(1000);

      final bought = state.buyUnits(<UnitType, int>{UnitType.onager: 1});

      expect(bought, isFalse);
      expect(state.gold, 1000, reason: 'no gold may be taken');
      expect(state.army, isEmpty, reason: 'and no unit handed over');
    });

    test('spending every last coin is allowed', () {
      final state = GameState()..addGold(600);

      expect(state.buyUnits(<UnitType, int>{UnitType.ladder: 1}), isTrue);
      expect(state.gold, 0);
    });

    test('an empty basket does nothing', () {
      final state = GameState()..addGold(1000);

      expect(state.buyUnits(<UnitType, int>{}), isFalse);
      expect(state.gold, 1000);
    });

    test('buying tells listeners so the screens redraw', () {
      final state = GameState()..addGold(1000);
      var notifications = 0;
      state.addListener(() => notifications++);

      state.buyUnits(<UnitType, int>{UnitType.infantry: 1});

      expect(notifications, 1);
    });

    test('the army list cannot be changed from outside', () {
      final state = GameState()..addGold(1000);
      state.buyUnits(<UnitType, int>{UnitType.infantry: 1});

      expect(
        () =>
            state.army.add(const ArmyGroup(unit: UnitType.archer, quantity: 1)),
        throwsUnsupportedError,
      );
    });
  });

  group('the army lasts', () {
    test('it survives an End Turn', () {
      final state = GameState()..addGold(3000);
      state.buyUnits(<UnitType, int>{UnitType.cavalry: 1});

      state.advanceToNextDay();
      state.advanceToNextDay();

      expect(state.day, 3);
      expect(state.countOf(UnitType.cavalry), 1);
      expect(state.hasArmy, isTrue);
    });

    test('gold left over survives too', () {
      final state = GameState()..addGold(3000);
      state.buyUnits(<UnitType, int>{UnitType.cavalry: 1});

      state.advanceToNextDay();

      expect(state.gold, 3000 - 1600);
    });
  });

  group('grouping by health', () {
    test('same type at the same health is one line', () {
      const first = ArmyGroup(unit: UnitType.infantry, quantity: 1);
      expect(first.matches(UnitType.infantry, 100), isTrue);
    });

    test('same type at different health is a different line', () {
      const hurt = ArmyGroup(
        unit: UnitType.infantry,
        quantity: 1,
        healthPercent: 50,
      );

      expect(hurt.matches(UnitType.infantry, 100), isFalse);
      expect(hurt.matches(UnitType.infantry, 50), isTrue);
      expect(hurt.matches(UnitType.archer, 50), isFalse);
    });

    test('withQuantity keeps the type and the health', () {
      const hurt = ArmyGroup(
        unit: UnitType.archer,
        quantity: 1,
        healthPercent: 40,
      );

      final more = hurt.withQuantity(5);

      expect(more.quantity, 5);
      expect(more.unit, UnitType.archer);
      expect(more.healthPercent, 40);
    });

    test('countOf adds up every group of that unit', () {
      final state = GameState()..addGold(5000);
      state.buyUnits(<UnitType, int>{UnitType.infantry: 2});

      expect(state.countOf(UnitType.infantry), 2);
      expect(state.countOf(UnitType.archer), 0);
    });
  });

  group('troops and units are two different counts', () {
    test('totalUnits counts Ladders, totalTroops does not', () {
      final state = GameState()..addGold(1000000);
      state.buyUnits(<UnitType, int>{
        UnitType.infantry: 3,
        UnitType.archer: 2,
        UnitType.ladder: 4,
      });

      expect(state.totalUnits, 9);
      expect(state.totalTroops, 5);
    });

    test('the two agree when there are no Ladders', () {
      final state = GameState()..addGold(1000000);
      state.buyUnits(<UnitType, int>{
        UnitType.infantry: 3,
        UnitType.cavalry: 1,
      });

      expect(state.totalTroops, state.totalUnits);
      expect(state.totalTroops, 4);
    });

    test('an army of nothing but Ladders has no troops at all', () {
      final state = GameState()..addGold(1000000);
      state.buyUnits(<UnitType, int>{UnitType.ladder: 3});

      expect(state.totalUnits, 3);
      expect(state.totalTroops, 0);
    });

    test('an empty army is 0 both ways', () {
      final state = GameState();

      expect(state.totalUnits, 0);
      expect(state.totalTroops, 0);
    });

    test('hurt units still count: health does not change either number', () {
      final roster = ArmyRoster()
        ..add(UnitType.infantry, 2)
        ..add(UnitType.infantry, 1, healthPercent: 40)
        ..add(UnitType.ladder, 1);

      expect(roster.totalUnits, 4);
      expect(roster.totalTroops, 3);
    });
  });
}
