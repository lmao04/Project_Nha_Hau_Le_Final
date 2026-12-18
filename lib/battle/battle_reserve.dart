import 'dart:math';
import 'dart:ui';

import '../army/army_group.dart';
import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'battle_setup.dart';
import 'castle_design.dart';

class ReserveUnit {
  const ReserveUnit({
    required this.id,
    required this.type,
    this.healthPercent = ArmyGroup.fullHealthPercent,
  });

  final int id;

  final UnitType type;

  final int healthPercent;

  @override
  String toString() => 'ReserveUnit($id, ${type.displayName})';
}

UnitType? standOutType(Iterable<UnitType> onField) {
  const triangle = <UnitType>[
    UnitType.infantry,
    UnitType.archer,
    UnitType.cavalry,
  ];

  final counts = <UnitType, int>{for (final type in triangle) type: 0};
  for (final type in onField) {
    if (counts.containsKey(type)) {
      counts[type] = counts[type]! + 1;
    }
  }

  UnitType? leader;
  for (final type in triangle) {
    if (leader == null || counts[type]! > counts[leader]!) {
      leader = type;
    }
  }
  if (leader == null || counts[leader]! == 0) {
    return null;
  }

  for (final type in triangle) {
    if (type == leader) {
      continue;
    }
    if (counts[leader]! - counts[type]! < counterPickLead) {
      return null;
    }
  }
  return leader;
}

UnitType? counterTo(UnitType target) {
  for (final entry in unitDamageMultipliers.entries) {
    if (entry.value.against == target) {
      return entry.key;
    }
  }
  return null;
}

ReserveUnit? pickNextReserve({
  required List<ReserveUnit> waiting,
  required Iterable<UnitType> enemyOnField,
  required bool pickCounters,
  required Random random,
}) {
  if (waiting.isEmpty) {
    return null;
  }

  if (pickCounters) {
    final threat = standOutType(enemyOnField);
    final answer = threat == null ? null : counterTo(threat);
    if (answer != null) {
      final useful = waiting.where((unit) => unit.type == answer).toList();
      if (useful.isNotEmpty) {
        return useful[random.nextInt(useful.length)];
      }
    }
  }

  return waiting[random.nextInt(waiting.length)];
}

const double _elbowRoom = BattleField.unitRadius * 2;

Offset reserveSpawnSpot(
  BattleRole side, {
  required Castle castle,
  required Iterable<Offset> taken,
}) {
  final spots = side == BattleRole.offense
      ? _attackerSpots()
      : _defenderSpots(castle);

  for (final spot in spots) {
    final crowded = taken.any((other) => (other - spot).distance < _elbowRoom);
    if (!crowded) {
      return spot;
    }
  }
  return spots.first;
}

List<Offset> _attackerSpots() {
  final zone = BattleField.attackerZone;
  final x = BattleField.lineThreeX;
  const gap = 20.0;
  final top = zone.top + gap;
  final bottom = zone.bottom - gap;
  const steps = 10;
  return <Offset>[
    for (var i = 0; i <= steps; i++)
      Offset(x, top + (bottom - top) * i / steps),
  ];
}

List<Offset> _defenderSpots(Castle castle) {
  final yard = castle.courtyard;
  const gap = 16.0;
  const columns = 3;
  const rows = 4;
  final fromTheWest = attackerComesFrom == CastleSide.west;
  return <Offset>[
    for (var column = 0; column < columns; column++)
      for (var row = 0; row < rows; row++)
        Offset(
          fromTheWest
              ? yard.right - gap - column * _elbowRoom
              : yard.left + gap + column * _elbowRoom,
          yard.top + gap + (yard.height - 2 * gap) * row / (rows - 1),
        ),
  ];
}
