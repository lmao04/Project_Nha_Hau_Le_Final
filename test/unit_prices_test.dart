import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';

void main() {
  group('unit prices', () {
    test('every price matches the design', () {
      expect(priceOf(UnitType.infantry), 1000);
      expect(priceOf(UnitType.archer), 1000);
      expect(priceOf(UnitType.cavalry), 1600);
      expect(priceOf(UnitType.ladder), 600);
      expect(priceOf(UnitType.onager), 2000);
    });

    test('there are five units and every one has a price', () {
      expect(UnitType.values, hasLength(5));
      for (final unit in UnitType.values) {
        expect(
          unitPrices.containsKey(unit),
          isTrue,
          reason: '${unit.displayName} has no price in unitPrices',
        );
        expect(priceOf(unit), greaterThan(0));
      }
    });

    test('the config map is the only list of prices', () {
      for (final entry in unitPrices.entries) {
        expect(priceOf(entry.key), entry.value);
      }
    });
  });

  group('unit damage multipliers', () {
    test('every number matches the design', () {
      final infantry = damageMultipliersFor(UnitType.infantry)!;
      expect(infantry.against, UnitType.cavalry);
      expect(infantry.dealt, 1.35);
      expect(infantry.taken, 0.75);

      final cavalry = damageMultipliersFor(UnitType.cavalry)!;
      expect(cavalry.against, UnitType.archer);
      expect(cavalry.dealt, 1.5);
      expect(cavalry.taken, 0.68);

      final archer = damageMultipliersFor(UnitType.archer)!;
      expect(archer.against, UnitType.infantry);
      expect(archer.dealt, 1.5);
      expect(archer.taken, 0.75);
    });

    test('same type against same type is even', () {
      expect(sameTypeDamageMultiplier, 1.0);
    });

    test('the three troops make a ring, each beating the next', () {
      expect(
        damageMultipliersFor(UnitType.infantry)!.against,
        UnitType.cavalry,
      );
      expect(damageMultipliersFor(UnitType.cavalry)!.against, UnitType.archer);
      expect(damageMultipliersFor(UnitType.archer)!.against, UnitType.infantry);
    });

    test('equipment has no matchup', () {
      expect(damageMultipliersFor(UnitType.ladder), isNull);
      expect(damageMultipliersFor(UnitType.onager), isNull);
    });

    test('a strong matchup always deals more and takes less', () {
      for (final entry in unitDamageMultipliers.entries) {
        expect(entry.value.dealt, greaterThan(1.0), reason: '${entry.key}');
        expect(entry.value.taken, lessThan(1.0), reason: '${entry.key}');
      }
    });
  });

  group('totalPriceOf', () {
    test('an empty basket costs nothing', () {
      expect(totalPriceOf(<UnitType, int>{}), 0);
    });

    test('quantities are multiplied and added up', () {
      expect(
        totalPriceOf(<UnitType, int>{UnitType.infantry: 3, UnitType.onager: 1}),
        3 * 1000 + 2000,
      );
    });

    test('it follows the price config', () {
      for (final unit in UnitType.values) {
        expect(totalPriceOf(<UnitType, int>{unit: 2}), priceOf(unit) * 2);
      }
    });
  });

  group('canAfford', () {
    test('exactly the price is enough', () {
      expect(canAfford(UnitType.ladder, 600), isTrue);
    });

    test('a single gold short is not enough', () {
      expect(canAfford(UnitType.ladder, 599), isFalse);
    });

    test('more than the price is enough', () {
      expect(canAfford(UnitType.onager, 5000), isTrue);
    });

    test('with no gold nothing can be afforded', () {
      for (final unit in UnitType.values) {
        expect(canAfford(unit, 0), isFalse);
      }
    });

    test('1000 gold buys the cheap units but not the dear ones', () {
      expect(canAfford(UnitType.ladder, 1000), isTrue);
      expect(canAfford(UnitType.infantry, 1000), isTrue);
      expect(canAfford(UnitType.archer, 1000), isTrue);
      expect(canAfford(UnitType.cavalry, 1000), isFalse);
      expect(canAfford(UnitType.onager, 1000), isFalse);
    });
  });
}
