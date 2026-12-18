import 'dart:ui';

import '../army/unit_type.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'battle_setup.dart';
import 'castle_design.dart';
import 'field_unit.dart';

class DefaultFormation {
  const DefaultFormation._();

  static const double _wallEndGap = 18;

  static const double _behindGateGap = 4;

  static const double _lineEndGap = 20;

  static const int _courtyardColumn = 4;

  static void apply(
    List<FieldUnit> units,
    BattleRole role, {
    Castle? castle,
    CastleSide? facing,
  }) {
    for (final unit in units) {
      unit.position = null;
      unit.carrierId = null;
    }

    final chosen = _chooseWithinCap(units);
    if (role == BattleRole.offense) {
      _layOutAttackers(chosen);
    } else {
      _layOutDefenders(
        chosen,
        castle ?? BattleField.defenderCastle,
        facing ?? attackerComesFrom,
      );
    }
    _attachLadders(units, chosen);

    for (final unit in units) {
      unit.defaultPosition = unit.position;
      unit.defaultCarrierId = unit.carrierId;
    }
  }

  static List<FieldUnit> _chooseWithinCap(List<FieldUnit> units) {
    final chosen = <FieldUnit>[];
    var slotsUsed = 0;

    for (final type in UnitType.values) {
      if (type == UnitType.ladder) {
        continue;
      }
      for (final unit in units.where((unit) => unit.type == type)) {
        if (slotsUsed >= deploymentUnitCap) {
          return chosen;
        }
        chosen.add(unit);
        slotsUsed++;
      }
    }
    return chosen;
  }

  static void _layOutAttackers(List<FieldUnit> chosen) {
    _placeAlongLine(
      _ofType(chosen, <UnitType>[UnitType.archer]),
      BattleField.lineOneX,
    );
    _placeAlongLine(
      _ofType(chosen, <UnitType>[UnitType.infantry, UnitType.cavalry]),
      BattleField.lineTwoX,
    );
    _placeAlongLine(
      _ofType(chosen, <UnitType>[UnitType.onager]),
      BattleField.lineThreeX,
    );
  }

  static void _layOutDefenders(
    List<FieldUnit> chosen,
    Castle castle,
    CastleSide facing,
  ) {
    final archers = _ofType(chosen, <UnitType>[UnitType.archer]);
    final onTheWall = archers.take(wallArcherCapacity).toList();
    final behindGate = archers.skip(wallArcherCapacity).toList();

    final frontWall = castle.outerRing.wallOn(facing);
    _spreadDown(
      onTheWall,
      x: frontWall.center.dx,
      top: frontWall.top + _wallEndGap,
      bottom: frontWall.bottom - _wallEndGap,
    );

    final gate = castle.gateFacing(facing);
    final insideGate = facing == CastleSide.west
        ? gate.rect.right + BattleField.unitRadius + _behindGateGap
        : gate.rect.left - BattleField.unitRadius - _behindGateGap;
    _spreadDown(
      behindGate,
      x: insideGate,
      top: gate.rect.top,
      bottom: gate.rect.bottom,
    );

    _fillCourtyard(
      _ofType(chosen, <UnitType>[
        UnitType.infantry,
        UnitType.cavalry,
        UnitType.onager,
      ]),
      castle.courtyard,
    );
  }

  static void _attachLadders(List<FieldUnit> units, List<FieldUnit> chosen) {
    final carriers = chosen.where((unit) => unit.type.canCarryLadder).toList();
    var next = 0;

    for (final ladder in units.where((unit) => unit.type == UnitType.ladder)) {
      if (next >= carriers.length) {
        break;
      }
      ladder.carrierId = carriers[next].id;
      next++;
    }
  }

  static List<FieldUnit> _ofType(List<FieldUnit> units, List<UnitType> types) =>
      units.where((unit) => types.contains(unit.type)).toList();

  static void _placeAlongLine(List<FieldUnit> units, double x) {
    final zone = BattleField.attackerZone;
    _spreadDown(
      units,
      x: x,
      top: zone.top + _lineEndGap,
      bottom: zone.bottom - _lineEndGap,
    );
  }

  static void _spreadDown(
    List<FieldUnit> units, {
    required double x,
    required double top,
    required double bottom,
  }) {
    if (units.isEmpty) {
      return;
    }
    if (units.length == 1) {
      units.first.position = Offset(x, (top + bottom) / 2);
      return;
    }
    final step = (bottom - top) / (units.length - 1);
    for (var i = 0; i < units.length; i++) {
      units[i].position = Offset(x, top + step * i);
    }
  }

  static void _fillCourtyard(List<FieldUnit> units, Rect yard) {
    if (units.isEmpty) {
      return;
    }
    final columns = (units.length / _courtyardColumn).ceil();
    final columnStep = columns <= 1 ? 0.0 : yard.width / (columns - 1);

    for (var i = 0; i < units.length; i++) {
      final column = i ~/ _courtyardColumn;
      final row = i % _courtyardColumn;
      final inThisColumn = (units.length - column * _courtyardColumn).clamp(
        1,
        _courtyardColumn,
      );
      final rowStep = inThisColumn <= 1
          ? 0.0
          : yard.height / (inThisColumn - 1);
      units[i].position = Offset(
        yard.left + columnStep * column,
        inThisColumn <= 1 ? yard.center.dy : yard.top + rowStep * row,
      );
    }
  }
}
