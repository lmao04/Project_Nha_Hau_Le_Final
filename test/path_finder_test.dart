import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/battle/path_finder.dart';
import 'package:nha_hau_le/battle/path_grid.dart';

import 'path_fixtures.dart';

double lengthOf(Offset from, PathRoute route) {
  var total = 0.0;
  var at = from;
  for (final point in route.points) {
    total += (point - at).distance;
    at = point;
  }
  return total;
}

bool routeEntersRect(Offset from, PathRoute route, Rect area) {
  var at = from;
  for (final point in route.points) {
    if (entryFractionInto(area, at, point) != null) {
      return true;
    }
    at = point;
  }
  return false;
}

void main() {
  group('1. a path across open ground', () {
    test('it is a straight line on every castle', () {
      for (final fixture in everyFixture()) {
        const from = Offset(100, 150);
        const to = Offset(500, 150);
        final route = fixture.finder().routeFor(
          type: UnitType.infantry,
          side: fixture.attacker,
          from: from,
          to: to,
        );

        expect(route.reachedGoal, isTrue, reason: fixture.label);
        expect(route.usesLink, isFalse, reason: fixture.label);
        expect(
          route.points.last,
          to,
          reason: '${fixture.label}: it ends exactly where it was sent',
        );
        expect(
          route.points,
          hasLength(1),
          reason: '${fixture.label}: open ground needs one leg',
        );
        expect(
          lengthOf(from, route),
          closeTo((to - from).distance, 0.01),
          reason: '${fixture.label}: and no longer than the straight line',
        );
      }
    });
  });

  group('2. a path around a wall to reach a gate', () {
    test('campaign 1: from above the castle round to its west gate', () {
      final fixture = campaignOneFixture();
      final from = Offset(fixture.castle.footprint.center.dx, 60);
      final to = fixture.outsideWestGate;

      final route = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: from,
        to: to,
      );

      expect(route.reachedGoal, isTrue);
      expect(
        routeEntersRect(from, route, fixture.castle.footprint),
        isFalse,
        reason: 'it goes round the outside, not through the stone',
      );
      expect(
        lengthOf(from, route),
        greaterThan((to - from).distance),
        reason: 'going round is longer than the straight line it cannot use',
      );
    });
  });

  group('3. an intact gate: shut to the enemy, open to its owner', () {
    test('on every castle, the attacker is kept out and the owner walks '
        'through', () {
      for (final fixture in everyFixture()) {
        final finder = fixture.finder();

        final attacker = finder.routeFor(
          type: UnitType.infantry,
          side: fixture.attacker,
          from: fixture.outField,
          to: fixture.courtyard,
        );
        expect(
          attacker.reachedGoal,
          isFalse,
          reason: '${fixture.label}: an intact gate is stone to the enemy',
        );

        final owner = finder.routeFor(
          type: UnitType.infantry,
          side: fixture.owner,
          from: fixture.courtyard,
          to: fixture.outField,
        );
        expect(
          owner.reachedGoal,
          isTrue,
          reason: '${fixture.label}: its own gate is a way out',
        );
      }
    });

    test('campaign 1: the owner really does use the gateway', () {
      final fixture = campaignOneFixture();
      final route = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.owner,
        from: fixture.courtyard,
        to: fixture.outField,
      );

      expect(route.reachedGoal, isTrue);
      expect(
        routeEntersRect(fixture.courtyard, route, fixture.westGate.rect),
        isTrue,
        reason: 'the only hole in the wall is the gateway',
      );
    });
  });

  group('4. destroyed masonry lets everyone through', () {
    test('a destroyed gate opens the castle to the attacker, on every '
        'castle', () {
      for (final fixture in everyFixture()) {
        for (final gate in fixture.parts.gates) {
          fixture.parts.destroy(gate);
        }
        final route = fixture.finder().routeFor(
          type: UnitType.infantry,
          side: fixture.attacker,
          from: fixture.outField,
          to: fixture.courtyard,
        );

        expect(route.reachedGoal, isTrue, reason: fixture.label);
      }
    });

    test('a destroyed wall section does the same, for a Cavalry too', () {
      for (final fixture in everyFixture()) {
        for (var ring = 0; ring < fixture.castle.rings.length; ring++) {
          fixture.parts.destroy(
            CastlePart.wall(ring: ring, side: CastleSide.west),
          );
        }
        final route = fixture.finder().routeFor(
          type: UnitType.cavalry,
          side: fixture.attacker,
          from: fixture.outField,
          to: fixture.courtyard,
        );

        expect(route.reachedGoal, isTrue, reason: fixture.label);
        expect(route.usesLink, isFalse, reason: '${fixture.label}: no climb');
      }
    });
  });

  group('5. stairways and Ladders', () {
    Offset northWallTop(PathFixture fixture) {
      final stone = fixture.outerRing.wallOn(CastleSide.north);
      return stone.center;
    }

    test('a stairway is no use to an attacker still outside the walls', () {
      for (final fixture in everyFixture()) {
        final route = fixture.finder().routeFor(
          type: UnitType.infantry,
          side: fixture.attacker,
          from: fixture.outField,
          to: northWallTop(fixture),
        );

        expect(
          route.reachedGoal,
          isFalse,
          reason:
              '${fixture.label}: the steps are inside, and the gate is shut',
        );
      }
    });

    test('the owner walks out of its own yard and up its own steps', () {
      for (final fixture in everyFixture()) {
        final route = fixture.finder().routeFor(
          type: UnitType.infantry,
          side: fixture.owner,
          from: fixture.courtyard,
          to: northWallTop(fixture),
        );

        expect(route.reachedGoal, isTrue, reason: fixture.label);
        expect(
          route.usesLink,
          isTrue,
          reason: '${fixture.label}: it had to climb to get up there',
        );
      }
    });

    test('once the gate is down, an attacker can get in and up the steps', () {
      final fixture = campaignOneFixture();
      final before = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: northWallTop(fixture),
      );
      expect(before.reachedGoal, isFalse);

      fixture.parts.destroy(fixture.westGatePart);
      final after = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: northWallTop(fixture),
      );

      expect(after.reachedGoal, isTrue, reason: 'in through the breach');
      expect(after.usesLink, isTrue, reason: 'and up the stairway inside');
    });

    test('a scaled Ladder gets an attacker up from outside, at its spot', () {
      final fixture = campaignOneFixture();
      final stone = fixture.outerRing.wallOn(CastleSide.west);
      final ladderAt = Offset(stone.left - 6, 120);

      final route = fixture
          .finder(
            ladders: <RaisedLadder>[
              RaisedLadder(at: ladderAt, side: fixture.attacker),
            ],
          )
          .routeFor(
            type: UnitType.infantry,
            side: fixture.attacker,
            from: fixture.outField,
            to: northWallTop(fixture),
          );

      expect(route.reachedGoal, isTrue);
      expect(route.usesLink, isTrue);
      expect(
        route.points.any((point) => (point - ladderAt).distance < pathCellSize),
        isTrue,
        reason: 'it goes to the Ladder itself, not just anywhere on the wall',
      );
    });

    test('a Ladder is only its own side\'s: the enemy may not use it', () {
      final fixture = campaignOneFixture();
      final stone = fixture.outerRing.wallOn(CastleSide.west);
      final ladderAt = Offset(stone.left - 6, 120);

      final route = fixture
          .finder(
            ladders: <RaisedLadder>[
              RaisedLadder(at: ladderAt, side: fixture.owner),
            ],
          )
          .routeFor(
            type: UnitType.infantry,
            side: fixture.attacker,
            from: fixture.outField,
            to: northWallTop(fixture),
          );

      expect(route.reachedGoal, isFalse);
    });

    test('a Cavalry ignores a Ladder it could never climb', () {
      final fixture = campaignOneFixture();
      final stone = fixture.outerRing.wallOn(CastleSide.west);
      final ladderAt = Offset(stone.left - 6, 120);

      final finder = fixture.finder(
        ladders: <RaisedLadder>[
          RaisedLadder(at: ladderAt, side: fixture.attacker),
        ],
      );
      final route = finder.routeFor(
        type: UnitType.cavalry,
        side: fixture.attacker,
        from: fixture.outField,
        to: northWallTop(fixture),
      );

      expect(route.reachedGoal, isFalse);
      expect(route.usesLink, isFalse);
      expect(
        finder.gridFor(type: UnitType.cavalry, side: fixture.attacker).hasLinks,
        isFalse,
        reason: 'a Cavalry grid has no way off the ground at all',
      );
    });
  });

  group('6. Cavalry and Onagers are never routed onto a wall', () {
    test('sent at a wall top they walk to it and stop, on every castle', () {
      for (final fixture in everyFixture()) {
        final finder = fixture.finder();
        final onTheWall = fixture.outerRing.wallOn(CastleSide.west).center;

        for (final type in <UnitType>[UnitType.cavalry, UnitType.onager]) {
          final grid = finder.gridFor(type: type, side: fixture.attacker);
          final route = finder.routeFor(
            type: type,
            side: fixture.attacker,
            from: fixture.outField,
            to: onTheWall,
          );
          final why = '${fixture.label}, ${type.name}';

          expect(route.usesLink, isFalse, reason: why);
          expect(route.reachedGoal, isFalse, reason: '$why: it cannot get up');
          for (final point in route.points) {
            expect(
              grid.isOnWallTop(point),
              isFalse,
              reason: '$why: $point is standing on stone',
            );
          }
        }
      }
    });

    test('they are kept off even when the wall is the only way through', () {
      final fixture = campaignThreeFixture();
      final finder = fixture.finder();
      final grid = finder.gridFor(
        type: UnitType.onager,
        side: fixture.attacker,
      );

      final route = finder.routeFor(
        type: UnitType.onager,
        side: fixture.attacker,
        from: fixture.outField,
        to: fixture.courtyard,
      );

      for (final point in route.points) {
        expect(grid.isOnWallTop(point), isFalse, reason: '$point is on stone');
      }
    });
  });

  group('7. no route gives the closest reachable point', () {
    test('an attacker shut out still walks up to the castle', () {
      for (final fixture in everyFixture()) {
        final goal = fixture.courtyard;
        final route = fixture.finder().routeFor(
          type: UnitType.cavalry,
          side: fixture.attacker,
          from: fixture.outField,
          to: goal,
        );
        final why = fixture.label;

        expect(route.reachedGoal, isFalse, reason: why);
        expect(route.points, isNotEmpty, reason: '$why: it still goes');
        expect(
          (route.points.last - goal).distance,
          lessThan((fixture.outField - goal).distance),
          reason: '$why: and it ends up closer than it started',
        );
        expect(
          rectStrictlyHolds(fixture.innerRing.interior, route.points.last),
          isFalse,
          reason: '$why: but not inside the yard it could not reach',
        );
      }
    });

    test('a target off the map ends at the edge, not nowhere', () {
      final fixture = campaignOneFixture();
      final route = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: const Offset(200, 150),
        to: const Offset(-5000, 150),
      );

      expect(
        route.reachedGoal,
        isFalse,
        reason: 'the edge of the map is not where it was sent',
      );
      expect(route.points, isNotEmpty);
      expect(route.points.last.dx, lessThan(200));
      expect(
        rectHoldsPoint(fixture.field, route.points.last),
        isTrue,
        reason: 'and it stops on the map, not off it',
      );
    });
  });

  group('8. a route changes when the castle does', () {
    test('a destroyed gate opens a way that was not there before', () {
      final fixture = campaignOneFixture();
      final finder = fixture.finder();

      final shut = finder.routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: fixture.courtyard,
      );
      expect(shut.reachedGoal, isFalse);

      fixture.parts.destroy(fixture.westGatePart);
      finder.invalidate();
      final open = finder.routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: fixture.courtyard,
      );

      expect(open.reachedGoal, isTrue);
      expect(open.points, isNot(shut.points));
    });

    test('a destroyed wall does too', () {
      final fixture = campaignTwoFixture();
      final finder = fixture.finder();

      expect(
        finder
            .routeFor(
              type: UnitType.cavalry,
              side: fixture.attacker,
              from: fixture.outField,
              to: fixture.courtyard,
            )
            .reachedGoal,
        isFalse,
      );

      fixture.parts.destroy(fixture.westWall);
      finder.invalidate();

      expect(
        finder
            .routeFor(
              type: UnitType.cavalry,
              side: fixture.attacker,
              from: fixture.outField,
              to: fixture.courtyard,
            )
            .reachedGoal,
        isTrue,
      );
    });

    test('raising a Ladder opens a way up', () {
      final fixture = campaignOneFixture();
      final stone = fixture.outerRing.wallOn(CastleSide.west);
      final ladderAt = Offset(stone.left - 6, 120);
      final onTheWall = fixture.outerRing.wallOn(CastleSide.north).center;

      final before = fixture.finder().routeFor(
        type: UnitType.archer,
        side: fixture.attacker,
        from: fixture.outField,
        to: onTheWall,
      );
      expect(before.reachedGoal, isFalse);

      final after = fixture
          .finder(
            ladders: <RaisedLadder>[
              RaisedLadder(at: ladderAt, side: fixture.attacker),
            ],
          )
          .routeFor(
            type: UnitType.archer,
            side: fixture.attacker,
            from: fixture.outField,
            to: onTheWall,
          );

      expect(after.reachedGoal, isTrue);
    });

    test('and WITHOUT invalidate() the old answer is reused on purpose', () {
      final fixture = campaignOneFixture();
      final finder = fixture.finder();

      final shut = finder.routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: fixture.courtyard,
      );
      expect(shut.reachedGoal, isFalse);
      expect(finder.gridsBuilt, 1);

      fixture.parts.destroy(fixture.westGatePart);
      final stale = finder.routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: fixture.courtyard,
      );

      expect(
        stale.reachedGoal,
        isFalse,
        reason: 'the grid was kept, so the breach is not known about yet',
      );
      expect(finder.gridsBuilt, 1, reason: 'and no grid was rebuilt');

      finder.invalidate();
      expect(finder.gridsBuilt, 0);
      expect(
        finder
            .routeFor(
              type: UnitType.infantry,
              side: fixture.attacker,
              from: fixture.outField,
              to: fixture.courtyard,
            )
            .reachedGoal,
        isTrue,
      );
    });
  });

  group('9. campaign 3 double wall', () {
    test('through the outer gate, across the bailey, to the inner gate', () {
      final fixture = campaignThreeFixture();
      fixture.parts.destroy(
        const CastlePart.gate(ring: 0, side: CastleSide.west),
      );
      final outerGateway = fixture.westGate.rect;
      final justOutsideTheInnerGate = Offset(
        fixture.castle.rings[1].footprint.left - 25,
        238,
      );

      final route = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: justOutsideTheInnerGate,
      );

      expect(route.reachedGoal, isTrue);
      expect(
        routeEntersRect(fixture.outField, route, outerGateway),
        isTrue,
        reason: 'it went through the outer gateway',
      );
      expect(route.usesLink, isFalse, reason: 'no need to climb anything');
    });

    test('and on through the inner gate once that is down too', () {
      final fixture = campaignThreeFixture();
      fixture.parts.destroy(
        const CastlePart.gate(ring: 0, side: CastleSide.west),
      );
      fixture.parts.destroy(
        const CastlePart.gate(ring: 1, side: CastleSide.west),
      );

      final route = fixture.finder().routeFor(
        type: UnitType.cavalry,
        side: fixture.attacker,
        from: fixture.outField,
        to: fixture.courtyard,
      );

      expect(route.reachedGoal, isTrue);
      expect(
        routeEntersRect(
          fixture.outField,
          route,
          fixture.castle.rings[1].gateOn(CastleSide.west)!.rect,
        ),
        isTrue,
        reason: 'and through the inner gateway as well',
      );
    });

    test('the bailey corridor is only 10 px wide and still walkable', () {
      final fixture = campaignThreeFixture();
      fixture.parts.destroy(
        const CastlePart.gate(ring: 0, side: CastleSide.west),
      );

      const inTheWestStretch = Offset(900, 238);
      const inTheSouthStretch = Offset(1500, 354);

      final route = fixture.finder().routeFor(
        type: UnitType.cavalry,
        side: fixture.attacker,
        from: inTheWestStretch,
        to: inTheSouthStretch,
      );

      expect(
        route.reachedGoal,
        isTrue,
        reason: 'the south bailey corridor has to be passable',
      );
      expect(route.points.last, inTheSouthStretch);
    });
  });

  group('10. it is quick enough', () {
    test('about 30 routes across the biggest castle', () {
      final fixture = campaignThreeFixture();
      fixture.parts.destroy(
        const CastlePart.gate(ring: 0, side: CastleSide.west),
      );
      final finder = fixture.finder();
      finder.routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: fixture.courtyard,
      );

      final clock = Stopwatch()..start();
      for (var i = 0; i < 30; i++) {
        finder.routeFor(
          type: UnitType.infantry,
          side: fixture.attacker,
          from: Offset(100 + i * 5, 100 + i * 4),
          to: Offset(fixture.outerRing.interior.left + 40, 150.0 + i * 5),
        );
      }
      clock.stop();

      // ignore: avoid_print
      print(
        'SPEED: 30 routes across ${fixture.label} in '
        '${clock.elapsedMilliseconds} ms '
        '(${(clock.elapsedMicroseconds / 30 / 1000).toStringAsFixed(1)} ms each)',
      );
      expect(
        clock.elapsedMilliseconds,
        lessThan(3000),
        reason: '30 routes should not take seconds',
      );
    });
  });

  group('11. the route it hands back is really walkable', () {
    test('every leg of a ground route passes the battle\'s own test', () {
      for (final fixture in everyFixture()) {
        for (var ring = 0; ring < fixture.castle.rings.length; ring++) {
          fixture.parts.destroy(
            CastlePart.wall(ring: ring, side: CastleSide.west),
          );
        }
        final finder = fixture.finder();
        final grid = finder.gridFor(
          type: UnitType.cavalry,
          side: fixture.attacker,
        );
        final route = finder.routeFor(
          type: UnitType.cavalry,
          side: fixture.attacker,
          from: fixture.outField,
          to: fixture.courtyard,
        );

        expect(route.reachedGoal, isTrue, reason: fixture.label);
        var at = fixture.outField;
        for (final point in route.points) {
          expect(
            grid.lineIsClear(PathLayer.ground, at, point),
            isTrue,
            reason: '${fixture.label}: $at -> $point is not walkable',
          );
          at = point;
        }
      }
    });

    test('every leg of MANY routes round campaign 3 is walkable too', () {
      final fixture = campaignThreeFixture();
      fixture.parts.destroy(
        const CastlePart.gate(ring: 0, side: CastleSide.west),
      );
      final finder = fixture.finder();
      final grid = finder.gridFor(
        type: UnitType.cavalry,
        side: fixture.attacker,
      );

      const spots = <Offset>[
        Offset(900, 238),
        Offset(880, 120),
        Offset(880, 350),
        Offset(1300, 354),
        Offset(1500, 354),
        Offset(1300, 122),
        Offset(1500, 122),
        Offset(1630, 238),
      ];

      var routed = 0;
      var legs = 0;
      for (final from in spots) {
        for (final to in spots) {
          if (from == to) {
            continue;
          }
          final route = finder.routeFor(
            type: UnitType.cavalry,
            side: fixture.attacker,
            from: from,
            to: to,
          );
          expect(
            route.reachedGoal,
            isTrue,
            reason:
                'all of these spots can be walked between, but '
                '$from -> $to could not',
          );
          routed++;
          var at = from;
          for (final point in route.points) {
            expect(
              grid.lineIsClear(PathLayer.ground, at, point),
              isTrue,
              reason:
                  'route $from -> $to: leg $at -> $point goes through '
                  'stone',
            );
            at = point;
            legs++;
          }
        }
      }
      expect(routed, 56);
      expect(legs, greaterThan(routed), reason: 'real routes, not empties');
    });

    test('a unit standing inside a widened wall can still get away', () {
      final fixture = campaignOneFixture();
      final stairway = fixture.outerRing.stairways.first;

      final route = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.owner,
        from: stairway.centre,
        to: fixture.courtyard,
      );

      expect(route.reachedGoal, isTrue);
      expect(route.points, isNotEmpty);
    });

    test('a route never ends up outside the map', () {
      final fixture = campaignThreeFixture();
      final route = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: const Offset(100, 100),
        to: const Offset(9000, 9000),
      );

      for (final point in route.points) {
        expect(rectHoldsPoint(fixture.field, point), isTrue, reason: '$point');
      }
    });
  });

  group('12. the grid itself', () {
    test('the cell size is 10, and the tight gaps it has to cope with', () {
      expect(pathCellSize, 10);
      const gatewayChannel = 40 - 2 * 13.0;
      const baileyCorridor = (50 - 14) - 2 * 13.0;
      expect(gatewayChannel, 14);
      expect(baileyCorridor, 10);
      expect(pathCellSize, lessThanOrEqualTo(baileyCorridor));
    });

    test('the grids stay small on the biggest map', () {
      final fixture = campaignThreeFixture();
      final grid = fixture.finder().gridFor(
        type: UnitType.infantry,
        side: fixture.attacker,
      );

      expect(grid.cols, 168);
      expect(grid.rows, 38);
      expect(grid.cellsPerLayer, 6384);
    });

    test('one grid per side and climbing rule, and no more', () {
      final fixture = campaignOneFixture();
      final finder = fixture.finder();

      finder.gridFor(type: UnitType.infantry, side: BattleRole.offense);
      finder.gridFor(type: UnitType.archer, side: BattleRole.offense);
      expect(finder.gridsBuilt, 1, reason: 'both climb, both on offence');

      finder.gridFor(type: UnitType.cavalry, side: BattleRole.offense);
      expect(finder.gridsBuilt, 2, reason: 'a Cavalry needs its own');

      finder.gridFor(type: UnitType.infantry, side: BattleRole.defense);
      expect(finder.gridsBuilt, 3, reason: 'and so does the other side');
    });

    test('a unit already standing on its target is given nothing to walk', () {
      final fixture = campaignOneFixture();
      final route = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: const Offset(300, 145),
        to: const Offset(303, 148),
      );

      expect(route.isEmpty, isTrue);
      expect(route.reachedGoal, isTrue);
    });
  });

  group('11. canReach: "could it get there at all", without a search', () {
    test('it agrees with routeFor on every pair of spots tried', () {
      final fixture = campaignThreeFixture();
      final finder = fixture.finder();
      final spots = <Offset>[
        fixture.outField,
        fixture.outsideWestGate,
        fixture.insideWestGate,
        fixture.courtyard,
        fixture.castle.footprint.topLeft,
        Offset(fixture.field.right - 20, fixture.field.center.dy),
      ];

      var pairs = 0;
      for (final from in spots) {
        for (final to in spots) {
          if (from == to) {
            continue;
          }
          final route = finder.routeFor(
            type: UnitType.infantry,
            side: fixture.attacker,
            from: from,
            to: to,
          );
          expect(
            finder.canReach(
              type: UnitType.infantry,
              side: fixture.attacker,
              from: from,
              to: to,
            ),
            route.reachedGoal,
            reason: '$from -> $to disagreed with the route',
          );
          pairs++;
        }
      }
      expect(pairs, greaterThan(20), reason: 'a real number of pairs');
    });

    test(
      'an intact gate is reachable by its owner and not by the attacker',
      () {
        final fixture = campaignTwoFixture();
        final finder = fixture.finder();

        expect(
          finder.canReach(
            type: UnitType.infantry,
            side: fixture.attacker,
            from: fixture.outField,
            to: fixture.courtyard,
          ),
          isFalse,
          reason: 'the attacker has no way in while the gate stands',
        );
        expect(
          finder.canReach(
            type: UnitType.infantry,
            side: fixture.owner,
            from: fixture.outField,
            to: fixture.courtyard,
          ),
          isTrue,
          reason: 'the owner may walk through its own gateway',
        );
      },
    );

    test('a destroyed gate opens the way for everybody', () {
      final fixture = campaignTwoFixture();
      fixture.parts.destroy(fixture.westGatePart);
      final finder = fixture.finder();

      expect(
        finder.canReach(
          type: UnitType.infantry,
          side: fixture.attacker,
          from: fixture.outField,
          to: fixture.courtyard,
        ),
        isTrue,
      );
    });

    test('a Cavalry can never reach a wall top, an Infantry can', () {
      final fixture = campaignTwoFixture();
      final finder = fixture.finder();
      final onTheWall = fixture.outerRing.wallOn(CastleSide.north).center;

      expect(
        finder.canReach(
          type: UnitType.cavalry,
          side: fixture.owner,
          from: fixture.courtyard,
          to: onTheWall,
        ),
        isFalse,
        reason: 'a Cavalry has no links in its grid at all',
      );
      expect(
        finder.canReach(
          type: UnitType.infantry,
          side: fixture.owner,
          from: fixture.courtyard,
          to: onTheWall,
        ),
        isTrue,
        reason: 'an Infantry walks up a stairway',
      );
    });

    test('a spot off the map is never reachable', () {
      final fixture = campaignOneFixture();
      expect(
        fixture.finder().canReach(
          type: UnitType.infantry,
          side: fixture.attacker,
          from: fixture.outField,
          to: Offset(fixture.field.right + 200, fixture.field.center.dy),
        ),
        isFalse,
      );
    });

    test('the islands are worked out once and thrown away by invalidate', () {
      final fixture = campaignThreeFixture();
      final finder = fixture.finder();

      final first = finder.islandsFor(
        type: UnitType.infantry,
        side: fixture.attacker,
      );
      expect(
        finder.islandsFor(type: UnitType.archer, side: fixture.attacker),
        same(first),
        reason: 'an Archer shares the Infantry grid, so it shares its islands',
      );
      expect(
        first.islandCount,
        greaterThanOrEqualTo(2),
        reason: 'the castle really does cut the map into separate patches',
      );

      finder.invalidate();
      expect(
        finder.islandsFor(type: UnitType.infantry, side: fixture.attacker),
        isNot(same(first)),
        reason: 'invalidate throws the islands away with the grids',
      );
    });

    test('a wall coming down joins two islands into one', () {
      final fixture = campaignTwoFixture();
      final finder = fixture.finder();
      final grid = finder.gridFor(
        type: UnitType.infantry,
        side: fixture.attacker,
      );
      final out = grid.cellFor(PathLayer.ground, fixture.outField);
      final inside = grid.cellFor(PathLayer.ground, fixture.courtyard);

      expect(
        finder
            .islandsFor(type: UnitType.infantry, side: fixture.attacker)
            .sameIsland(out, inside),
        isFalse,
        reason: 'inside and outside are two separate patches',
      );

      fixture.parts.destroy(fixture.westWall);
      finder.invalidate();
      expect(
        finder
            .islandsFor(type: UnitType.infantry, side: fixture.attacker)
            .sameIsland(out, inside),
        isTrue,
        reason: 'the hole joins them up',
      );
    });
  });

  group('12. settling for the closest spot keeps to the goal\'s own layer', () {
    test('a unit on a wall sent to blocked ground comes down, not along', () {
      final fixture = campaignThreeFixture();
      final finder = fixture.finder();
      final grid = finder.gridFor(type: UnitType.infantry, side: fixture.owner);
      final southWall = fixture.outerRing.wallOn(CastleSide.south);
      final onTheWestWall = Offset(
        fixture.outerRing.wallOn(CastleSide.west).center.dx,
        southWall.top - 18,
      );
      final buried = Offset(onTheWestWall.dx + 105, southWall.top - 4);
      expect(
        grid.isWalkable(grid.cellFor(PathLayer.ground, buried)),
        isFalse,
        reason: 'the spot really is inside the stone',
      );

      final route = finder.routeFor(
        type: UnitType.infantry,
        side: fixture.owner,
        from: onTheWestWall,
        to: buried,
      );

      expect(route.reachedGoal, isFalse, reason: 'it cannot get there');
      expect(route.points, isNotEmpty, reason: 'but it does go somewhere');
      expect(
        grid.isOnWallTop(route.points.last),
        isFalse,
        reason: 'and what it settles for is on the GROUND, not on the stone',
      );
    });

    test('but a climb with no way up still settles for the ground', () {
      final fixture = campaignTwoFixture();
      final route = fixture.finder().routeFor(
        type: UnitType.infantry,
        side: fixture.attacker,
        from: fixture.outField,
        to: fixture.outerRing.wallOn(CastleSide.west).center,
      );

      expect(route.reachedGoal, isFalse);
      expect(route.usesWallTop, isFalse, reason: 'it never got on the stone');
      expect(route.points, isNotEmpty, reason: 'it walked up to the wall');
    });
  });
}
