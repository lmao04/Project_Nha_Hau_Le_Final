import 'dart:ui';

import '../army/unit_type.dart';

class AttackShot {
  const AttackShot({required this.by, required this.from, required this.to});

  final UnitType by;

  final Offset from;

  final Offset to;

  @override
  String toString() => 'AttackShot(${by.displayName}, $from -> $to)';
}
