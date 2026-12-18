import 'unit_type.dart';

class ArmyGroup {
  const ArmyGroup({
    required this.unit,
    required this.quantity,
    this.healthPercent = fullHealthPercent,
  });

  static const int fullHealthPercent = 100;

  final UnitType unit;

  final int quantity;

  final int healthPercent;

  ArmyGroup withQuantity(int newQuantity) => ArmyGroup(
    unit: unit,
    quantity: newQuantity,
    healthPercent: healthPercent,
  );

  bool matches(UnitType otherUnit, int otherHealth) =>
      unit == otherUnit && healthPercent == otherHealth;

  @override
  String toString() =>
      'ArmyGroup(${quantity}x ${unit.displayName} at $healthPercent%)';
}
