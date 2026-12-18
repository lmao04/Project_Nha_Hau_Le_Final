import 'dart:ui';

import 'castle_design.dart';
import 'castle_parts.dart';

class SightBar {
  const SightBar({required this.part, required this.stone});

  final CastlePart part;
  final Rect stone;

  @override
  String toString() => 'SightBar($part at $stone)';
}

class LineOfSight {
  LineOfSight(this.parts);

  final CastleParts parts;

  List<SightBar>? _bars;

  final Map<int, _LastLook> _lastLook = <int, _LastLook>{};

  void invalidate() {
    _bars = null;
    _lastLook.clear();
  }

  List<SightBar> get bars => _bars ??= _buildTheBars();

  List<SightBar> _buildTheBars() {
    final built = <SightBar>[];
    for (final wall in parts.wallSections) {
      final stone = parts.rectOf(wall);
      if (stone == null || parts.isDestroyed(wall)) {
        continue;
      }
      final gate = CastlePart.gate(ring: wall.ring, side: wall.side);
      final gateway = parts.rectOf(gate);
      if (gateway == null || !parts.isDestroyed(gate)) {
        built.add(SightBar(part: wall, stone: stone));
        continue;
      }
      for (final piece in CastleParts.splitAround(stone, gateway, wall.side)) {
        built.add(SightBar(part: wall, stone: piece));
      }
    }
    return built;
  }

  bool isClear({required Offset from, required Offset to, CastlePart? target}) {
    final exempt = <CastlePart>{
      ..._alsoItsWall(target),
      ..._alsoItsWall(parts.partUnder(from)),
      ..._alsoItsWall(parts.partUnder(to)),
    };
    for (final bar in bars) {
      if (exempt.contains(bar.part)) {
        continue;
      }
      if (entryFractionInto(bar.stone, from, to) != null) {
        return false;
      }
    }
    return true;
  }

  Set<CastlePart> _alsoItsWall(CastlePart? part) {
    if (part == null) {
      return const <CastlePart>{};
    }
    if (!part.isGate) {
      return <CastlePart>{part};
    }
    return <CastlePart>{
      part,
      CastlePart.wall(ring: part.ring, side: part.side),
    };
  }

  bool isClearFor({
    required int shooterId,
    required Offset from,
    required Offset to,
    CastlePart? target,
  }) {
    final remembered = _lastLook[shooterId];
    if (remembered != null && remembered.matches(from, to, target)) {
      return remembered.wasClear;
    }
    final answer = isClear(from: from, to: to, target: target);
    _lastLook[shooterId] = _LastLook(
      from: from,
      to: to,
      target: target,
      wasClear: answer,
    );
    return answer;
  }

  int get remembered => _lastLook.length;
}

class _LastLook {
  const _LastLook({
    required this.from,
    required this.to,
    required this.target,
    required this.wasClear,
  });

  final Offset from;
  final Offset to;
  final CastlePart? target;
  final bool wasClear;

  bool matches(Offset nowFrom, Offset nowTo, CastlePart? nowTarget) =>
      nowFrom == from && nowTo == to && nowTarget == target;
}
