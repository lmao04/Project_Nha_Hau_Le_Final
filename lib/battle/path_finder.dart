import 'dart:math';
import 'dart:ui';

import '../army/unit_type.dart';
import 'battle_config.dart';
import 'castle_design.dart';
import 'castle_parts.dart';
import 'path_config.dart';
import 'path_grid.dart';
import 'path_islands.dart';

class PathRoute {
  const PathRoute({
    required this.points,
    required this.reachedGoal,
    required this.usesLink,
    this.usesWallTop = false,
  });

  static const PathRoute nowhere = PathRoute(
    points: <Offset>[],
    reachedGoal: true,
    usesLink: false,
  );

  final List<Offset> points;

  final bool reachedGoal;

  final bool usesLink;

  final bool usesWallTop;

  bool get isEmpty => points.isEmpty;

  @override
  String toString() =>
      'PathRoute(${points.length} points, reachedGoal: $reachedGoal, '
      'usesLink: $usesLink)';
}

class PathFinder {
  PathFinder({
    required this.field,
    required this.parts,
    this.raisedLadders = const <RaisedLadder>[],
  });

  final Rect field;

  final CastleParts parts;

  final List<RaisedLadder> raisedLadders;

  final Map<String, PathGrid> _grids = <String, PathGrid>{};

  final Map<String, PathIslands> _islands = <String, PathIslands>{};

  int get gridsBuilt => _grids.length;

  void invalidate() {
    _grids.clear();
    _islands.clear();
  }

  PathGrid gridFor({required UnitType type, required BattleRole side}) {
    final canClimb = PathGrid.climbRuleFor(type);
    final key = '${side.name}-$canClimb';
    return _grids[key] ??= PathGrid(
      field: field,
      parts: parts,
      side: side,
      canClimb: canClimb,
      raisedLadders: raisedLadders,
    );
  }

  PathIslands islandsFor({required UnitType type, required BattleRole side}) {
    final grid = gridFor(type: type, side: side);
    final key = '${side.name}-${PathGrid.climbRuleFor(type)}';
    return _islands[key] ??= PathIslands(
      grid,
      stepsFrom: (cell) => _waysOnFrom(grid, cell).map((step) => step.cell),
    );
  }

  bool canReach({
    required UnitType type,
    required BattleRole side,
    required Offset from,
    required Offset to,
  }) {
    if (!rectHoldsPoint(field, to)) {
      return false;
    }
    final grid = gridFor(type: type, side: side);
    final start = _cellFor(grid, from);
    final goal = _cellFor(grid, to);
    if (start == goal) {
      return true;
    }
    if (!grid.isWalkable(goal)) {
      return false;
    }
    final islands = islandsFor(type: type, side: side);
    if (grid.isWalkable(start)) {
      return islands.sameIsland(start, goal);
    }
    return _waysOnFrom(
      grid,
      start,
    ).any((step) => step.cell == goal || islands.sameIsland(step.cell, goal));
  }

  PathRoute routeFor({
    required UnitType type,
    required BattleRole side,
    required Offset from,
    required Offset to,
  }) {
    final grid = gridFor(type: type, side: side);
    final start = _cellFor(grid, from);
    final goal = _cellFor(grid, to);
    if (start == goal) {
      return PathRoute.nowhere;
    }

    final found = _search(grid, start, goal, to);
    if (found.isEmpty) {
      return PathRoute.nowhere;
    }

    final reachedGoal = found.last == goal && rectHoldsPoint(field, to);
    return PathRoute(
      points: _tidyUp(grid, found, endAt: reachedGoal ? to : null),
      reachedGoal: reachedGoal,
      usesLink: _crossesLayers(grid, found),
      usesWallTop: found.any((cell) => grid.layerOf(cell) == PathLayer.wallTop),
    );
  }

  int _cellFor(PathGrid grid, Offset point) =>
      grid.canClimb && grid.isOnWallTop(point)
      ? grid.cellFor(PathLayer.wallTop, point)
      : grid.cellFor(PathLayer.ground, point);

  List<int> _search(PathGrid grid, int start, int goal, Offset towards) {
    final cells = grid.cellsPerLayer * 2;
    final cameFrom = List<int>.filled(cells, -1);
    final costSoFar = List<double>.filled(cells, double.infinity);
    final settled = List<bool>.filled(cells, false);

    costSoFar[start] = 0;
    final open = PriorityQueue<_Step>();
    open.add(_Step(start, _guessCost(grid, start, goal)));

    final goalLayer = grid.layerOf(goal);
    var nearest = start;
    var nearestAway = (grid.spotOf(start) - towards).distance;
    var nearestOnLayer = -1;
    var nearestOnLayerAway = double.infinity;
    if (grid.layerOf(start) == goalLayer) {
      nearestOnLayer = start;
      nearestOnLayerAway = nearestAway;
    }

    while (open.isNotEmpty) {
      final step = open.removeFirst();
      if (settled[step.cell]) {
        continue;
      }
      settled[step.cell] = true;

      if (step.cell == goal) {
        return _walkBack(cameFrom, start, goal);
      }

      final away = (grid.spotOf(step.cell) - towards).distance;
      if (away < nearestAway) {
        nearest = step.cell;
        nearestAway = away;
      }
      if (grid.layerOf(step.cell) == goalLayer && away < nearestOnLayerAway) {
        nearestOnLayer = step.cell;
        nearestOnLayerAway = away;
      }

      for (final next in _waysOnFrom(grid, step.cell)) {
        final cost = costSoFar[step.cell] + next.cost;
        if (cost >= costSoFar[next.cell]) {
          continue;
        }
        costSoFar[next.cell] = cost;
        cameFrom[next.cell] = step.cell;
        open.add(_Step(next.cell, cost + _guessCost(grid, next.cell, goal)));
      }
    }

    final settleFor = nearestOnLayer == -1 ? nearest : nearestOnLayer;
    return settleFor == start ? <int>[] : _walkBack(cameFrom, start, settleFor);
  }

