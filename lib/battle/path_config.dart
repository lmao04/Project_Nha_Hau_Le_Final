import 'battle_field.dart';

const double pathCellSize = 10;

double get pathWallTopSampleStep => pathCellSize / 2;

const double pathLadderTouchReach = BattleField.unitRadius + 1;

const double pathStuckSeconds = 3;

const double pathProgressTolerance = 0.1;
