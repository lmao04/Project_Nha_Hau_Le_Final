import '../text/game_strings.dart';

enum UnitType {
  infantry,
  archer,
  cavalry,
  ladder,
  onager;

  String get displayName => switch (this) {
    UnitType.infantry => GameStrings.unitInfantry.text,
    UnitType.archer => GameStrings.unitArcher.text,
    UnitType.cavalry => GameStrings.unitCavalry.text,
    UnitType.ladder => GameStrings.unitLadder.text,
    UnitType.onager => GameStrings.unitOnager.text,
  };

  String get ladderNote => switch (this) {
    UnitType.infantry || UnitType.archer => GameStrings.canCarryALadder.text,
    UnitType.cavalry => GameStrings.cannotCarryALadder.text,
    UnitType.ladder || UnitType.onager => GameStrings.doesNotCarryLadders.text,
  };

  String get roleNote => switch (this) {
    UnitType.infantry => GameStrings.roleFrontLine.text,
    UnitType.archer => GameStrings.roleFightsAtRange.text,
    UnitType.cavalry => GameStrings.roleFastOnHorseback.text,
    UnitType.ladder => GameStrings.roleSiegeGear.text,
    UnitType.onager => GameStrings.roleSiegeCatapult.text,
  };

  bool get canCarryLadder => this == infantry || this == archer;
}