  List<({int cell, double cost})> _waysOnFrom(PathGrid grid, int cell) {
    final out = <({int cell, double cost})>[];
    final layer = grid.layerOf(cell);
    final col = grid.colOf(cell);
    final row = grid.rowOf(cell);

    bool clear(int atCol, int atRow) =>
        atCol >= 0 &&
        atRow >= 0 &&
        atCol < grid.cols &&
        atRow < grid.rows &&
        grid.isWalkable(grid.cellAt(layer, atCol, atRow));

    for (var downBy = -1; downBy <= 1; downBy++) {
      for (var acrossBy = -1; acrossBy <= 1; acrossBy++) {
        if (acrossBy == 0 && downBy == 0) {
          continue;
        }
        final atCol = col + acrossBy;
        final atRow = row + downBy;
        if (!clear(atCol, atRow)) {
          continue;
        }
        final isDiagonal = acrossBy != 0 && downBy != 0;
        if (isDiagonal &&
            (!clear(col + acrossBy, row) || !clear(col, row + downBy))) {
          continue;
        }
        final next = grid.cellAt(layer, atCol, atRow);
        if (!_isClimbingSpot(grid, cell) &&
            !_isClimbingSpot(grid, next) &&
            !grid.lineIsClear(layer, grid.spotOf(cell), grid.spotOf(next))) {
          continue;
        }
        out.add((
          cell: next,
          cost: isDiagonal ? pathCellSize * sqrt2 : pathCellSize,
        ));
      }
    }

    final link = grid.linkFrom(cell);
    if (link != null && grid.isWalkable(link)) {
      out.add((cell: link, cost: pathCellSize));
    }
    return out;
  }

  bool _isClimbingSpot(PathGrid grid, int cell) => grid.linkFrom(cell) != null;

  double _guessCost(PathGrid grid, int from, int to) {
    final acrossBy = (grid.colOf(from) - grid.colOf(to)).abs();
    final downBy = (grid.rowOf(from) - grid.rowOf(to)).abs();
    final shorter = min(acrossBy, downBy);
    final longer = max(acrossBy, downBy);
    return pathCellSize * ((longer - shorter) + sqrt2 * shorter);
  }

  List<int> _walkBack(List<int> cameFrom, int start, int end) {
    final route = <int>[end];
    var at = end;
    while (at != start) {
      at = cameFrom[at];
      if (at == -1) {
        return <int>[];
      }
      route.add(at);
    }
    return route.reversed.toList();
  }

  bool _crossesLayers(PathGrid grid, List<int> cells) {
    for (var i = 1; i < cells.length; i++) {
      if (grid.layerOf(cells[i]) != grid.layerOf(cells[i - 1])) {
        return true;
      }
    }
    return false;
  }

  List<Offset> _tidyUp(PathGrid grid, List<int> cells, {Offset? endAt}) {
    final kept = <Offset>[];
    var runFrom = 0;
    for (var i = 1; i <= cells.length; i++) {
      final changedLayer =
          i < cells.length &&
          grid.layerOf(cells[i]) != grid.layerOf(cells[i - 1]);
      if (i < cells.length && !changedLayer) {
        continue;
      }
      kept.addAll(
        _tidyUpOneRun(
          grid,
          cells.sublist(runFrom, i),
          grid.layerOf(cells[runFrom]),
        ),
      );
      runFrom = i;
    }

    if (kept.isNotEmpty && kept.first == grid.spotOf(cells.first)) {
      kept.removeAt(0);
    }
    if (endAt != null && kept.isNotEmpty) {
      kept[kept.length - 1] = endAt;
    }
    return kept;
  }

  List<Offset> _tidyUpOneRun(PathGrid grid, List<int> run, PathLayer layer) {
    final points = run.map(grid.spotOf).toList();
    if (points.length <= 2) {
      return points;
    }
    final kept = <Offset>[points.first];
    var at = 0;
    while (at < points.length - 1) {
      var furthest = points.length - 1;
      while (furthest > at + 1 &&
          !grid.lineIsClear(layer, points[at], points[furthest])) {
        furthest--;
      }
      kept.add(points[furthest]);
      at = furthest;
    }
    return kept;
  }
}

class _Step implements Comparable<_Step> {
  const _Step(this.cell, this.promise);

  final int cell;
  final double promise;

  @override
  int compareTo(_Step other) => promise.compareTo(other.promise);
}

class PriorityQueue<T extends Comparable<T>> {
  final List<T> _items = <T>[];

  bool get isNotEmpty => _items.isNotEmpty;
  int get length => _items.length;

  void add(T item) {
    var low = 0;
    var high = _items.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_items[middle].compareTo(item) <= 0) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    _items.insert(low, item);
  }

  T removeFirst() => _items.removeAt(0);
}
