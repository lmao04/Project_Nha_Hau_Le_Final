import 'dart:ui';

import 'battle_setup.dart';

import 'battle_config.dart';

bool rectHoldsPoint(Rect rect, Offset point) =>
    point.dx >= rect.left &&
    point.dx <= rect.right &&
    point.dy >= rect.top &&
    point.dy <= rect.bottom;

double distanceToRect(Rect rect, Offset point) {
  final nearest = Offset(
    point.dx.clamp(rect.left, rect.right),
    point.dy.clamp(rect.top, rect.bottom),
  );
  return (point - nearest).distance;
}

Offset nearestPointOn(Rect rect, Offset point) => Offset(
  point.dx.clamp(rect.left, rect.right),
  point.dy.clamp(rect.top, rect.bottom),
);

bool rectStrictlyHolds(Rect rect, Offset point) =>
    point.dx > rect.left &&
    point.dx < rect.right &&
    point.dy > rect.top &&
    point.dy < rect.bottom;

double? entryFractionInto(Rect box, Offset from, Offset to) {
  var enters = 0.0;
  var leaves = 1.0;

  for (var axis = 0; axis < 2; axis++) {
    final start = axis == 0 ? from.dx : from.dy;
    final end = axis == 0 ? to.dx : to.dy;
    final lowest = axis == 0 ? box.left : box.top;
    final highest = axis == 0 ? box.right : box.bottom;
    final travelled = end - start;

    if (travelled == 0) {
      if (start < lowest || start > highest) {
        return null;
      }
      continue;
    }

    var near = (lowest - start) / travelled;
    var far = (highest - start) / travelled;
    if (near > far) {
      final swap = near;
      near = far;
      far = swap;
    }
    enters = enters > near ? enters : near;
    leaves = leaves < far ? leaves : far;
  }

  if (enters > leaves) {
    return null;
  }
  if (leaves <= 0) {
    return null;
  }
  return enters;
}

enum CastleSide {
  west,
  east,
  north,
  south;

  bool get isUpright => this == CastleSide.west || this == CastleSide.east;

  CastleSide get mirrored {
    switch (this) {
      case CastleSide.west:
        return CastleSide.east;
      case CastleSide.east:
        return CastleSide.west;
      case CastleSide.north:
      case CastleSide.south:
        return this;
    }
  }
}

class CastleGateSpec {
  const CastleGateSpec({
    required this.side,
    this.along = 0.5,
    this.width = defaultWidth,
  });

  final CastleSide side;

  final double along;

  final double width;

  static const double defaultWidth = 40;

  CastleGateSpec get mirrored => CastleGateSpec(
    side: side.mirrored,
    along: mirroredAlong(side, along),
    width: width,
  );
}

double mirroredAlong(CastleSide side, double along) =>
    side.isUpright ? along : 1 - along;

class CastleStairwaySpec {
  const CastleStairwaySpec({
    required this.side,
    this.along = 0.5,
    this.length = defaultLength,
    this.depth = defaultDepth,
  });

  final CastleSide side;

  final double along;

  final double length;

  final double depth;

  static const double defaultLength = 34;
  static const double defaultDepth = 18;

  CastleStairwaySpec get mirrored => CastleStairwaySpec(
    side: side.mirrored,
    along: mirroredAlong(side, along),
    length: length,
    depth: depth,
  );
}

class CastleRingSpec {
  const CastleRingSpec({
    this.insetLeft = 0,
    this.insetTop = 0,
    this.insetRight = 0,
    this.insetBottom = 0,
    this.thickness = defaultThickness,
    this.gates = const <CastleGateSpec>[],
    this.stairways = const <CastleStairwaySpec>[],
  });

  final double insetLeft;
  final double insetTop;
  final double insetRight;
  final double insetBottom;

  final double thickness;

  final List<CastleGateSpec> gates;
  final List<CastleStairwaySpec> stairways;

  static const double defaultThickness = 14;

  CastleRingSpec get mirrored => CastleRingSpec(
    insetLeft: insetRight,
    insetTop: insetTop,
    insetRight: insetLeft,
    insetBottom: insetBottom,
    thickness: thickness,
    gates: gates.map((gate) => gate.mirrored).toList(),
    stairways: stairways.map((steps) => steps.mirrored).toList(),
  );
}

class CastleDesign {
  const CastleDesign({
    required this.name,
    required this.width,
    required this.height,
    required this.rings,
  });

  final String name;

  final double width;
  final double height;

  final List<CastleRingSpec> rings;

  static const double groundMargin = 20;

  int get wallCount => rings.length * 4;

  int get gateCount =>
      rings.fold(0, (total, ring) => total + ring.gates.length);

  int get stairwayCount =>
      rings.fold(0, (total, ring) => total + ring.stairways.length);

  double get area => width * height;

  double areaFractionOf(MapSize map) => area / map.area;

  CastleDesign get mirrored => CastleDesign(
    name: '$name, mirrored',
    width: width,
    height: height,
    rings: rings.map((ring) => ring.mirrored).toList(),
  );

  Castle placeIn(Rect map, {bool atLeftEnd = false}) {
    final middle = map.center.dy;
    final left = atLeftEnd
        ? map.left + groundMargin
        : map.right - groundMargin - width;
    return Castle(
      design: this,
      footprint: Rect.fromLTRB(
        left,
        middle - height / 2,
        left + width,
        middle + height / 2,
      ),
    );
  }
}

