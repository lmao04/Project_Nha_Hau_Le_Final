import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/wall_route.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

const CastlePart westWall = CastlePart.wall(ring: 0, side: CastleSide.west);
const CastlePart northWall = CastlePart.wall(ring: 0, side: CastleSide.north);
const CastlePart eastWall = CastlePart.wall(ring: 0, side: CastleSide.east);
const CastlePart southWall = CastlePart.wall(ring: 0, side: CastleSide.south);

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
  int ladders = 0,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  laddersCarried: ladders,
);

BattleState battleWith(
  List<BattleUnit> units, {
  BattleRole playerSide = BattleRole.offense,
}) => BattleState(
  units: units,
  startingSeconds: 900,
  playerSide: playerSide,
  campaign: currentCampaign,
  random: const FixedRandom(doubleValue: 1),
);

Castle get castle => BattleField.defenderCastle;

WallTopLoop get loop => WallTopLoop.of(castle.outerRing);

Rect stoneOf(CastlePart part) => CastleParts(castle).rectOf(part)!;

Offset onWalkway(CastleSide side, double along) {
  final walk = loop.walkway;
  switch (side) {
    case CastleSide.west:
      return Offset(walk.left, walk.top + walk.height * along);
    case CastleSide.east:
      return Offset(walk.right, walk.top + walk.height * along);
    case CastleSide.north:
      return Offset(walk.left + walk.width * along, walk.top);
    case CastleSide.south:
      return Offset(walk.left + walk.width * along, walk.bottom);
  }
}

const double clearOfTheGate = 0.2;

Offset outsideToTheWest(double away) {
  final stone = stoneOf(westWall);
  return Offset(
    stone.left - away,
    onWalkway(CastleSide.west, clearOfTheGate).dy,
  );
}

List<Offset> walkFor(BattleState battle, BattleUnit unit, double seconds) {
  final path = <Offset>[];
  for (var i = 0; i < (seconds / 0.2).round(); i++) {
    battle.tick(0.2);
    path.add(unit.position);
  }
  return path;
}

bool passedThrough(List<Offset> path, Offset spot) =>
    path.any((at) => (at - spot).distance <= 9);

