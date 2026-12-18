import 'dart:ui';

import 'battle_config.dart';
import 'castle_design.dart';

enum CastlePartKind { wall, gate }

class CastlePart {
  const CastlePart.wall({required this.ring, required this.side})
    : kind = CastlePartKind.wall;

  const CastlePart.gate({required this.ring, required this.side})
    : kind = CastlePartKind.gate;

  final CastlePartKind kind;

  final int ring;

  final CastleSide side;

  bool get isWall => kind == CastlePartKind.wall;
  bool get isGate => kind == CastlePartKind.gate;

  CastlePart get wall => CastlePart.wall(ring: ring, side: side);

  @override
  bool operator ==(Object other) =>
      other is CastlePart &&
      other.kind == kind &&
      other.ring == ring &&
      other.side == side;

  @override
  int get hashCode => Object.hash(kind, ring, side);

  @override
  String toString() => isGate
      ? 'the ${side.name} gate of ring $ring'
      : 'the ${side.name} wall of ring $ring';
}

class CastleParts {
  CastleParts(this.castle, {this.owner = BattleRole.defense});

  final Castle castle;

  final BattleRole owner;

  final Set<CastlePart> _destroyed = <CastlePart>{};
  final Map<CastlePart, int> _wallHits = <CastlePart, int>{};
  final Map<CastlePart, double> _gateHealth = <CastlePart, double>{};

  List<CastlePart> get wallSections => <CastlePart>[
    for (var ring = 0; ring < castle.rings.length; ring++)
      for (final side in CastleSide.values)
        CastlePart.wall(ring: ring, side: side),
  ];

  List<CastlePart> get gates => <CastlePart>[
    for (var ring = 0; ring < castle.rings.length; ring++)
      for (final gate in castle.rings[ring].gates)
        CastlePart.gate(ring: ring, side: gate.side),
  ];

  List<CastlePart> get all => <CastlePart>[...wallSections, ...gates];

  Set<CastlePart> get destroyedParts => Set<CastlePart>.of(_destroyed);

  bool isDestroyed(CastlePart part) => _destroyed.contains(part);

  bool isIntact(CastlePart part) => !isDestroyed(part);

  Rect? rectOf(CastlePart part) {
    if (part.ring < 0 || part.ring >= castle.rings.length) {
      return null;
    }
    final ring = castle.rings[part.ring];
    if (part.isWall) {
      return ring.wallOn(part.side);
    }
    return ring.gateOn(part.side)?.rect;
  }

  int hitsOn(CastlePart wall) => _wallHits[wall] ?? 0;

  int hitsLeftOn(CastlePart wall) =>
      isDestroyed(wall) ? 0 : onagerHitsToBreakWall - hitsOn(wall);

  double healthOf(CastlePart gate) {
    if (isDestroyed(gate)) {
      return 0;
    }
    return _gateHealth[gate] ?? gateHealth;
  }

  CastlePart? wallSectionUnder(Offset point) {
    for (final part in wallSections) {
      final stone = rectOf(part);
      if (stone != null && rectHoldsPoint(stone, point)) {
        return part;
      }
    }
    return null;
  }

  CastlePart? gateUnder(Offset point) {
    for (final part in gates) {
      final timber = rectOf(part);
      if (timber != null && rectHoldsPoint(timber, point)) {
        return part;
      }
    }
    return null;
  }

  CastlePart? partUnder(Offset point) =>
      gateUnder(point) ?? wallSectionUnder(point);

  CastlePart? wallSectionAgainst(Offset point, double reach) {
    for (final part in wallSections) {
      final stone = rectOf(part);
      if (stone != null && rectHoldsPoint(stone.inflate(reach), point)) {
        return part;
      }
    }
    return null;
  }

  bool isAgainstWall(Offset point, double reach) =>
      wallSectionAgainst(point, reach) != null;

  bool hitWall(CastlePart wall) {
    if (!wall.isWall || rectOf(wall) == null || isDestroyed(wall)) {
      return false;
    }
    _wallHits[wall] = hitsOn(wall) + 1;
    if (_wallHits[wall]! >= onagerHitsToBreakWall) {
      _destroyed.add(wall);
      return true;
    }
    return false;
  }

  bool damageGate(CastlePart gate, double damage) {
    if (!gate.isGate || rectOf(gate) == null || isDestroyed(gate)) {
      return false;
    }
    final left = (healthOf(gate) - damage).clamp(0.0, gateHealth);
    _gateHealth[gate] = left;
    if (left <= 0) {
      _destroyed.add(gate);
      return true;
    }
    return false;
  }

  double strengthLeftOf(CastlePart part) {
    if (rectOf(part) == null || isDestroyed(part)) {
      return 0;
    }
    if (part.isWall) {
      return hitsLeftOn(part) / onagerHitsToBreakWall;
    }
    return healthOf(part) / gateHealth;
  }

  CastleDamageStage stageOf(CastlePart part) =>
      castleStageFor(strengthLeftOf(part));

  bool isPassableFor(CastlePart part, BattleRole side) {
    if (rectOf(part) == null) {
      return true;
    }
    if (isDestroyed(part)) {
      return true;
    }
    return part.isGate && side == owner;
  }

  List<Rect> barsAgainst(BattleRole side) {
    final bars = <Rect>[];
    for (final wall in wallSections) {
      final stone = rectOf(wall);
      if (stone == null || isPassableFor(wall, side)) {
        continue;
      }
      final gate = CastlePart.gate(ring: wall.ring, side: wall.side);
      final gateway = rectOf(gate);
      if (gateway == null || !isPassableFor(gate, side)) {
        bars.add(stone);
        continue;
      }
      bars.addAll(splitAround(stone, gateway, wall.side));
    }
    return bars;
  }

  static List<Rect> splitAround(Rect stone, Rect gateway, CastleSide side) {
    final pieces = <Rect>[];
    if (side.isUpright) {
      if (gateway.top > stone.top) {
        pieces.add(
          Rect.fromLTRB(stone.left, stone.top, stone.right, gateway.top),
        );
      }
      if (gateway.bottom < stone.bottom) {
        pieces.add(
          Rect.fromLTRB(stone.left, gateway.bottom, stone.right, stone.bottom),
        );
      }
      return pieces;
    }
    if (gateway.left > stone.left) {
      pieces.add(
        Rect.fromLTRB(stone.left, stone.top, gateway.left, stone.bottom),
      );
    }
    if (gateway.right < stone.right) {
      pieces.add(
        Rect.fromLTRB(gateway.right, stone.top, stone.right, stone.bottom),
      );
    }
    return pieces;
  }

  bool destroy(CastlePart part) {
    if (rectOf(part) == null || isDestroyed(part)) {
      return false;
    }
    _destroyed.add(part);
    if (part.isWall) {
      _wallHits[part] = onagerHitsToBreakWall;
    } else {
      _gateHealth[part] = 0;
    }
    return true;
  }
}
