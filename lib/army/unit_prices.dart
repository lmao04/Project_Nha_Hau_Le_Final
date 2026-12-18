import 'unit_type.dart';

const Map<UnitType, int> unitPrices = <UnitType, int>{
  UnitType.infantry: 1000,
  UnitType.archer: 1000,
  UnitType.cavalry: 1600,
  UnitType.ladder: 600,
  UnitType.onager: 2000,
};

int priceOf(UnitType unit) {
  final price = unitPrices[unit];
  assert(price != null, 'No price set for $unit in unitPrices.');
  return price ?? 0;
}

int totalPriceOf(Map<UnitType, int> units) {
  var total = 0;
  for (final entry in units.entries) {
    total += priceOf(entry.key) * entry.value;
  }
  return total;
}

bool canAfford(UnitType unit, int gold) => gold >= priceOf(unit);

class UnitDamageMultipliers {
  const UnitDamageMultipliers({
    required this.against,
    required this.dealt,
    required this.taken,
  });

  final UnitType against;

  final double dealt;

  final double taken;
}

const Map<UnitType, UnitDamageMultipliers> unitDamageMultipliers =
    <UnitType, UnitDamageMultipliers>{
      UnitType.infantry: UnitDamageMultipliers(
        against: UnitType.cavalry,
        dealt: 1.35,
        taken: 0.75,
      ),
      UnitType.cavalry: UnitDamageMultipliers(
        against: UnitType.archer,
        dealt: 1.5,
        taken: 0.68,
      ),
      UnitType.archer: UnitDamageMultipliers(
        against: UnitType.infantry,
        dealt: 1.5,
        taken: 0.75,
      ),
    };

const double sameTypeDamageMultiplier = 1.0;

UnitDamageMultipliers? damageMultipliersFor(UnitType unit) =>
    unitDamageMultipliers[unit];

UnitType? counterTo(UnitType unit) {
  for (final entry in unitDamageMultipliers.entries) {
    if (entry.value.against == unit) {
      return entry.key;
    }
  }
  return null;
}
