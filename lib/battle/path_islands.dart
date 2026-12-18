import 'path_grid.dart';

class PathIslands {
  PathIslands(this.grid, {required this.stepsFrom}) {
    _findThem();
  }

  final PathGrid grid;

  final Iterable<int> Function(int cell) stepsFrom;

  late final List<int> _islandOf = List<int>.filled(
    grid.cellsPerLayer * 2,
    nowhere,
  );

  int get islandCount => _islandCount;
  int _islandCount = 0;

  static const int nowhere = -1;

  int islandOf(int cell) => _islandOf[cell];

  bool sameIsland(int oneCell, int otherCell) {
    final island = _islandOf[oneCell];
    return island != nowhere && island == _islandOf[otherCell];
  }

  void _findThem() {
    final cells = grid.cellsPerLayer * 2;
    for (var cell = 0; cell < cells; cell++) {
      if (_islandOf[cell] != nowhere || !grid.isWalkable(cell)) {
        continue;
      }
      _fillFrom(cell, _islandCount);
      _islandCount++;
    }
  }

  void _fillFrom(int seed, int island) {
    final toVisit = <int>[seed];
    _islandOf[seed] = island;
    while (toVisit.isNotEmpty) {
      final cell = toVisit.removeLast();
      for (final next in stepsFrom(cell)) {
        if (_islandOf[next] != nowhere || !grid.isWalkable(next)) {
          continue;
        }
        _islandOf[next] = island;
        toVisit.add(next);
      }
    }
  }
}
