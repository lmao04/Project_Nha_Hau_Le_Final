import 'dart:math';
import 'dart:ui';

import '../army/unit_type.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'castle_design.dart';
import 'castle_parts.dart';
import 'path_config.dart';
import 'wall_route.dart';
import 'wall_rules.dart';

enum PathLayer { ground, wallTop }

class RaisedLadder {
  const RaisedLadder({required this.at, required this.side});

  final Offset at;

  final BattleRole side;
}

class PathGrid {
  PathGrid({
    required this.field,
    required this.parts,
    required this.side,
    required this.canClimb,
    List<RaisedLadder> raisedLadders = const <RaisedLadder>[],
  }) : cols = (field.width / pathCellSize).ceil(),
       rows = (field.height / pathCellSize).ceil() {
    _blockedBars = <Rect>[
      for (final bar in parts.barsAgainst(side))
        bar.inflate(BattleField.unitRadius),
    ];
    _groundWalkable = List<bool>.filled(cols * rows, false);
    _wallTopWalkable = List<bool>.filled(cols * rows, false);
    _groundSpotX = List<double>.filled(cols * rows, 0);
    _groundSpotY = List<double>.filled(cols * rows, 0);
    _markTheGround();
    _markTheWallTops();
    if (canClimb) {
      _addStairways();
      _addLadders(raisedLadders);
    }
  }

  final Rect field;

  final CastleParts parts;

  final BattleRole side;

  final bool canClimb;

  final int cols;
  final int rows;

  late final List<Rect> _blockedBars;
  late final List<bool> _groundWalkable;
  late final List<bool> _wallTopWalkable;

  late final List<double> _groundSpotX;
  late final List<double> _groundSpotY;

  final Map<int, int> _linkUp = <int, int>{};
  final Map<int, int> _linkDown = <int, int>{};

  static bool climbRuleFor(UnitType type) => canClimbWallRule(type);

  int get cellsPerLayer => cols * rows;

  int colAt(Offset point) =>
      ((point.dx - field.left) / pathCellSize).floor().clamp(0, cols - 1);
  int rowAt(Offset point) =>
      ((point.dy - field.top) / pathCellSize).floor().clamp(0, rows - 1);

  int cellAt(PathLayer layer, int col, int row) =>
      (layer == PathLayer.ground ? 0 : cellsPerLayer) + row * cols + col;

  int cellFor(PathLayer layer, Offset point) =>
      cellAt(layer, colAt(point), rowAt(point));

  PathLayer layerOf(int cell) =>
      cell < cellsPerLayer ? PathLayer.ground : PathLayer.wallTop;
  int colOf(int cell) => cell % cellsPerLayer % cols;
  int rowOf(int cell) => cell % cellsPerLayer ~/ cols;

  Offset centreOf(int cell) => Offset(
    field.left + colOf(cell) * pathCellSize + pathCellSize / 2,
    field.top + rowOf(cell) * pathCellSize + pathCellSize / 2,
  );

  Offset spotOf(int cell) => cell < cellsPerLayer
      ? Offset(_groundSpotX[cell], _groundSpotY[cell])
      : centreOf(cell);

  bool isWalkable(int cell) => cell < cellsPerLayer
      ? _groundWalkable[cell]
      : _wallTopWalkable[cell - cellsPerLayer];

  bool isOnWallTop(Offset point) =>
      _wallTopWalkable[rowAt(point) * cols + colAt(point)];

  int? linkFrom(int cell) =>
      cell < cellsPerLayer ? _linkUp[cell] : _linkDown[cell];

  bool get hasLinks => _linkUp.isNotEmpty;

  bool lineIsClear(PathLayer layer, Offset from, Offset to) =>
      layer == PathLayer.ground
      ? _groundLineIsClear(from, to)
      : _wallTopLineIsClear(from, to);

  bool _groundLineIsClear(Offset from, Offset to) {
    for (final bar in _blockedBars) {
      if (rectStrictlyHolds(bar, from)) {
        continue;
      }
      if (entryFractionInto(bar, from, to) != null) {
        return false;
      }
    }
    return true;
  }