class Castle {
  Castle({required this.design, required this.footprint})
    : rings = <CastleRing>[
        for (final ring in design.rings) CastleRing._place(ring, footprint),
      ];

  final CastleDesign design;

  final Rect footprint;

  final List<CastleRing> rings;

  CastleRing get outerRing => rings.first;

  CastleRing get innerRing => rings.last;

  Rect get deployZone => footprint;

  Rect get courtyard => innerRing.interior;

  CastleGate get frontGate => gateFacing(attackerComesFrom);

  CastleGate gateFacing(CastleSide side) =>
      outerRing.gateOn(side) ?? outerRing.gates.first;

  int get wallCount => design.wallCount;
  int get gateCount => design.gateCount;
  int get stairwayCount => design.stairwayCount;

  bool holds(Offset point) => rectHoldsPoint(footprint, point);
}

class CastleRing {
  CastleRing._place(CastleRingSpec spec, Rect castleFootprint)
    : thickness = spec.thickness,
      footprint = Rect.fromLTRB(
        castleFootprint.left + spec.insetLeft,
        castleFootprint.top + spec.insetTop,
        castleFootprint.right - spec.insetRight,
        castleFootprint.bottom - spec.insetBottom,
      ) {
    for (final gate in spec.gates) {
      gates.add(CastleGate._place(gate, this));
    }
    for (final stairway in spec.stairways) {
      stairways.add(CastleStairway._place(stairway, this));
    }
  }

  final Rect footprint;

  final double thickness;

  final List<CastleGate> gates = <CastleGate>[];
  final List<CastleStairway> stairways = <CastleStairway>[];

  Rect get interior => Rect.fromLTRB(
    footprint.left + thickness,
    footprint.top + thickness,
    footprint.right - thickness,
    footprint.bottom - thickness,
  );

  List<Rect> get wallBands => <Rect>[
    for (final side in CastleSide.values) wallOn(side),
  ];

  Rect wallOn(CastleSide side) {
    switch (side) {
      case CastleSide.west:
        return Rect.fromLTRB(
          footprint.left,
          footprint.top,
          footprint.left + thickness,
          footprint.bottom,
        );
      case CastleSide.east:
        return Rect.fromLTRB(
          footprint.right - thickness,
          footprint.top,
          footprint.right,
          footprint.bottom,
        );
      case CastleSide.north:
        return Rect.fromLTRB(
          footprint.left,
          footprint.top,
          footprint.right,
          footprint.top + thickness,
        );
      case CastleSide.south:
        return Rect.fromLTRB(
          footprint.left,
          footprint.bottom - thickness,
          footprint.right,
          footprint.bottom,
        );
    }
  }

  CastleGate? gateOn(CastleSide side) {
    for (final gate in gates) {
      if (gate.side == side) {
        return gate;
      }
    }
    return null;
  }

  double _alongWall(CastleSide side, double along, double span) {
    final from = side.isUpright ? footprint.top : footprint.left;
    final to = side.isUpright ? footprint.bottom : footprint.right;
    final lowest = from + thickness + span / 2;
    final highest = to - thickness - span / 2;
    final wanted = from + (to - from) * along;
    return highest <= lowest ? (from + to) / 2 : wanted.clamp(lowest, highest);
  }
}

class CastleGate {
  CastleGate._place(CastleGateSpec spec, CastleRing ring)
    : side = spec.side,
      width = spec.width,
      rect = _rectFor(spec, ring);

  final CastleSide side;

  final double width;

  final Rect rect;

  Offset get centre => rect.center;

  static Rect _rectFor(CastleGateSpec spec, CastleRing ring) {
    final wall = ring.wallOn(spec.side);
    final at = ring._alongWall(spec.side, spec.along, spec.width);
    if (spec.side.isUpright) {
      return Rect.fromLTRB(
        wall.left,
        at - spec.width / 2,
        wall.right,
        at + spec.width / 2,
      );
    }
    return Rect.fromLTRB(
      at - spec.width / 2,
      wall.top,
      at + spec.width / 2,
      wall.bottom,
    );
  }
}

class CastleStairway {
  CastleStairway._place(CastleStairwaySpec spec, CastleRing ring)
    : side = spec.side,
      rect = _rectFor(spec, ring);

  final CastleSide side;

  final Rect rect;

  Offset get centre => rect.center;

  bool get reachableFromOutside => false;

  static Rect _rectFor(CastleStairwaySpec spec, CastleRing ring) {
    final wall = ring.wallOn(spec.side);
    final at = ring._alongWall(spec.side, spec.along, spec.length);
    switch (spec.side) {
      case CastleSide.west:
        return Rect.fromLTRB(
          wall.right,
          at - spec.length / 2,
          wall.right + spec.depth,
          at + spec.length / 2,
        );
      case CastleSide.east:
        return Rect.fromLTRB(
          wall.left - spec.depth,
          at - spec.length / 2,
          wall.left,
          at + spec.length / 2,
        );
      case CastleSide.north:
        return Rect.fromLTRB(
          at - spec.length / 2,
          wall.bottom,
          at + spec.length / 2,
          wall.bottom + spec.depth,
        );
      case CastleSide.south:
        return Rect.fromLTRB(
          at - spec.length / 2,
          wall.top - spec.depth,
          at + spec.length / 2,
          wall.top,
        );
    }
  }
}
