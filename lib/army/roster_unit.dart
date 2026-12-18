import 'army_group.dart';
import 'unit_type.dart';

int _nextUnitId = 1;

int nextUnitId() => _nextUnitId++;

class RosterUnit {
  RosterUnit({
    int? id,
    required this.type,
    this.healthPercent = ArmyGroup.fullHealthPercent,
  }) : id = id ?? nextUnitId();

  final int id;

  final UnitType type;

  int healthPercent;

  bool get isFullHealth => healthPercent >= ArmyGroup.fullHealthPercent;

  @override
  String toString() => 'RosterUnit($id, ${type.displayName}, $healthPercent%)';
}