void main() {
  setUp(() => currentCampaign = 1);
  tearDown(() => currentCampaign = 1);

  group('0. the wall top is a walkway round the ring', () {
    test('it runs down the middle of the stone', () {
      final ring = castle.outerRing;
      expect(loop.walkway.left, ring.footprint.left + ring.thickness / 2);
      expect(loop.walkway.right, ring.footprint.right - ring.thickness / 2);
      expect(loop.corners, hasLength(4));
      expect(loop.length, 2 * (loop.walkway.width + loop.walkway.height));
    });

    test('a spot anywhere is pulled onto it, never into the middle', () {
      final pulled = loop.nearestOn(castle.courtyard.center);
      expect(loop.nearestOn(pulled), pulled, reason: 'already on it');
      final onEdge =
          pulled.dx == loop.walkway.left ||
          pulled.dx == loop.walkway.right ||
          pulled.dy == loop.walkway.top ||
          pulled.dy == loop.walkway.bottom;
      expect(onEdge, isTrue);
    });

    test('two spots on the same wall need no corner at all', () {
      expect(
        loop.cornersBetween(
          onWalkway(CastleSide.west, 0.2),
          onWalkway(CastleSide.west, 0.8),
        ),
        isEmpty,
      );
    });

    test('west to north turns one corner: the north-west one', () {
      expect(
        loop.cornersBetween(
          onWalkway(CastleSide.west, 0.3),
          onWalkway(CastleSide.north, 0.5),
        ),
        <Offset>[loop.walkway.topLeft],
      );
    });

    test('it goes the SHORT way round, not always clockwise', () {
      final northToWest = loop.cornersBetween(
        onWalkway(CastleSide.north, 0.5),
        onWalkway(CastleSide.west, 0.5),
      );
      expect(northToWest, <Offset>[loop.walkway.topLeft]);

      final westToSouth = loop.cornersBetween(
        onWalkway(CastleSide.west, 0.8),
        onWalkway(CastleSide.south, 0.5),
      );
      expect(westToSouth, <Offset>[loop.walkway.bottomLeft]);
    });

    test('right round to the far side turns two corners', () {
      final turns = loop.cornersBetween(
        onWalkway(CastleSide.west, clearOfTheGate),
        onWalkway(CastleSide.east, clearOfTheGate),
      );
      expect(turns, hasLength(2));
      expect(loop.corners, containsAll(turns));
      expect(turns.first.dy, turns.last.dy);
      expect(turns.first.dx, isNot(turns.last.dx));
    });
  });

  group('1. walking to a stairway and up onto the wall', () {
    test('the route is the ground, the steps, then the stone', () {
      final stairway = castle.outerRing.stairways.first;
      final defender = soldier(
        UnitType.infantry,
        castle.courtyard.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);
      final spot = onWalkway(stairway.side, 0.25);

      expect(battle.orderAt(defender, spot), isTrue);

      expect(defender.isClimbing, isTrue);
      expectNearSpot(
        defender.waypoints.first,
        stairway.centre,
        reason: 'the foot of the steps first',
      );
      expectNearSpot(
        defender.waypoints[1],
        loop.nearestOn(stairway.centre),
        reason: 'then the stone above them',
      );
      expect(defender.target, spot, reason: 'and on to the spot tapped');
    });

    test('and it really walks every leg of it, onto the wall', () {
      final stairway = castle.outerRing.stairways.first;
      final defender = soldier(
        UnitType.infantry,
        castle.courtyard.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);
      final spot = onWalkway(stairway.side, 0.25);
      battle.orderAt(defender, spot);

      final path = walkFor(battle, defender, 60);

      expect(defender.position, spot, reason: 'it arrived');
      expect(defender.isClimbing, isFalse, reason: 'the climb is finished');
      expect(
        passedThrough(path, stairway.centre),
        isTrue,
        reason: 'it went by the steps, not through the wall',
      );
    });

    test('an attacker INSIDE the walls may use the steps too', () {
      final attacker = soldier(UnitType.infantry, castle.courtyard.center);
      final battle = battleWith(<BattleUnit>[attacker]);

      final wayUp = battle.climbingPointFor(attacker, westWall);

      expect(
        wayUp,
        isNotNull,
        reason: 'it got inside, so the interior path is open to it',
      );
      expect(
        castle.outerRing.stairways.map((steps) => steps.centre),
        contains(wayUp),
      );
    });

    test('but never from outside the walls', () {
      final attacker = soldier(UnitType.infantry, outsideToTheWest(120));
      final battle = battleWith(<BattleUnit>[attacker]);

      for (final wall in <CastlePart>[
        westWall,
        northWall,
        eastWall,
        southWall,
      ]) {
        expect(
          battle.climbingPointFor(attacker, wall),
          isNull,
          reason: '${wall.side.name} wall',
        );
      }
    });

    test('one stairway now serves every wall of its ring', () {
      final defender = soldier(
        UnitType.infantry,
        castle.courtyard.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);

      for (final wall in <CastlePart>[
        westWall,
        northWall,
        eastWall,
        southWall,
      ]) {
        expect(
          battle.climbingPointFor(defender, wall),
          isNotNull,
          reason: '${wall.side.name} wall',
        );
      }
    });
  });

  group('2. walking along the wall top, and back down', () {
    test('a unit already up there walks along, with no trip to the steps', () {
      final stairway = castle.outerRing.stairways.first;
      final start = onWalkway(stairway.side, 0.2);
      final onWall = soldier(
        UnitType.infantry,
        start,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        onWall,
      ], playerSide: BattleRole.defense);
      final further = onWalkway(stairway.side, 0.8);

      expect(battle.orderAt(onWall, further), isTrue);

      expect(onWall.waypoints, isEmpty, reason: 'straight along the stone');
      expect(onWall.target, further);
      final path = walkFor(battle, onWall, 40);
      expect(onWall.position, further);
      expect(
        passedThrough(path, stairway.centre),
        isFalse,
        reason: 'it never went back down for the steps',
      );
    });

    test('round a corner onto the next wall, without cutting the middle', () {
      final onWest = soldier(
        UnitType.infantry,
        onWalkway(CastleSide.west, clearOfTheGate),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        onWest,
      ], playerSide: BattleRole.defense);
      final onNorth = onWalkway(CastleSide.north, 0.6);

      expect(battle.orderAt(onWest, onNorth), isTrue);
      expect(
        onWest.waypoints,
        isNotEmpty,
        reason: 'it has to turn the corner, so there is a leg before the end',
      );
      expectNearSpot(
        onWest.waypoints.last,
        loop.walkway.topLeft,
        reason: 'the last turn is the north-west corner',
      );

      final path = walkFor(battle, onWest, 60);

      expect(onWest.position, onNorth);
      expect(
        path.any((at) => (at - loop.walkway.topLeft).distance <= pathCellSize),
        isTrue,
        reason: 'it turned the corner',
      );
      expect(
        path.any((at) => rectHoldsPoint(castle.courtyard.deflate(12), at)),
        isFalse,
      );
    });

    test('down the stairway to get back inside', () {
      final stairway = castle.outerRing.stairways.first;
      final onWall = soldier(
        UnitType.infantry,
        onWalkway(stairway.side, 0.5),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        onWall,
      ], playerSide: BattleRole.defense);
      final yard = castle.courtyard.center;

      expect(battle.orderAt(onWall, yard), isTrue);
      expectNearSpot(
        onWall.waypoints.last,
        stairway.centre,
        reason: 'the last leg before the yard is the foot of the steps',
      );
      expect(onWall.target, yard);

      final path = walkFor(battle, onWall, 80);

      expect(onWall.position, yard, reason: 'it got down and walked in');
      expect(
        path.any((at) => (at - stairway.centre).distance <= pathCellSize),
        isTrue,
        reason: 'by way of the steps',
      );
    });

    test('an ATTACKER cannot step off into the field with no Ladder', () {
      final onWall = soldier(
        UnitType.infantry,
        onWalkway(CastleSide.west, clearOfTheGate),
      );
      final battle = battleWith(<BattleUnit>[onWall]);

      expect(battle.orderAt(onWall, outsideToTheWest(150)), isTrue);
      walkFor(battle, onWall, 60);

      expect(
        onWall.position.dx,
        greaterThan(frontWallStone.left),
        reason: 'it never got out into the field',
      );
    });

    test('a DEFENDER goes down the steps and out of its own gate', () {
      final onWall = soldier(
        UnitType.infantry,
        onWalkway(CastleSide.west, clearOfTheGate),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        onWall,
      ], playerSide: BattleRole.defense);
      final field = outsideToTheWest(150);

      expect(battle.orderAt(onWall, field), isTrue);
      walkFor(battle, onWall, 90);

      expect(onWall.position, field, reason: 'out of its own front door');
    });
  });

  group('3. a scaled Ladder: from outside, at its own spot only', () {
    ({BattleState battle, BattleUnit ladder}) withARaisedLadder() {
      final carrier = soldier(
        UnitType.infantry,
        outsideToTheWest(BattleField.unitRadius / 2),
        ladders: 1,
      );
      final battle = battleWith(<BattleUnit>[carrier]);
      battle.orderRaiseLadder(carrier, westWall);
      for (var i = 0; i < 20; i++) {
        battle.tick(0.2);
      }
      final ladder = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      expect(ladder.isRaisedLadder, isTrue);
      return (battle: battle, ladder: ladder);
    }

    test('the way up is the Ladder itself, at the spot it stands', () {
      final raised = withARaisedLadder();
      final climber = soldier(UnitType.infantry, outsideToTheWest(150));
      raised.battle.units.add(climber);

      expect(
        raised.battle.climbingPointFor(climber, westWall),
        raised.ladder.position,
      );
    });

    test('and it walks there, up it, and along the wall', () {
      final raised = withARaisedLadder();
      final climber = soldier(UnitType.infantry, outsideToTheWest(150));
      raised.battle.units.add(climber);
      final spot = onWalkway(CastleSide.west, 0.2);

      expect(raised.battle.orderAt(climber, spot), isTrue);
      expectNearSpot(
        climber.waypoints.first,
        raised.ladder.position,
        reason: 'the foot of the Ladder first',
      );

      final path = walkFor(raised.battle, climber, 80);

      expect(climber.position, spot);
      expect(passedThrough(path, raised.ladder.position), isTrue);
    });

    test('it opens ONE wall: the one it was raised against, and no other', () {
      final raised = withARaisedLadder();
      final climber = soldier(UnitType.infantry, outsideToTheWest(150));
      raised.battle.units.add(climber);

      expect(
        raised.battle.climbingPointFor(climber, westWall),
        isNotNull,
        reason: 'the wall it is against',
      );
      for (final wall in <CastlePart>[northWall, eastWall, southWall]) {
        expect(
          raised.battle.climbingPointFor(climber, wall),
          isNull,
          reason: '${wall.side.name} wall has no Ladder of its own',
        );
      }
    });

    test('a Ladder is the way back OUT, where a stairway is not', () {
      final raised = withARaisedLadder();
      final onWall = soldier(
        UnitType.infantry,
        loop.nearestOn(raised.ladder.position),
      );
      raised.battle.units.add(onWall);
      final field = outsideToTheWest(150);

      expect(raised.battle.orderAt(onWall, field), isTrue);
      expectNearSpot(
        onWall.waypoints.last,
        raised.ladder.position,
        reason: 'the last leg before the field is the Ladder',
      );

      final path = walkFor(raised.battle, onWall, 80);

      expect(onWall.position, field, reason: 'it climbed down and walked off');
      expect(passedThrough(path, raised.ladder.position), isTrue);
    });

    test('an attacker on the wall takes the STAIRS to get inside', () {
      final raised = withARaisedLadder();
      final onWall = soldier(
        UnitType.infantry,
        loop.nearestOn(raised.ladder.position),
      );
      raised.battle.units.add(onWall);
      final yard = castle.courtyard.center;

      expect(raised.battle.orderAt(onWall, yard), isTrue);

      expect(
        castle.outerRing.stairways.any(
          (steps) =>
              (steps.centre - onWall.waypoints.last).distance <= pathCellSize,
        ),
        isTrue,
      );
      walkFor(raised.battle, onWall, 90);
      expect(onWall.position, yard);
    });

    test('Cavalry and Onagers never climb, Ladder or stairway', () {
      final raised = withARaisedLadder();
      for (final type in <UnitType>[UnitType.cavalry, UnitType.onager]) {
        final unit = soldier(type, outsideToTheWest(150));
        raised.battle.units.add(unit);
        expect(
          raised.battle.climbingPointFor(unit, westWall),
          isNull,
          reason: type.displayName,
        );
      }
    });
  });

  group('4. the nearest way up is the one chosen', () {
    test('campaign 2 has two stairways, and a unit takes the nearer', () {
      currentCampaign = 2;
      expect(castle.outerRing.stairways, hasLength(2));
      final stairways = castle.outerRing.stairways;

      final near = stairways.first.centre;
      final defender = soldier(
        UnitType.infantry,
        Offset(near.dx + 30, near.dy),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);

      expect(
        battle.climbingPointFor(defender, westWall),
        stairways.first.centre,
      );

      final far = stairways.last.centre;
      final other = soldier(
        UnitType.infantry,
        Offset(far.dx + 30, far.dy),
        side: BattleRole.defense,
      );
      battle.units.add(other);
      expect(battle.climbingPointFor(other, westWall), stairways.last.centre);
    });

    test('campaign 2: the whole climb works on its bigger castle', () {
      currentCampaign = 2;
      final stairway = castle.outerRing.stairways.first;
      final defender = soldier(
        UnitType.infantry,
        castle.courtyard.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);
      final spot = onWalkway(CastleSide.east, 0.5);

      expect(battle.orderAt(defender, spot), isTrue);
      final path = walkFor(battle, defender, 120);

      expect(defender.position, spot);
      expect(passedThrough(path, stairway.centre), isTrue);
      expect(
        path.any((at) => rectHoldsPoint(castle.courtyard.deflate(12), at)),
        isTrue,
        reason: 'it crossed its own yard to reach the steps',
      );
    });
  });

  group('5. the same system fits a castle with two rings', () {
    test("campaign 3's rings each get a walkway of their own", () {
      expect(campaignThreeCastle.rings, hasLength(2));
      final placed = campaignThreeCastle.placeIn(
        const Rect.fromLTWH(100, 50, 740, 262),
      );

      final outer = WallTopLoop.of(placed.rings[0]);
      final inner = WallTopLoop.of(placed.rings[1]);

      expect(outer.walkway, isNot(inner.walkway));
      expect(outer.length, greaterThan(inner.length));
      expect(
        inner.cornersBetween(
          inner.walkway.centerLeft,
          inner.walkway.centerRight,
        ),
        hasLength(2),
      );
      for (final corner in inner.corners) {
        expect(rectHoldsPoint(placed.rings[1].footprint, corner), isTrue);
      }
    });

    test('a ring with no stairway of its own has no way up from inside', () {
      currentCampaign = 3;
      final inner = castle.rings[1];
      expect(inner.stairways, isEmpty);

      final defender = soldier(
        UnitType.infantry,
        castle.courtyard.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);

      expect(
        battle.climbingPointFor(
          defender,
          const CastlePart.wall(ring: 1, side: CastleSide.west),
        ),
        isNull,
      );
      expect(battle.climbingPointFor(defender, westWall), isNotNull);
    });
  });
}
