import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/attacker_ai_config.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/defender_ai_config.dart';
import 'package:nha_hau_le/battle/defender_tactics.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/wall_posts.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

void report(String situation, String what) {
  // ignore: avoid_print
  print('PLAY-TEST $situation: $what');
}

BattleUnit mine(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
  health: health,
);

BattleUnit theirs(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
  health: health,
);

BattleState assaultOn(int campaign, List<BattleUnit> units) => BattleState(
  units: <BattleUnit>[...units],
  startingSeconds: 900,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

void run(BattleState battle, double seconds) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (battle.isStopped) {
      return;
    }
  }
}

Castle get castle => BattleField.defenderCastle;
CastleRing get outerRing => castle.rings.first;
Rect get bailey => outerRing.interior;
CastlePart get frontWall => CastlePart.wall(ring: 0, side: attackerComesFrom);
CastlePart get frontGate => CastlePart.gate(ring: 0, side: attackerComesFrom);
CastlePart get southWall =>
    const CastlePart.wall(ring: 0, side: CastleSide.south);
CastlePart get innerGate =>
    const CastlePart.gate(ring: 1, side: CastleSide.west);

Offset outField(double y) => Offset(castle.footprint.left - 180, y);

double awayFrom(BattleState battle, CastlePart part, BattleUnit unit) =>
    (unit.position - battle.castleParts.rectOf(part)!.center).distance;

bool onAWall(BattleState battle, BattleUnit unit) {
  final under = battle.castleParts.partUnder(unit.position);
  return under != null && under.isWall;
}

({BattleState battle, List<BattleUnit> archers, List<BattleUnit> coming})
besieged({
  int archers = 4,
  int foot = 3,
  int chargers = 2,
  CastlePart? breach,
}) {
  final hole = breach ?? frontGate;
  final spare = theirs(
    UnitType.infantry,
    Offset(BattleField.whole.left + 20, BattleField.whole.bottom - 20),
  );
  final garrison = <BattleUnit>[
    for (var i = 0; i < archers; i++)
      mine(UnitType.archer, Offset(bailey.left + 60, 150.0 + i * 36)),
  ];
  final line = <BattleUnit>[
    for (var i = 0; i < foot; i++)
      mine(UnitType.infantry, Offset(bailey.left + 120, 200.0 + i * 30)),
  ];
  final battle = assaultOn(3, <BattleUnit>[...garrison, ...line, spare]);
  battle.destroyCastlePart(hole);
  final stone = battle.castleParts.rectOf(hole)!;
  final coming = <BattleUnit>[
    for (var i = 0; i < chargers; i++)
      theirs(UnitType.infantry, stone.center - Offset(40, 20.0 - i * 20)),
  ];
  battle.units.addAll(coming);
  return (battle: battle, archers: garrison, coming: coming);
}

