import '../army/unit_type.dart';

bool canClimbWallRule(UnitType type) =>
    type == UnitType.infantry || type == UnitType.archer;
