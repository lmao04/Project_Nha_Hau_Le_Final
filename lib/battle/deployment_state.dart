import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../army/army_group.dart';
import '../army/roster_unit.dart';
import '../army/unit_type.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'castle_design.dart';
import 'default_formation.dart';
import 'field_unit.dart';

class DeploymentState extends ChangeNotifier {
  DeploymentState({
    required Map<UnitType, int> roster,
    required this.role,
    Castle? castle,
  }) : units = _buildUnits(roster),
       _castle = castle {
    resetToDefault();
  }

  DeploymentState.fromRoster({
    required List<RosterUnit> roster,
    required this.role,
    Castle? castle,
  }) : units = _buildUnitsFromRoster(roster),
       _castle = castle {
    resetToDefault();
  }

  DeploymentState.fromArmy({
    required List<ArmyGroup> army,
    required this.role,
    Castle? castle,
  }) : units = _buildUnitsFromArmy(army),
       _castle = castle {
    resetToDefault();
  }

  final BattleRole role;

  final Castle? _castle;

  Castle get castle => _castle ?? BattleField.defenderCastle;

  final List<FieldUnit> units;

  final List<int> _deployOrder = <int>[];

  Rect get zone => BattleField.zoneFor(role, castle: castle);

  bool canDeployAt(Offset where) =>
      BattleField.canDeploy(role, where, castle: castle);

  List<FieldUnit> get deployed =>
      units.where((unit) => unit.isDeployed).toList();

  List<FieldUnit> get reserve =>
      units.where((unit) => !unit.isDeployed).toList();

  int get slotsUsed =>
      deployed.where((unit) => usesDeploymentSlot(unit.type)).length;

  bool get isFull => slotsUsed >= deploymentUnitCap;

  bool get hasMovedFromDefault => units.any((unit) => unit.hasMovedFromDefault);

  bool get hasReserveChoice =>
      units.where((unit) => usesDeploymentSlot(unit.type)).length >
      deploymentUnitCap;

  FieldUnit? get selectedUnit =>
      _selectedId == null ? null : unitById(_selectedId!);
  int? _selectedId;

  bool isSelected(FieldUnit unit) => _selectedId == unit.id;

  bool select(FieldUnit unit) {
    if (!unit.isDeployed || unit.type == UnitType.ladder) {
      return false;
    }
    _selectedId = _selectedId == unit.id ? null : unit.id;
    notifyListeners();
    return true;
  }

  void clearSelection() {
    if (_selectedId == null) {
      return;
    }
    _selectedId = null;
    notifyListeners();
  }

  bool placeSelectedAt(Offset where) {
    final unit = selectedUnit;
    if (unit == null) {
      return false;
    }
    _selectedId = null;
    return place(unit, where);
  }

  FieldUnit? unitById(int id) {
    for (final unit in units) {
      if (unit.id == id) {
        return unit;
      }
    }
    return null;
  }

  List<FieldUnit> laddersCarriedBy(FieldUnit unit) => units
      .where(
        (other) => other.type == UnitType.ladder && other.carrierId == unit.id,
      )
      .toList();

  bool isCarryingLadder(FieldUnit unit) => laddersCarriedBy(unit).isNotEmpty;

  bool canCarryLadder(FieldUnit carrier) =>
      carrier.isDeployed && carrier.type.canCarryLadder;

  static const double ladderDropReach = BattleField.unitRadius * 2.4;

  FieldUnit? carrierNear(Offset point) {
    FieldUnit? nearest;
    var nearestDistance = double.infinity;
    for (final unit in deployed) {
      final at = unit.position;
      if (at == null || !canCarryLadder(unit)) {
        continue;
      }
      final distance = (at - point).distance;
      if (distance <= ladderDropReach && distance < nearestDistance) {
        nearest = unit;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  bool place(FieldUnit unit, Offset where) {
    if (unit.type == UnitType.ladder) {
      return false;
    }
    if (!unit.isDeployed && isFull) {
      final swapped = _lastDeployedUsingSlot();
      if (swapped == null) {
        return false;
      }
      sendToReserve(swapped, notify: false);
    }

    unit.position = BattleField.clampIntoZone(role, where, castle: castle);
    _deployOrder
      ..remove(unit.id)
      ..add(unit.id);
    notifyListeners();
    return true;
  }

  bool attachLadder(FieldUnit ladder, FieldUnit carrier) {
    if (ladder.type != UnitType.ladder || !canCarryLadder(carrier)) {
      return false;
    }
    ladder.carrierId = carrier.id;
    notifyListeners();
    return true;
  }

  bool attachLadderNear(FieldUnit ladder, Offset point) {
    final carrier = carrierNear(point);
    return carrier != null && attachLadder(ladder, carrier);
  }

  void sendToReserve(FieldUnit unit, {bool notify = true}) {
    if (unit.type == UnitType.ladder) {
      unit.carrierId = null;
    } else {
      unit.position = null;
      for (final ladder in laddersCarriedBy(unit)) {
        ladder.carrierId = null;
      }
    }
    _deployOrder.remove(unit.id);
    if (_selectedId == unit.id) {
      _selectedId = null;
    }
    if (notify) {
      notifyListeners();
    }
  }

  void resetToDefault() {
    _selectedId = null;
    DefaultFormation.apply(units, role, castle: castle);
    _deployOrder
      ..clear()
      ..addAll(units.where((unit) => unit.isDeployed).map((unit) => unit.id));
    notifyListeners();
  }

  FieldUnit? _lastDeployedUsingSlot() {
    for (final id in _deployOrder.reversed) {
      final unit = unitById(id);
      if (unit != null && usesDeploymentSlot(unit.type)) {
        return unit;
      }
    }
    return null;
  }

  static List<FieldUnit> _buildUnits(Map<UnitType, int> roster) {
    final units = <FieldUnit>[];
    for (final type in UnitType.values) {
      final count = roster[type] ?? 0;
      for (var i = 0; i < count; i++) {
        units.add(FieldUnit(id: nextFieldUnitId(), type: type));
      }
    }
    return units;
  }

  static List<FieldUnit> _buildUnitsFromRoster(List<RosterUnit> roster) {
    final units = <FieldUnit>[];
    for (final type in UnitType.values) {
      final ofType = roster.where((one) => one.type == type).toList()
        ..sort((a, b) {
          final byHealth = b.healthPercent.compareTo(a.healthPercent);
          return byHealth != 0 ? byHealth : a.id.compareTo(b.id);
        });
      for (final one in ofType) {
        units.add(
          FieldUnit(id: one.id, type: type, healthPercent: one.healthPercent),
        );
      }
    }
    return units;
  }

  static List<FieldUnit> _buildUnitsFromArmy(List<ArmyGroup> army) {
    final units = <FieldUnit>[];
    for (final type in UnitType.values) {
      final groups = army.where((group) => group.unit == type).toList()
        ..sort((a, b) => b.healthPercent.compareTo(a.healthPercent));
      for (final group in groups) {
        for (var i = 0; i < group.quantity; i++) {
          units.add(
            FieldUnit(
              id: nextFieldUnitId(),
              type: type,
              healthPercent: group.healthPercent,
            ),
          );
        }
      }
    }
    return units;
  }
}