  bool _wallTopLineIsClear(Offset from, Offset to) {
    final span = (to - from).distance;
    final steps = max(1, (span / pathWallTopSampleStep).ceil());
    for (var i = 0; i <= steps; i++) {
      final at = Offset.lerp(from, to, i / steps)!;
      if (!_wallTopWalkable[rowAt(at) * cols + colAt(at)]) {
        return false;
      }
    }
    return true;
  }

  void _markTheGround() {
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final middle = _centreOfColRow(col, row);
        final at = row * cols + col;
        _groundSpotX[at] = middle.dx;
        _groundSpotY[at] = middle.dy;
        if (!rectHoldsPoint(field, middle)) {
          continue;
        }
        final spot = _clearSpotIn(middle);
        if (spot == null) {
          continue;
        }
        _groundWalkable[at] = true;
        _groundSpotX[at] = spot.dx;
        _groundSpotY[at] = spot.dy;
      }
    }
  }

  Offset? _clearSpotIn(Offset middle) {
    for (final step in _spotsToTry) {
      final at = middle + step;
      if (!rectHoldsPoint(field, at)) {
        continue;
      }
      var clear = true;
      for (final bar in _blockedBars) {
        if (rectHoldsPoint(bar, at)) {
          clear = false;
          break;
        }
      }
      if (clear) {
        return at;
      }
    }
    return null;
  }

  static final List<Offset> _spotsToTry = <Offset>[
    Offset.zero,
    for (final out in <double>[0.2, 0.4])
      for (final down in <double>[0, -1, 1])
        for (final across in <double>[0, -1, 1])
          if (across != 0 || down != 0)
            Offset(across * out * pathCellSize, down * out * pathCellSize),
  ];

  void _markTheWallTops() {
    final castle = parts.castle;
    for (var ring = 0; ring < castle.rings.length; ring++) {
      for (final wallSide in CastleSide.values) {
        final part = CastlePart.wall(ring: ring, side: wallSide);
        if (parts.isDestroyed(part)) {
          continue;
        }
        final stone = castle.rings[ring].wallOn(wallSide);
        _markCellsIn(stone, _wallTopWalkable);
      }
    }
  }

  void _markCellsIn(Rect area, List<bool> into) {
    final fromCol = colAt(area.topLeft);
    final toCol = colAt(area.bottomRight);
    final fromRow = rowAt(area.topLeft);
    final toRow = rowAt(area.bottomRight);
    for (var row = fromRow; row <= toRow; row++) {
      for (var col = fromCol; col <= toCol; col++) {
        if (rectHoldsPoint(area, _centreOfColRow(col, row))) {
          into[row * cols + col] = true;
        }
      }
    }
  }

  Offset _centreOfColRow(int col, int row) => Offset(
    field.left + col * pathCellSize + pathCellSize / 2,
    field.top + row * pathCellSize + pathCellSize / 2,
  );

  void _addStairways() {
    final castle = parts.castle;
    for (var ring = 0; ring < castle.rings.length; ring++) {
      final loop = WallTopLoop.of(castle.rings[ring]);
      for (final stairway in castle.rings[ring].stairways) {
        _joinLayers(stairway.centre, loop.nearestOn(stairway.centre));
      }
    }
  }

  void _addLadders(List<RaisedLadder> ladders) {
    final castle = parts.castle;
    for (final ladder in ladders) {
      if (ladder.side != side) {
        continue;
      }
      final wall = parts.wallSectionAgainst(ladder.at, pathLadderTouchReach);
      if (wall == null || parts.isDestroyed(wall)) {
        continue;
      }
      final loop = WallTopLoop.of(castle.rings[wall.ring]);
      _joinLayers(ladder.at, loop.nearestOn(ladder.at));
    }
  }

  void _joinLayers(Offset downAt, Offset upAt) {
    final ground = cellFor(PathLayer.ground, downAt);
    final top = cellFor(PathLayer.wallTop, upAt);
    _groundWalkable[ground] = true;
    _wallTopWalkable[top - cellsPerLayer] = true;
    _linkUp[ground] = top;
    _linkDown[top] = ground;
  }
}