void main() {
  setUp(() {
    currentCampaign = 3;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('the sums, on their own', () {
    test('as many as fit: 3 of 4 rounded down, never below half', () {
      expect(breachWallArcherNumerator, 3);
      expect(breachWallArcherDenominator, 4);
      int up(int archers, {int room = 4}) =>
          archersOntoTheWalls(archers: archers, spotsAvailable: room);

      expect(up(4), 3, reason: 'the stage\'s own example: 3 up, 1 down');
      expect(up(5), 3, reason: '3.75 rounded down');
      expect(up(6), 4, reason: 'and 4 of 6, as DECISIONS records');
      expect(up(2), 1, reason: 'one up, one down');
      expect(up(1), 1, reason: 'half of one, rounded up');
      expect(up(0), 0);
    });

    test('the room on the walls caps it, and can beat the half', () {
      expect(
        archersOntoTheWalls(archers: 8, spotsAvailable: 4),
        4,
        reason: 'six would fit the three-quarters rule but there are 4 spots',
      );
      expect(
        archersOntoTheWalls(archers: 10, spotsAvailable: 4),
        4,
        reason:
            'half of ten is 5 and there is nowhere for the fifth to '
            'stand, so the room wins',
      );
      expect(archersOntoTheWalls(archers: 4, spotsAvailable: 0), 0);
    });

    test('the band is 56 to 140, which is 40% of an Archer\'s reach', () {
      expect(breachArcherBandFloorFraction, 0.40);
      expect(breachArcherFurthest, aiFiringRangeOf(UnitType.archer));
      expect(breachArcherFurthest, 140);
      expect(breachArcherNearest, closeTo(56, 0.001));
      expect(
        breachArcherNearest,
        greaterThan(archerCloseQuartersRange),
        reason: 'so a breach Archer is always drawn shooting, not scuffling',
      );
    });

    test('a spot outside the band is pulled onto it', () {
      const target = Offset(100, 100);
      Offset onto(Offset spot) => ontoShootingBand(
        spot: spot,
        target: target,
        nearest: 56,
        furthest: 140,
      );

      expect(onto(const Offset(200, 100)), const Offset(200, 100));
      expect(
        (onto(const Offset(110, 100)) - target).distance,
        closeTo(56, 0.001),
        reason: 'too close is pushed out to the floor',
      );
      expect(
        (onto(const Offset(400, 100)) - target).distance,
        closeTo(140, 0.001),
        reason: 'too far is pulled in to the reach',
      );
      expect(
        isInsideShootingBand(
          spot: const Offset(200, 100),
          target: target,
          nearest: 56,
          furthest: 140,
        ),
        isTrue,
      );
    });
  });

  group('1. a breach with 4 Archers: 3 go up, 1 stays down', () {
    test('three climb onto intact walls and one holds the courtyard', () {
      final game = besieged();
      run(game.battle, 60);
      final ai = game.battle.defenderAi!;

      expect(ai.archerBreach, frontGate, reason: 'covering the hole');
      expect(ai.wallArchers, hasLength(3));
      expect(ai.courtyardArchers, hasLength(1));
      final up = game.archers
          .where((unit) => ai.wallArchers.contains(unit.id))
          .toList();
      final down = game.archers
          .where((unit) => ai.courtyardArchers.contains(unit.id))
          .toList();
      expect(
        up.every((unit) => onAWall(game.battle, unit)),
        isTrue,
        reason: 'the three really are standing on masonry',
      );
      expect(
        down.every((unit) => !onAWall(game.battle, unit)),
        isTrue,
        reason: 'and the fourth is on the ground',
      );
      expect(
        down.single.position,
        isNot(game.archers.last.position),
        reason: 'it moved to a post rather than standing where it started',
      );
      report(
        '1 (4 Archers)',
        '${up.length} climbed onto walls at '
            '${up.map((u) => '(${u.position.dx.round()}, '
                '${u.position.dy.round()})').join(', ')} '
            'and ${down.length} held the courtyard at '
            '(${down.single.position.dx.round()}, '
            '${down.single.position.dy.round()})',
      );
    });
  });

  group('2. a breach with 5 Archers: 3 up, 2 down', () {
    test('and no more than a wall section holds', () {
      final game = besieged(archers: 5);
      run(game.battle, 60);
      final ai = game.battle.defenderAi!;

      expect(ai.wallArchers, hasLength(3), reason: '3.75 rounded down');
      expect(ai.courtyardArchers, hasLength(2));

      final perWall = <CastlePart, int>{};
      for (final unit in game.archers.where(
        (unit) => ai.wallArchers.contains(unit.id),
      )) {
        final under = game.battle.castleParts.partUnder(unit.position)!;
        perWall[under] = (perWall[under] ?? 0) + 1;
      }
      for (final entry in perWall.entries) {
        expect(
          entry.value,
          lessThanOrEqualTo(wallArcherCapacity),
          reason: '${entry.key} is over its capacity',
        );
      }
      report(
        '2 (5 Archers)',
        '3 up and 2 down; the three on the walls are spread over '
            '${perWall.length} section(s) — '
            '${perWall.entries.map((e) => '${e.key}: ${e.value}').join(', ')} '
            '— against a capacity of $wallArcherCapacity each',
      );
    });
  });

  group('3. the nearest intact sections, and a failing one skipped', () {
    test('a section at 30% health is never used', () {
      final game = besieged(archers: 4);
      for (var i = 0; i < 4; i++) {
        game.battle.castleParts.hitWall(southWall);
      }
      run(game.battle, 1);
      expect(game.battle.defenderAi!.abandonedWalls, contains(southWall));

      run(game.battle, 80);
      final ai = game.battle.defenderAi!;
      final up = game.archers
          .where((unit) => ai.wallArchers.contains(unit.id))
          .toList();
      final sections = <CastlePart>{
        for (final unit in up)
          game.battle.castleParts.partUnder(unit.position)!,
      };

      expect(up, isNotEmpty, reason: 'some still went up');
      expect(
        sections,
        isNot(contains(southWall)),
        reason: 'the failing section was skipped',
      );
      report(
        '3a (a failing section)',
        'with the south wall down to 20% the ${up.length} wall Archers used '
            '${sections.join(' and ')} instead',
      );
    });

    test('the sections chosen are the nearest intact ones', () {
      final game = besieged(archers: 4);
      run(game.battle, 60);
      final parts = game.battle.castleParts;
      final target = parts.rectOf(frontGate)!.center;
      final ai = game.battle.defenderAi!;
      final used = <CastlePart>{
        for (final unit in game.archers)
          if (ai.wallArchers.contains(unit.id)) parts.partUnder(unit.position)!,
      };

      final usedAway = used
          .map((wall) => distanceToRect(parts.rectOf(wall)!, target))
          .reduce((a, b) => a > b ? a : b);
      final leftOver = <CastlePart, double>{};
      for (final wall in parts.wallSections) {
        if (used.contains(wall) ||
            parts.isDestroyed(wall) ||
            ai.abandonedWalls.contains(wall)) {
          continue;
        }
        final away = distanceToRect(parts.rectOf(wall)!, target);
        leftOver[wall] = away;
        expect(
          away,
          greaterThanOrEqualTo(usedAway),
          reason: '$wall is nearer than one that was used',
        );
      }
      expect(leftOver, isNotEmpty, reason: 'there were sections to reject');
      report(
        '3b (nearest first)',
        'they used ${used.join(' and ')}, ${usedAway.round()} px from the '
            'hole; the ${leftOver.length} intact sections left over are all '
            'further off (${leftOver.values.map((away) => away.round()).join(', ')} px)',
      );
    });

    test('and the spots come back nearest-section-first', () {
      currentCampaign = 3;
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.archer, bailey.center),
      ]);
      final parts = battle.castleParts;
      final holes = <CastlePart>[frontGate, southWall, innerGate, frontWall];

      for (final hole in holes) {
        if (parts.rectOf(hole) == null || parts.isDestroyed(hole)) {
          continue;
        }
        parts.destroy(hole);
        final target = parts.rectOf(hole)!.center;
        final posts = wallPostsForBreach(
          parts: parts,
          breach: hole,
          abandoned: <CastlePart>{},
          capacityPerWall: wallArcherCapacity,
          nearest: breachArcherNearest,
          furthest: breachArcherFurthest,
          endGap: wallArcherEndGap,
          spacing: breachWallArcherSpacing,
        );
        var furthestSoFar = -1.0;
        final seen = <CastlePart>{};
        for (final post in posts) {
          final away = distanceToRect(parts.rectOf(post.wall)!, target);
          if (seen.add(post.wall)) {
            expect(
              away,
              greaterThanOrEqualTo(furthestSoFar),
              reason: 'posts on $hole went back to a nearer section',
            );
            furthestSoFar = away;
          }
        }
        report(
          '3c (ordering)',
          'a hole at $hole gives ${posts.length} spots over '
              '${seen.length} section(s), nearest first',
        );
      }
    });

    test('no intact section with a valid spot means they all stay down', () {
      final game = besieged(archers: 4, breach: frontWall);
      run(game.battle, 90);
      final ai = game.battle.defenderAi!;

      expect(ai.archerBreach, frontWall);
      expect(ai.wallArchers, isEmpty, reason: 'nowhere worth standing');
      expect(ai.courtyardArchers, hasLength(4), reason: 'so all four are down');
      for (final unit in game.archers.where((unit) => !unit.hasOrder)) {
        expect(onAWall(game.battle, unit), isFalse);
        expect(
          awayFrom(game.battle, frontWall, unit),
          inInclusiveRange(breachArcherNearest - 1, breachArcherFurthest + 1),
        );
      }
      report(
        '3d (no usable wall)',
        'with the whole west wall gone no intact section had a spot inside '
            'the band, so all 4 Archers held the courtyard',
      );
    });
  });

  group('4. nobody stands outside the 56-140 band', () {
    test('every Archer, on a wall or on the ground', () {
      for (final howMany in <int>[2, 4, 5, 6]) {
        final game = besieged(archers: howMany);
        run(game.battle, 90);
        final ai = game.battle.defenderAi!;
        final posted = game.archers
            .where(
              (unit) =>
                  ai.wallArchers.contains(unit.id) ||
                  ai.courtyardArchers.contains(unit.id),
            )
            .where((unit) => !unit.hasOrder)
            .toList();
        expect(posted, isNotEmpty, reason: '$howMany Archers settled');
        for (final unit in posted) {
          final away = awayFrom(game.battle, frontGate, unit);
          expect(
            away,
            greaterThanOrEqualTo(breachArcherNearest - 1),
            reason: 'with $howMany Archers, one stood too close',
          );
          expect(
            away,
            lessThanOrEqualTo(breachArcherFurthest + 1),
            reason: 'with $howMany Archers, one stood too far to shoot',
          );
        }
        report(
          '4 (the band)',
          'with $howMany Archers the settled ones stood '
              '${posted.map((u) => awayFrom(game.battle, frontGate, u).round()).join(', ')} '
              'px from the hole — all inside 56-140',
        );
      }
    });

    test('and a courtyard spot that would fall outside it is pulled in', () {
      final game = besieged(archers: 8);
      run(game.battle, 120);
      final ai = game.battle.defenderAi!;
      final down = game.archers
          .where((unit) => ai.courtyardArchers.contains(unit.id))
          .where((unit) => !unit.hasOrder)
          .toList();
      expect(down, isNotEmpty);
      for (final unit in down) {
        expect(
          awayFrom(game.battle, frontGate, unit),
          lessThanOrEqualTo(breachArcherFurthest + 1),
        );
      }
      report(
        '4b (a long courtyard line)',
        '${down.length} courtyard Archers, the furthest '
            '${down.map((u) => awayFrom(game.battle, frontGate, u)).reduce((a, b) => a > b ? a : b).round()} '
            'px from the hole',
      );
    });
  });

  group('5. a courtyard Archer joins the sortie, and comes back', () {
    test('out after a player Onager, then home to its courtyard post', () {
      final game = besieged(archers: 4, foot: 6);
      for (var i = 0; i < 2; i++) {
        game.battle.units.add(
          mine(UnitType.cavalry, Offset(bailey.right - 60, 200.0 + i * 40)),
        );
      }
      final onager = theirs(
        UnitType.onager,
        Offset(BattleField.whole.left + 80, 238),
      );
      game.battle.units.add(onager);
      run(game.battle, 60);
      final ai = game.battle.defenderAi!;

      expect(ai.sortieGroup, hasLength(sortiePartySize));
      final sortieArcher = game.archers
          .where((unit) => ai.sortieGroup.contains(unit.id))
          .toList();
      expect(
        sortieArcher,
        hasLength(1),
        reason: 'one of the garrison Archers went',
      );
      expect(
        ai.wallArchers,
        isNot(contains(sortieArcher.single.id)),
        reason: 'and it came off the courtyard, not off a wall',
      );
      report(
        '5a (the sortie)',
        'Archer ${sortieArcher.single.id} left the courtyard for the sortie '
            'while ${ai.wallArchers.length} stayed on the walls',
      );

      onager.health = 0;
      run(game.battle, 1);
      run(game.battle, 200);

      expect(ai.sortieGroup, isEmpty, reason: 'the sortie is finished with');
      final back = game.battle.unitById(sortieArcher.single.id);
      expect(back, isNotNull, reason: 'it survived');
      expect(
        ai.courtyardArchers.contains(back!.id) ||
            ai.wallArchers.contains(back.id),
        isTrue,
        reason: 'it has a breach post again',
      );
      expect(
        awayFrom(game.battle, frontGate, back),
        lessThanOrEqualTo(breachArcherFurthest + 1),
        reason: 'and it is back inside the band of the hole',
      );
      report(
        '5b (and home again)',
        'with no player Onager outside, it returned to '
            '(${back.position.dx.round()}, ${back.position.dy.round()}), '
            '${awayFrom(game.battle, frontGate, back).round()} px from the '
            'hole',
      );
    });
  });

  group('6 and 7. no give-ground, and a post held to the death', () {
    test('a courtyard Archer with an enemy on it does not step back', () {
      final game = besieged(archers: 2, foot: 0, chargers: 0);
      run(game.battle, 60);
      final ai = game.battle.defenderAi!;
      final down = game.archers
          .where((unit) => ai.courtyardArchers.contains(unit.id))
          .single;
      final post = down.position;

      final bully = theirs(UnitType.cavalry, post + const Offset(20, 0));
      game.battle.units.add(bully);
      run(game.battle, 5);

      expect(
        down.position,
        post,
        reason: 'it held its ground instead of giving it',
      );
      expect(
        down.health,
        lessThan(fullHealth),
        reason: 'and it is being cut at where it stands',
      );
      report(
        '6 (no step-back)',
        'with an enemy 20 px away the courtyard Archer stayed on '
            '(${post.dx.round()}, ${post.dy.round()}) and took '
            '${(fullHealth - down.health).round()} damage',
      );

      run(game.battle, 120);
      expect(down.isAlive, isFalse, reason: 'and it died on its post');
      report(
        '7 (it dies there)',
        'it was killed on its post rather than retreating — the intended '
            'cost of defending actively',
      );
    });
  });

  group('8. the priority order when units are scarce', () {
    test('the hold line is filled before the sortie or the flank', () {
      final game = besieged(archers: 2, foot: 3, chargers: 3);
      game.battle.units.add(
        theirs(UnitType.onager, Offset(BattleField.whole.left + 80, 238)),
      );
      final ai = game.battle.defenderAi!;
      var lineWas = <int>{};
      var flankWas = <int>{};
      var sortieWas = <int>{};
      CastlePart? heldWas;
      for (var at = 0.0; at < 60; at += 0.1) {
        game.battle.tick(0.1);
        if (ai.holdLine.length >= breachHoldLine && ai.breachHeld != null) {
          heldWas = ai.breachHeld;
          lineWas = ai.holdLine;
          flankWas = ai.flankGroup;
          sortieWas = ai.sortieGroup;
          break;
        }
      }

      expect(heldWas, frontGate, reason: 'the line is at the hole');
      expect(lineWas, hasLength(breachHoldLine));
      expect(flankWas, isEmpty, reason: 'no melee was spared for a flank');
      for (final id in lineWas) {
        expect(
          sortieWas,
          isNot(contains(id)),
          reason: 'the line was never stripped for the sortie',
        );
        expect(flankWas, isNot(contains(id)));
      }
      report(
        '8 (priority)',
        'with $breachHoldLine melee and a player Onager outside, the hold '
            'line kept all ${lineWas.length} of them; the flank got '
            '${flankWas.length} and no unit is in two groups',
      );
    });
  });

  group('9. the cases you asked about', () {
    test('two breaches at once: they cover the one being charged', () {
      final game = besieged(archers: 4, chargers: 3);
      game.battle.destroyCastlePart(southWall);
      final ai = game.battle.defenderAi!;
      CastlePart? heldWas;
      CastlePart? coveredWas;
      for (var at = 0.0; at < 60; at += 0.1) {
        game.battle.tick(0.1);
        if (ai.breachHeld != null) {
          heldWas = ai.breachHeld;
          coveredWas = ai.archerBreach;
        }
      }

      expect(heldWas, frontGate, reason: 'the line holds the charged one');
      expect(
        coveredWas,
        frontGate,
        reason: 'and the Archers cover the same hole, not the quiet one',
      );
      report(
        '9a (two breaches)',
        'with the west gate charged and the south wall also open, both the '
            'line and the Archers covered $coveredWas',
      );
    });

    test('a breach in the INNER wall is covered the same way', () {
      final game = besieged(archers: 4, breach: innerGate);
      run(game.battle, 90);
      final ai = game.battle.defenderAi!;

      expect(ai.archerBreach, innerGate);
      expect(ai.wallArchers, isNotEmpty, reason: 'some went up');
      final posted = game.archers
          .where(
            (unit) =>
                ai.wallArchers.contains(unit.id) ||
                ai.courtyardArchers.contains(unit.id),
          )
          .where((unit) => !unit.hasOrder);
      for (final unit in posted) {
        expect(
          awayFrom(game.battle, innerGate, unit),
          inInclusiveRange(breachArcherNearest - 1, breachArcherFurthest + 1),
        );
      }
      report(
        '9b (the inner wall)',
        'the inner gate was breached and ${ai.wallArchers.length} Archers '
            'went up with ${ai.courtyardArchers.length} down, all within '
            '56-140 of it',
      );
    });

    test('Archers lost in the fight: the posts are refilled', () {
      final game = besieged(archers: 4);
      run(game.battle, 60);
      final ai = game.battle.defenderAi!;
      expect(ai.wallArchers, hasLength(3));
      final wasUp = ai.wallArchers.toList();

      game.battle.unitById(wasUp.first)!.health = 0;
      run(game.battle, 60);

      expect(
        ai.wallArchers,
        hasLength(2),
        reason: 'three of the remaining three, rounded down, is 2',
      );
      expect(ai.courtyardArchers, hasLength(1));
      expect(
        ai.wallArchers,
        isNot(contains(wasUp.first)),
        reason: 'the dead one is out of the group',
      );
      report(
        '9c (losses)',
        'one of the three wall Archers was killed, and the remaining three '
            'settled as ${ai.wallArchers.length} up and '
            '${ai.courtyardArchers.length} down',
      );
    });

    test(
      'a wall they are standing on fails: they leave and take new spots',
      () {
        final game = besieged(archers: 4);
        run(game.battle, 60);
        final ai = game.battle.defenderAi!;
        final standingOn = <CastlePart>{
          for (final id in ai.wallArchers)
            game.battle.castleParts.partUnder(
              game.battle.unitById(id)!.position,
            )!,
        };
        expect(standingOn, isNotEmpty);
        final failing = standingOn.first;

        for (var i = 0; i < 4; i++) {
          game.battle.castleParts.hitWall(failing);
        }
        run(game.battle, 1);
        expect(ai.abandonedWalls, contains(failing));
        run(game.battle, 120);

        for (final unit in game.archers.where((unit) => unit.isAlive)) {
          expect(
            game.battle.castleParts.partUnder(unit.position),
            isNot(failing),
            reason: 'nobody is left on the failing section',
          );
          if (!unit.hasOrder) {
            expect(
              awayFrom(game.battle, frontGate, unit),
              inInclusiveRange(
                breachArcherNearest - 1,
                breachArcherFurthest + 1,
              ),
              reason: 'and whoever settled took a valid spot',
            );
          }
        }
        report(
          '9d (a failing wall under them)',
          'with $failing down to 20% every Archer left it and the survivors '
              'settled on valid spots inside the band',
        );
      },
    );
  });

  group('10. campaigns 1 and 2 are untouched', () {
    test('neither has a garrison brain, so neither has breach Archers', () {
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        expect(hasDefensiveTactics(campaign), isFalse);

        final archers = <BattleUnit>[
          for (var i = 0; i < 4; i++)
            mine(UnitType.archer, Offset(bailey.left + 60, 150.0 + i * 30)),
        ];
        final stoodAt = <int, Offset>{
          for (final unit in archers) unit.id: unit.position,
        };
        final battle = assaultOn(campaign, <BattleUnit>[
          ...archers,
          theirs(UnitType.infantry, outField(150)),
        ]);
        expect(battle.defenderAi, isNull, reason: 'campaign $campaign');

        final gate = CastlePart.gate(ring: 0, side: attackerComesFrom);
        if (battle.castleParts.rectOf(gate) != null) {
          battle.destroyCastlePart(gate);
        }
        run(battle, 120);

        for (final unit in archers) {
          expect(
            unit.position,
            stoodAt[unit.id],
            reason: 'campaign $campaign moved an Archer',
          );
          expect(unit.hasOrder, isFalse);
        }
        report(
          '10 (campaign $campaign)',
          'no garrison brain; with its gate breached all 4 Archers stood '
              'exactly where they were deployed for two minutes',
        );
      }
    });
  });

  group('the wall-post geometry, on its own', () {
    test('it skips the breach, the destroyed and the abandoned', () {
      currentCampaign = 3;
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.archer, bailey.center),
      ]);
      final parts = battle.castleParts;
      parts.destroy(frontGate);

      List<WallPost> postsWith(Set<CastlePart> abandoned) => wallPostsForBreach(
        parts: parts,
        breach: frontGate,
        abandoned: abandoned,
        capacityPerWall: wallArcherCapacity,
        nearest: breachArcherNearest,
        furthest: breachArcherFurthest,
        endGap: wallArcherEndGap,
        spacing: breachWallArcherSpacing,
      );

      final all = postsWith(<CastlePart>{});
      expect(all, isNotEmpty);
      for (final post in all) {
        expect(parts.isDestroyed(post.wall), isFalse);
        expect(parts.partUnder(post.spot), post.wall);
        final away = (post.spot - parts.rectOf(frontGate)!.center).distance;
        expect(
          away,
          inInclusiveRange(breachArcherNearest, breachArcherFurthest),
        );
      }

      final used = all.map((post) => post.wall).toSet();
      final without = postsWith(<CastlePart>{used.first});
      expect(
        without.map((post) => post.wall),
        isNot(contains(used.first)),
        reason: 'an abandoned section is left out',
      );
      report(
        'geometry',
        '${all.length} valid wall spots for the west gateway, over '
            '${used.length} section(s), every one on real stone and inside '
            'the band',
      );
    });

    test('no two spots on a section are on top of each other', () {
      currentCampaign = 3;
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.archer, bailey.center),
      ]);
      battle.castleParts.destroy(frontGate);
      final posts = wallPostsForBreach(
        parts: battle.castleParts,
        breach: frontGate,
        abandoned: <CastlePart>{},
        capacityPerWall: wallArcherCapacity,
        nearest: breachArcherNearest,
        furthest: breachArcherFurthest,
        endGap: wallArcherEndGap,
        spacing: breachWallArcherSpacing,
      );

      for (var i = 0; i < posts.length; i++) {
        for (var j = i + 1; j < posts.length; j++) {
          if (posts[i].wall != posts[j].wall) {
            continue;
          }
          expect(
            (posts[i].spot - posts[j].spot).distance,
            greaterThanOrEqualTo(breachWallArcherSpacing),
            reason: 'two spots on ${posts[i].wall} are crowded',
          );
        }
      }
    });
  });
}
