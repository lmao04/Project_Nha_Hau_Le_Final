import 'dart:ui';

import '../army/army_group.dart';
import '../army/roster_unit.dart';
import '../army/unit_type.dart';

int nextFieldUnitId() => nextUnitId();

class FieldUnit {
  FieldUnit({
    required this.id,
    required this.type,
    this.healthPercent = ArmyGroup.fullHealthPercent,
  });

  final int id;

  final UnitType type;

  final int healthPercent;

  Offset? position;

  int? carrierId;

  Offset? defaultPosition;

  int? defaultCarrierId;

  bool get isDeployed =>
      type == UnitType.ladder ? carrierId != null : position != null;

  bool get wasDeployedByDefault => type == UnitType.ladder
      ? defaultCarrierId != null
      : defaultPosition != null;

  bool get hasMovedFromDefault {
    if (isDeployed != wasDeployedByDefault) {
      return true;
    }
    if (type == UnitType.ladder) {
      return carrierId != defaultCarrierId;
    }
    return position != defaultPosition;
  }

  @override
  String toString() =>
      'FieldUnit($id, ${type.displayName}, '
      '${isDeployed ? 'on the field' : 'in the tray'})';
}
