import 'army_group.dart';
import 'roster_unit.dart';
import 'unit_type.dart';

class ArmyRoster {
  ArmyRoster();

  ArmyRoster.fresh(Map<UnitType, int> units) {
    addAll(units);
  }

  final List<RosterUnit> _units = <RosterUnit>[];

  List<RosterUnit> get units => List<RosterUnit>.unmodifiable(_units);

  List<ArmyGroup> get groups {
    final grouped = <ArmyGroup>[];
    for (final unit in _units) {
      final at = grouped.indexWhere(
        (group) => group.matches(unit.type, unit.healthPercent),
      );
      if (at >= 0) {
        grouped[at] = grouped[at].withQuantity(grouped[at].quantity + 1);
      } else {
        grouped.add(
          ArmyGroup(
            unit: unit.type,
            quantity: 1,
            healthPercent: unit.healthPercent,
          ),
        );
      }
    }
    return List<ArmyGroup>.unmodifiable(grouped);
  }

  bool get isEmpty => _units.isEmpty;

  bool get isNotEmpty => _units.isNotEmpty;

  int get totalUnits => _units.length;

  int get totalTroops =>
      _units.where((one) => one.type != UnitType.ladder).length;

  int countOf(UnitType unit) => _units.where((one) => one.type == unit).length;

  Map<UnitType, int> get asRoster => <UnitType, int>{
    for (final type in UnitType.values)
      if (countOf(type) > 0) type: countOf(type),
  };

  void add(
    UnitType unit,
    int quantity, {
    int healthPercent = ArmyGroup.fullHealthPercent,
  }) {
    if (quantity <= 0) {
      return;
    }
    for (var i = 0; i < quantity; i++) {
      _units.add(RosterUnit(type: unit, healthPercent: healthPercent));
    }
    _sort();
  }

  void addUnits(Iterable<RosterUnit> units) {
    _units.addAll(units);
    _sort();
  }

  void addAll(Map<UnitType, int> units) {
    for (final entry in units.entries) {
      add(entry.key, entry.value);
    }
  }

  List<ArmyGroup> takeAll(UnitType unit) {
    final taken = ArmyRoster()..addUnits(takeAllUnits(unit));
    return taken.groups;
  }

  List<RosterUnit> takeAllUnits(UnitType unit) {
    final taken = _units.where((one) => one.type == unit).toList();
    _units.removeWhere((one) => one.type == unit);
    return taken;
  }

  void replaceWith(Iterable<ArmyGroup> groups) {
    _units.clear();
    for (final group in groups) {
      add(group.unit, group.quantity, healthPercent: group.healthPercent);
    }
  }

  void replaceWithUnits(Iterable<RosterUnit> units) {
    _units.clear();
    addUnits(units);
  }

  void applyBattleResult({
    required Map<int, int> healthLeft,
    required Set<int> lost,
  }) {
    _units.removeWhere((one) => lost.contains(one.id));
    for (final one in _units) {
      final left = healthLeft[one.id];
      if (left != null) {
        one.healthPercent = left;
      }
    }
    _sort();
  }

  int healEveryUnit() {
    var healed = 0;
    for (final unit in _units) {
      if (!unit.isFullHealth) {
        unit.healthPercent = ArmyGroup.fullHealthPercent;
        healed++;
      }
    }
    if (healed > 0) {
      _sort();
    }
    return healed;
  }

  void _sort() {
    _units.sort((a, b) {
      final byUnit = a.type.index.compareTo(b.type.index);
      if (byUnit != 0) {
        return byUnit;
      }
      final byHealth = b.healthPercent.compareTo(a.healthPercent);
      return byHealth != 0 ? byHealth : a.id.compareTo(b.id);
    });
  }

  @override
  String toString() => 'ArmyRoster($_units)';
}
