import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/battle/wall_route.dart';

import 'test_helpers.dart';

const CastlePart westWall = CastlePart.wall(ring: 0, side: CastleSide.west);
const CastlePart westGate = CastlePart.gate(ring: 0, side: CastleSide.west);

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
  random: const FixedRandom(doubleValue: 1),
);

List<Offset> run(BattleState battle, double seconds, {BattleUnit? watch}) {
  final path = <Offset>[];
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (watch != null) {
      path.add(watch.position);
    }
    if (battle.isStopped) {
      break;
    }
  }
  return path;
}

Castle get castle => BattleField.defenderCastle;
WallTopLoop get loop => WallTopLoop.of(castle.outerRing);

void report(String situation, String what) {
  // ignore: avoid_print
  print('PLAY-TEST $situation: $what');
}

void main() {
  group('1. a move order across the map, around a wall', () {
    test('it walks round the castle instead of stopping at the stone', () {
      final infantry = soldier(UnitType.infantry, const Offset(900, 62));
      final battle = battleWith(<BattleUnit>[infantry]);
      const sentTo = Offset(900, 292);

      battle.orderMove(infantry, sentTo);
      final path = run(battle, 120, watch: infantry);

      expect(infantry.position, sentTo, reason: 'it got all the way there');
      for (final at in path) {
        expect(
          rectHoldsPoint(castle.footprint, at),
          isFalse,
          reason: '$at is inside the castle',
        );
      }
      final wentWest = path.any((at) => at.dx < castle.footprint.left);
      expect(wentWest, isTrue, reason: 'it rounded the west end');
      report(
        '1 move around a wall',
        'walked ${path.length} frames from (900,62) to $sentTo, round the '
            'west end of the castle, never once on the footprint',
      );
    });
  });

  group('2. Infantry climbing a stairway and walking down again', () {
    test('up onto the wall, then back down into the yard', () {
      final stairway = castle.outerRing.stairways.first;
      final defender = soldier(
        UnitType.infantry,
        castle.courtyard.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        defender,
      ], playerSide: BattleRole.defense);
      final onTheWall = loop.nearestOn(
        Offset(castle.footprint.left, castle.footprint.center.dy),
      );

      battle.orderMove(defender, onTheWall);
      expect(defender.isClimbing, isTrue, reason: 'the route goes up');
      final up = run(battle, 120, watch: defender);
      expect(defender.position, onTheWall);
      final usedTheSteps = up.any(
        (at) => (at - stairway.centre).distance <= pathCellSize * 2,
      );
      expect(usedTheSteps, isTrue, reason: 'by way of the steps');

      final yard = castle.courtyard.center;
      battle.orderMove(defender, yard);
      run(battle, 120, watch: defender);

      expect(defender.position, yard, reason: 'it came back down');
      expect(defender.isClimbing, isFalse, reason: 'the climb is finished');
      report(
        '2 stairway up and down',
        'climbed from the yard to $onTheWall by the steps at '
            '${stairway.centre}, then walked back down to the yard',
      );
    });
  });

  group('3. a Ladder carrier scales a wall, then a second unit uses it', () {
    test('the Ladder goes up and the next unit climbs it', () {
      final carrier = soldier(
        UnitType.infantry,
        Offset(700, frontWallSpot.dy),
        ladders: 1,
      );
      final second = soldier(UnitType.archer, const Offset(640, 120));
      final battle = battleWith(<BattleUnit>[carrier, second]);

      expect(battle.orderRaiseLadder(carrier, westWall), isTrue);
      run(battle, 40);

      expect(carrier.laddersCarried, 0, reason: 'the Ladder went up');
      final ladder = battle.units.firstWhere((unit) => unit.isRaisedLadder);

      final spot = loop.nearestOn(ladder.position);
      expect(battle.orderAt(second, spot), isTrue);
      expect(second.isClimbing, isTrue);
      final path = run(battle, 160, watch: second);

      expectNearSpot(
        second.position,
        spot,
        reason: 'the second unit got up onto the wall',
      );
      expect(
        path.any((at) => (at - ladder.position).distance <= pathCellSize * 2),
        isTrue,
        reason: 'by way of the Ladder',
      );
      report(
        '3 Ladder scaled then reused',
        'the carrier raised its Ladder at ${ladder.position}; the Archer '
            'then walked to it and climbed onto the wall at '
            '${second.position}',
      );
    });
  });

  group('4. Cavalry and Onager sent at a wall', () {
    test('they stop on reachable ground, never on the stone', () {
      for (final type in <UnitType>[UnitType.cavalry, UnitType.onager]) {
        final unit = soldier(type, Offset(700, frontWallSpot.dy));
        final battle = battleWith(<BattleUnit>[unit]);
        final onTheStone = Offset(frontWallStone.center.dx, frontWallSpot.dy);

        expect(battle.orderAt(unit, onTheStone), isTrue);
        expect(unit.isClimbing, isFalse, reason: '${type.name} never climbs');
        run(battle, 90);

        expect(
          battle.castleParts.partUnder(unit.position),
          isNull,
          reason: '${type.name} ended up on masonry: ${unit.position}',
        );
        expect(
          unit.position.dx,
          lessThan(frontWallStone.left),
          reason: '${type.name} stayed outside the wall',
        );
        report(
          '4 ${type.name} sent at a wall',
          '${type == UnitType.onager ? "attack order, so it walked to its "
                        "firing spot" : "move order, so it walked to the nearest "
                        "ground"} at ${unit.position}, '
              '${(frontWallStone.left - unit.position.dx).toStringAsFixed(1)} '
              'px clear of the stone, and never on the wall',
        );
      }
    });
  });

  group('5. an intact enemy gate blocks, a destroyed one does not', () {
    test('shut it cannot get in; broken it walks straight through', () {
      final y = frontGateway.center.dy;
      final infantry = soldier(UnitType.infantry, Offset(700, y));
      final battle = battleWith(<BattleUnit>[infantry]);
      final inside = Offset(castle.courtyard.left + 40, y);

      battle.orderMove(infantry, inside);
      run(battle, 90);
      final blockedAt = infantry.position;
      expect(
        rectHoldsPoint(castle.courtyard, blockedAt),
        isFalse,
        reason: 'the shut gate keeps it out',
      );

      expect(battle.destroyCastlePart(westGate), isTrue);
      battle.orderMove(infantry, inside);
      run(battle, 120);

      expect(infantry.position, inside, reason: 'in through the broken gate');
      report(
        '5 intact then broken gate',
        'with the gate shut it got as far as $blockedAt and no further; '
            'once broken it walked through to $inside',
      );
    });
  });

  group('6. an order given while paused', () {
    test('nothing moves until Resume, and then it goes', () {
      final infantry = soldier(UnitType.infantry, const Offset(300, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      const sentTo = Offset(600, 150);

      battle.pause();
      expect(battle.orderMove(infantry, sentTo), isTrue);
      expect(
        infantry.hasOrder,
        isTrue,
        reason: 'the route is worked out while paused',
      );
      final routed = <Offset>[...infantry.waypoints, infantry.target!];

      run(battle, 20);
      expect(
        infantry.position,
        const Offset(300, 150),
        reason: 'it has not budged',
      );

      battle.resume();
      run(battle, 40);

      expect(infantry.position, sentTo);
      report(
        '6 order while paused',
        'the route (${routed.length} legs) was worked out while paused and '
            'the unit did not move at all until Resume, then walked to '
            '$sentTo',
      );
    });
  });

  group('7. Stop clears the route', () {
    test('the waypoints and the target go at once', () {
      final infantry = soldier(UnitType.infantry, const Offset(900, 62));
      final battle = battleWith(<BattleUnit>[infantry]);

      battle.orderMove(infantry, const Offset(900, 292));
      run(battle, 5);
      final partWay = infantry.position;
      expect(infantry.hasOrder, isTrue);
      expect(infantry.waypoints, isNotEmpty, reason: 'a route round the end');

      expect(battle.select(infantry), isTrue);
      expect(battle.stopSelected(), isTrue);

      expect(infantry.target, isNull, reason: 'the target went');
      expect(infantry.waypoints, isEmpty, reason: 'and every leg with it');
      expect(infantry.isClimbing, isFalse);

      run(battle, 20);
      expect(infantry.position, partWay, reason: 'it stayed put');
      report(
        '7 Stop clears the route',
        'stopped part way at $partWay with its legs and target cleared the '
            'same instant, and it had not moved 20 s later',
      );
    });
  });

  group('8. the castle changing under a walking unit', () {
    test('a wall coming down re-routes whoever is walking', () {
      final infantry = soldier(
        UnitType.infantry,
        Offset(300, frontWallSpot.dy),
      );
      final battle = battleWith(<BattleUnit>[infantry]);
      final inside = Offset(castle.courtyard.left + 40, frontWallSpot.dy);

      battle.orderMove(infantry, inside);
      final shutRoute = <Offset>[...infantry.waypoints, infantry.target!];
      run(battle, 5);

      expect(battle.destroyCastlePart(westWall), isTrue);
      final openRoute = <Offset>[...infantry.waypoints, infantry.target!];

      expect(
        openRoute,
        isNot(shutRoute),
        reason: 'the breach gave it a different way',
      );
      run(battle, 120);
      expect(infantry.position, inside, reason: 'and it got in');
      report(
        '8 wall destroyed mid-route',
        'the route changed from ${shutRoute.length} legs ending '
            '${shutRoute.last} to ${openRoute.length} ending '
            '${openRoute.last}, and the unit then walked in to $inside',
      );
    });

    test('a Ladder going up re-routes a unit already walking', () {
      final carrier = soldier(
        UnitType.infantry,
        Offset(frontWallStone.left - 20, frontWallSpot.dy),
        ladders: 1,
      );
      final climber = soldier(UnitType.archer, const Offset(600, 120));
      final battle = battleWith(<BattleUnit>[carrier, climber]);
      final spot = loop.nearestOn(
        Offset(frontWallStone.center.dx, frontWallSpot.dy),
      );

      battle.orderAt(climber, spot);
      expect(climber.isClimbing, isFalse, reason: 'nothing to climb yet');
      final settledFor = climber.target;
      expect(
        settledFor,
        isNot(spot),
        reason: 'it had to settle for somewhere short of the wall top',
      );

      expect(battle.orderRaiseLadder(carrier, westWall), isTrue);
      var raisedAt = 0.0;
      for (var t = 0.1; t <= 40; t += 0.1) {
        battle.tick(0.1);
        if (carrier.laddersCarried == 0) {
          raisedAt = t;
          break;
        }
      }
      expect(raisedAt, greaterThan(0), reason: 'the Ladder went up');

      expect(
        climber.isClimbing,
        isTrue,
        reason: 'the new Ladder gave it a way up, there and then',
      );
      expect(
        climber.orderedTo,
        spot,
        reason: 'and it is still aimed where it was sent',
      );

      run(battle, 160);
      expectNearSpot(climber.position, spot, reason: 'up on the wall');
      report(
        '8b Ladder raised mid-route',
        'an Archer walking at the wall with no way up had settled for '
            '$settledFor; the Ladder went up at '
            '${raisedAt.toStringAsFixed(1)}s, it was re-routed into a climb '
            'that instant, and it finished on the wall at '
            '${climber.position}',
      );
    });
  });

  group('9. the rules that must not have changed', () {
    test('an attack order out of range walks into range, then fires', () {
      final archer = soldier(UnitType.archer, const Offset(200, 150));
      final enemy = soldier(
        UnitType.infantry,
        const Offset(600, 150),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, enemy]);

      expect(battle.orderAttackUnit(archer, enemy), isTrue);
      expect(archer.hasOrder, isTrue, reason: 'it walks into range first');
      expect(
        archer.canFireNow,
        isFalse,
        reason: 'a ranged unit holds its fire while it walks',
      );

      run(battle, 60);

      expect(archer.isStandingStill, isTrue, reason: 'it arrived');
      expect(archer.canFireNow, isTrue, reason: 'and only now can it fire');
      final away = (enemy.position - archer.position).distance;
      expect(
        away,
        lessThanOrEqualTo(attackRangeOf(UnitType.archer).furthest),
        reason: 'inside its reach',
      );
      report(
        '9 attack order out of range',
        'the Archer walked to ${away.toStringAsFixed(1)} px from its target '
            '(reach ${attackRangeOf(UnitType.archer).furthest}) and only '
            'opened fire once it had stopped',
      );
    });

    test('an Onager still walks at 0.6 of the speed', () {
      final onager = soldier(UnitType.onager, const Offset(100, 150));
      final infantry = soldier(UnitType.infantry, const Offset(100, 200));
      final battle = battleWith(<BattleUnit>[onager, infantry]);
      battle.orderMove(onager, const Offset(700, 150));
      battle.orderMove(infantry, const Offset(700, 200));

      run(battle, 5);

      final onagerWent = onager.position.dx - 100;
      final infantryWent = infantry.position.dx - 100;
      expect(onagerWent / infantryWent, closeTo(onagerSpeedMultiplier, 0.01));
      report(
        '9b Onager speed',
        'in 5 s the Onager covered ${onagerWent.toStringAsFixed(1)} px to '
            'the Infantry\'s ${infantryWent.toStringAsFixed(1)}, a ratio of '
            '${(onagerWent / infantryWent).toStringAsFixed(2)}',
      );
    });

    test('every leg of a routed walk stays on the map', () {
      final infantry = soldier(UnitType.infantry, const Offset(900, 62));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(900, 292));

      final path = run(battle, 120, watch: infantry);

      for (final at in path) {
        expect(rectHoldsPoint(BattleField.whole, at), isTrue, reason: '$at');
      }
    });

    test('a unit with no order stays exactly where it is', () {
      final infantry = soldier(UnitType.infantry, const Offset(400, 150));
      final battle = battleWith(<BattleUnit>[infantry]);

      run(battle, 30);

      expect(infantry.position, const Offset(400, 150));
      expect(infantry.secondsWithoutProgress, 0, reason: 'not counted stuck');
    });

    test('routes are NOT worked out again every frame', () {
      final infantry = soldier(UnitType.infantry, const Offset(900, 62));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(900, 292));
      expect(battle.pathFinder.gridsBuilt, 1);

      run(battle, 30);

      expect(
        battle.pathFinder.gridsBuilt,
        1,
        reason: 'the same grid all the way through: nothing rebuilt per frame',
      );
    });
  });

  group('10. a unit that cannot get anywhere stops cleanly', () {
    test('it gives up after pathStuckSeconds and does not jitter', () {
      final infantry = soldier(
        UnitType.infantry,
        Offset(700, frontWallSpot.dy),
      );
      final battle = battleWith(<BattleUnit>[infantry]);
      infantry.target = Offset(1000, frontWallSpot.dy);

      run(battle, 60);
      final restingAt = infantry.position;
      run(battle, 10);

      expect(infantry.hasOrder, isFalse, reason: 'it gave up');
      expect(infantry.position, restingAt, reason: 'and stopped dead');
      expect(pathStuckSeconds, 3);
      report(
        '10 stuck guard',
        'a unit aimed through a wall walked up to the stone and stopped '
            'cleanly at $restingAt; no jitter after that',
      );
    });
  });
}
