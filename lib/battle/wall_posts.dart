import 'dart:ui';

import 'battle_field.dart';
import 'castle_design.dart';
import 'castle_parts.dart';

class WallPost {
  const WallPost({required this.wall, required this.spot});

  final CastlePart wall;

  final Offset spot;

  @override
  String toString() => 'WallPost($wall at $spot)';
}

List<Offset> postsAlongWall({
  required CastleParts parts,
  required CastlePart wall,
  required Rect stone,
  required int howMany,
  required double endGap,
}) {
  if (howMany <= 0) {
    return <Offset>[];
  }
  final upright = stone.height >= stone.width;
  final from = (upright ? stone.top : stone.left) + endGap;
  final to = (upright ? stone.bottom : stone.right) - endGap;
  Offset along(double at) =>
      upright ? Offset(stone.center.dx, at) : Offset(at, stone.center.dy);

  if (howMany == 1) {
    return <Offset>[
      ontoTheStone(
        parts: parts,
        wall: wall,
        stone: stone,
        spot: along((from + to) / 2),
      ),
    ];
  }
  final step = (to - from) / (howMany - 1);
  return <Offset>[
    for (var i = 0; i < howMany; i++)
      ontoTheStone(
        parts: parts,
        wall: wall,
        stone: stone,
        spot: along(from + step * i),
      ),
  ];
}

Offset ontoTheStone({
  required CastleParts parts,
  required CastlePart wall,
  required Rect stone,
  required Offset spot,
}) {
  if (parts.partUnder(spot) == wall) {
    return spot;
  }
  final upright = stone.height >= stone.width;
  final reach = upright ? stone.height : stone.width;
  for (var step = BattleField.unitRadius; step <= reach; step += 4) {
    for (final way in <double>[-1, 1]) {
      final tried = upright
          ? Offset(spot.dx, spot.dy + step * way)
          : Offset(spot.dx + step * way, spot.dy);
      if (parts.partUnder(tried) == wall) {
        return tried;
      }
    }
  }
  return spot;
}

List<WallPost> wallPostsForBreach({
  required CastleParts parts,
  required CastlePart breach,
  required Set<CastlePart> abandoned,
  required int capacityPerWall,
  required double nearest,
  required double furthest,
  required double endGap,
  required double spacing,
}) {
  final target = parts.rectOf(breach)?.center;
  if (target == null) {
    return <WallPost>[];
  }

  final sections = <({CastlePart wall, Rect stone, double away})>[
    for (final wall in parts.wallSections)
      if (wall != breach &&
          !parts.isDestroyed(wall) &&
          !abandoned.contains(wall))
        if (parts.rectOf(wall) case final Rect stone)
          (wall: wall, stone: stone, away: distanceToRect(stone, target)),
  ]..sort((a, b) => a.away.compareTo(b.away));

  final posts = <WallPost>[];
  for (final section in sections) {
    posts.addAll(
      _postsOnOneSection(
        parts: parts,
        wall: section.wall,
        stone: section.stone,
        target: target,
        capacity: capacityPerWall,
        nearest: nearest,
        furthest: furthest,
        endGap: endGap,
        spacing: spacing,
      ),
    );
  }
  return posts;
}

List<WallPost> _postsOnOneSection({
  required CastleParts parts,
  required CastlePart wall,
  required Rect stone,
  required Offset target,
  required int capacity,
  required double nearest,
  required double furthest,
  required double endGap,
  required double spacing,
}) {
  final upright = stone.height >= stone.width;
  final from = (upright ? stone.top : stone.left) + endGap;
  final to = (upright ? stone.bottom : stone.right) - endGap;
  if (to < from || spacing <= 0) {
    return <WallPost>[];
  }

  final inTheBand = <Offset>[];
  for (var at = from; at <= to; at += spacing) {
    final spot = ontoTheStone(
      parts: parts,
      wall: wall,
      stone: stone,
      spot: upright ? Offset(stone.center.dx, at) : Offset(at, stone.center.dy),
    );
    if (parts.partUnder(spot) != wall) {
      continue;
    }
    final away = (spot - target).distance;
    if (away >= nearest && away <= furthest) {
      inTheBand.add(spot);
    }
  }
  inTheBand.sort(
    (a, b) => (a - target).distance.compareTo((b - target).distance),
  );

  final kept = <WallPost>[];
  for (final spot in inTheBand) {
    if (kept.length >= capacity) {
      break;
    }
    final tooClose = kept.any((post) => (post.spot - spot).distance < spacing);
    if (!tooClose) {
      kept.add(WallPost(wall: wall, spot: spot));
    }
  }
  return kept;
}
