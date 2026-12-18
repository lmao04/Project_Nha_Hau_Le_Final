import 'dart:math' show Random;
import 'dart:ui' show Offset, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/firing_spots.dart';
import 'package:nha_hau_le/battle/line_of_sight.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

void report(String check, String what) {
  // ignore: avoid_print
  print('CHECK $check: $what');
}

const Random neverMisses = FixedRandom(doubleValue: 1);

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
}) => BattleUnit(id: nextFieldUnitId(), type: type, side: side, position: at);

BattleState battleWith(
  List<BattleUnit> units, {
  int campaign = 1,
  BattleRole playerSide = BattleRole.offense,
}) => BattleState(
  units: units,
  startingSeconds: 900,
  playerSide: playerSide,
  campaign: campaign,
  random: neverMisses,
);

void runFor(BattleState battle, double seconds) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (battle.isStopped) {
      return;
    }
  }
}

Castle get castle => BattleField.defenderCastle;
CastleRing get outerRing => castle.rings.first;
CastlePart get westWall =>
    const CastlePart.wall(ring: 0, side: CastleSide.west);
CastlePart get westGate =>
    const CastlePart.gate(ring: 0, side: CastleSide.west);
CastlePart get northWall =>
    const CastlePart.wall(ring: 0, side: CastleSide.north);
CastlePart get innerWestWall =>
    const CastlePart.wall(ring: 1, side: CastleSide.west);

Rect stoneOf(CastlePart part) => outerRing.wallOn(part.side);

Offset dueWestOf(BattleState battle, CastlePart part, double away) {
  final stone = battle.castleParts.rectOf(part)!;
  return Offset(stone.left - away, stone.center.dy);
}

Offset justInsideOf(BattleState battle, CastlePart part, double into) {
  final stone = battle.castleParts.rectOf(part)!;
  return Offset(stone.right + into, stone.center.dy);
}

void main() {
  setUp(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('the check on its own', () {
    test('it uses the pathfinder\'s own wall and gate shapes', () {
      final battle = battleWith(<BattleUnit>[]);
      final sight = LineOfSight(battle.castleParts);

      expect(sight.bars, isNotEmpty);
      for (final bar in sight.bars) {
        expect(bar.part.isWall, isTrue, reason: 'bars are wall sections');
        expect(battle.castleParts.isDestroyed(bar.part), isFalse);
        expect(
          battle.castleParts.rectOf(bar.part)!.contains(bar.stone.center),
          isTrue,
          reason: 'and each piece is part of that section',
        );
      }
    });

    test('an intact wall blocks and a destroyed one does not', () {
      final battle = battleWith(<BattleUnit>[]);
      final sight = LineOfSight(battle.castleParts);
      final outside = dueWestOf(battle, westWall, 60);
      final inside = justInsideOf(battle, westWall, 60);

      expect(sight.isClear(from: outside, to: inside), isFalse);

      battle.destroyCastlePart(westWall);
      sight.invalidate();

      expect(sight.isClear(from: outside, to: inside), isTrue);
    });

    test('units and Ladders never block anything', () {
      final battle = battleWith(<BattleUnit>[]);
      final sight = LineOfSight(battle.castleParts);
      const from = Offset(200, 150);
      const to = Offset(400, 150);
      battle.units.addAll(<BattleUnit>[
        soldier(UnitType.infantry, const Offset(300, 150)),
        BattleUnit(
          id: nextFieldUnitId(),
          type: UnitType.ladder,
          side: BattleRole.offense,
          position: const Offset(320, 150),
          isFixedInPlace: true,
          isRaisedLadder: true,
        ),
      ]);

      expect(sight.isClear(from: from, to: to), isTrue);
    });

    test('it remembers an answer until the unit or the castle moves on', () {
      final battle = battleWith(<BattleUnit>[]);
      final sight = LineOfSight(battle.castleParts);
      const from = Offset(200, 150);
      const to = Offset(400, 150);

      expect(sight.remembered, 0);
      sight.isClearFor(shooterId: 7, from: from, to: to);
      sight.isClearFor(shooterId: 7, from: from, to: to);
      expect(sight.remembered, 1, reason: 'asked twice, remembered once');

      sight.isClearFor(shooterId: 7, from: from, to: const Offset(401, 150));
      expect(sight.remembered, 1, reason: 'the mark moved, so it looked again');

      sight.invalidate();
      expect(sight.remembered, 0, reason: 'a hole in the castle forgets it');
    });
  });

  group('1. an Archer outside an intact wall', () {
    test('it holds its fire, then fires once the wall is destroyed', () {
      final archer = soldier(UnitType.archer, dueWestOf0(westWall, 60));
      final mark = soldier(
        UnitType.infantry,
        justInside0(westWall, 60),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, mark]);
      expect(
        archer.canReach(mark),
        isTrue,
        reason: 'well inside an Archer\'s 140 reach',
      );

      runFor(battle, 20);

      expect(
        mark.health,
        fullHealth,
        reason: 'the wall is between them, so no arrow was loosed',
      );
      expect(
        archer.attackTargetId,
        isNull,
        reason: 'and it is not standing there aiming at stone',
      );
      report(
        '1',
        'through an intact wall the Archer never fired and picked no target '
            'at all, with its mark ${(mark.position - archer.position).distance.round()} px away',
      );

      battle.destroyCastlePart(westWall);
      runFor(battle, 3);

      expect(mark.health, lessThan(fullHealth), reason: 'now it can see it');
      expect(archer.attackTargetId, mark.id, reason: 'and it is aiming at it');
      report(
        '1',
        'with the wall section destroyed it opened fire and took '
            '${(fullHealth - mark.health).round()} health off',
      );
    });
  });

  group('2. an Archer on a wall', () {
    test('it fires at enemies inside and outside, within range', () {
      final stone = outerRing.wallOn(CastleSide.west);
      final onTheWall = soldier(
        UnitType.archer,
        Offset(stone.center.dx, stone.top + 40),
        side: BattleRole.defense,
      );
      final outside = soldier(
        UnitType.infantry,
        Offset(stone.left - 60, stone.top + 40),
      );
      final inside = soldier(
        UnitType.infantry,
        Offset(stone.right + 60, stone.top + 40),
      );
      final battle = battleWith(<BattleUnit>[onTheWall, outside, inside]);

      runFor(battle, 15);
      expect(
        outside.health,
        lessThan(fullHealth),
        reason: 'the one outside was shot at',
      );
      battle.units.remove(outside);
      runFor(battle, 15);

      expect(
        inside.health,
        lessThan(fullHealth),
        reason: 'and so was the one inside',
      );
      report(
        '2',
        'an Archer on the wall hit the enemy outside for '
            '${(fullHealth - outside.health).round()} and the one inside for '
            '${(fullHealth - inside.health).round()} — its own wall never '
            'blocks its own line',
      );
    });

    test('but another intact wall still blocks it', () {
      currentCampaign = 3;
      final outer = castle.rings.first.wallOn(CastleSide.west);
      final onTheOuterWall = soldier(
        UnitType.archer,
        Offset(outer.center.dx, outer.center.dy),
        side: BattleRole.defense,
      );
      final inner = castle.rings.last.interior;
      final hidden = soldier(
        UnitType.infantry,
        Offset(inner.left + 20, inner.center.dy),
      );
      final battle = battleWith(<BattleUnit>[
        onTheOuterWall,
        hidden,
      ], campaign: 3);

      if (onTheOuterWall.canReach(hidden)) {
        runFor(battle, 20);
        expect(
          hidden.health,
          fullHealth,
          reason: 'the inner wall is in the way',
        );
        report(
          '2',
          'from the outer wall top, a unit behind the INNER wall was still '
              'out of sight and never shot at',
        );
      } else {
        expect(
          battle.lineOfSight.isClear(
            from: onTheOuterWall.position,
            to: hidden.position,
          ),
          isFalse,
        );
        report(
          '2',
          'from the outer wall top the line to a unit behind the inner wall '
              'is blocked (and out of range too, on this castle)',
        );
      }
    });
  });

  group('3. a ground Archer fires at an enemy on a wall top', () {
    test('the wall it is standing on does not hide it', () {
      final stone = outerRing.wallOn(CastleSide.west);
      final onTheWall = soldier(
        UnitType.infantry,
        Offset(stone.center.dx, stone.top + 40),
        side: BattleRole.defense,
      );
      final archer = soldier(
        UnitType.archer,
        Offset(stone.left - 60, stone.top + 40),
      );
      final battle = battleWith(<BattleUnit>[archer, onTheWall]);

      runFor(battle, 3);

      expect(onTheWall.health, lessThan(fullHealth));
      expect(archer.attackTargetId, onTheWall.id);
      report(
        '3',
        'a ground Archer shot the defender standing on the wall for '
            '${(fullHealth - onTheWall.health).round()} health',
      );
    });
  });

  group('4. an Onager and the wall in front of it', () {
    test('it hits the outer wall it is aimed at', () {
      final onager = soldier(UnitType.onager, dueWestOf0(westWall, 175));
      final battle = battleWith(<BattleUnit>[onager]);

      expect(battle.orderAttackCastle(onager, westWall), isTrue);
      runFor(battle, 20);

      expect(
        battle.castleParts.strengthLeftOf(westWall),
        lessThan(1),
        reason: 'the target itself never blocks the shot aimed at it',
      );
      report(
        '4',
        'the Onager battered the outer wall down to '
            '${(battle.castleParts.strengthLeftOf(westWall) * 100).round()}% '
            'from outside',
      );
    });

    test('but it cannot hit a unit behind an intact wall', () {
      final onager = soldier(UnitType.onager, dueWestOf0(westWall, 175));
      final hidden = soldier(
        UnitType.infantry,
        justInside0(westWall, 20),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[onager, hidden]);

      expect(battle.orderAttackUnit(onager, hidden), isTrue);
      runFor(battle, 5);
      expect(
        hidden.health,
        fullHealth,
        reason: 'no shot through the wall while it is still standing',
      );
      report(
        '4',
        'ordered at a unit behind the wall, the Onager loosed nothing and '
            'set off to find a line instead',
      );
    });
  });

  group('5. campaign 3: no shot at the inner wall through the outer', () {
    test('the outer wall is hit, the inner one is not', () {
      currentCampaign = 3;
      final outer = castle.rings.first.wallOn(CastleSide.west);
      final onager = soldier(
        UnitType.onager,
        Offset(outer.left - 175, outer.center.dy),
      );
      final battle = battleWith(<BattleUnit>[onager], campaign: 3);

      expect(
        battle.hasClearShotAtPart(onager, westWall),
        isTrue,
        reason: 'the outer wall is right in front of it',
      );
      expect(
        battle.hasClearShotAtPart(onager, innerWestWall),
        isFalse,
        reason: 'and the inner one is behind the outer one',
      );

      expect(battle.orderAttackCastle(onager, innerWestWall), isTrue);
      runFor(battle, 5);
      expect(
        battle.castleParts.isIntact(innerWestWall),
        isTrue,
        reason: 'not a scratch on the inner wall',
      );
      report(
        '5',
        'from outside campaign 3, the Onager can see the outer wall but not '
            'the inner one, and ordering it at the inner one broke nothing',
      );

      battle.destroyCastlePart(westWall);
      expect(
        battle.hasClearShotAtPart(onager, innerWestWall),
        isTrue,
        reason: 'the hole is a way through for a shot as well as a unit',
      );
      report(
        '5',
        'with the outer wall destroyed the inner wall came into view',
      );
    });
  });

  group('6. gates block, and holes do not', () {
    test('an intact gate blocks a shot and a destroyed one lets it by', () {
      final battle = battleWith(<BattleUnit>[]);
      final gateway = battle.castleParts.rectOf(westGate)!;
      final outside = Offset(gateway.left - 60, gateway.center.dy);
      final inside = Offset(gateway.right + 60, gateway.center.dy);

      expect(
        battle.lineOfSight.isClear(from: outside, to: inside),
        isFalse,
        reason: 'a shut gate is as solid as the wall it is cut into',
      );

      battle.destroyCastlePart(westGate);

      expect(
        battle.lineOfSight.isClear(from: outside, to: inside),
        isTrue,
        reason: 'and a broken one is a hole',
      );
      report(
        '6',
        'straight through the gateway: blocked while the gate stood, clear '
            'the moment it fell',
      );
    });

    test('an Archer fires through a broken gateway and not a whole one', () {
      final battle = battleWith(<BattleUnit>[]);
      final gateway = battle.castleParts.rectOf(westGate)!;
      final archer = soldier(
        UnitType.archer,
        Offset(gateway.left - 60, gateway.center.dy),
      );
      final mark = soldier(
        UnitType.infantry,
        Offset(gateway.right + 60, gateway.center.dy),
        side: BattleRole.defense,
      );
      battle.units.addAll(<BattleUnit>[archer, mark]);

      runFor(battle, 15);
      expect(mark.health, fullHealth, reason: 'the gate is shut');

      battle.destroyCastlePart(westGate);
      runFor(battle, 15);

      expect(mark.health, lessThan(fullHealth), reason: 'the gate is open');
      report(
        '6',
        'the Archer took ${(fullHealth - mark.health).round()} health off '
            'only after the gate came down',
      );
    });
  });

  group('7. automatic targeting prefers what it can see', () {
    test('a nearer blocked enemy is passed over for a visible one', () {
      final stone = outerRing.wallOn(CastleSide.west);
      final archer = soldier(
        UnitType.archer,
        Offset(stone.left - 20, stone.center.dy),
      );
      final blocked = soldier(
        UnitType.infantry,
        Offset(stone.right + 20, stone.center.dy),
        side: BattleRole.defense,
      );
      final visible = soldier(
        UnitType.infantry,
        Offset(stone.left - 100, stone.center.dy),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, blocked, visible]);
      expect(
        (blocked.position - archer.position).distance,
        lessThan((visible.position - archer.position).distance),
        reason: 'the blocked one really is the nearer',
      );

      runFor(battle, 3);

      expect(archer.attackTargetId, visible.id);
      expect(blocked.health, fullHealth);
      expect(visible.health, lessThan(fullHealth));
      report(
        '7',
        'the Archer passed over the nearer enemy behind the wall and shot '
            'the one it could see, ${(visible.position - archer.position).distance.round()} px off',
      );
    });

    test('with nothing visible it goes idle rather than aiming at stone', () {
      final stone = outerRing.wallOn(CastleSide.west);
      final archer = soldier(
        UnitType.archer,
        Offset(stone.left - 60, stone.center.dy),
      );
      final blocked = soldier(
        UnitType.infantry,
        Offset(stone.right + 20, stone.center.dy),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, blocked]);

      runFor(battle, 15);

      expect(archer.attackTargetId, isNull);
      expect(archer.secondsUntilNextStrike, 0);
    });

    test('an Onager picks the nearest structure it can see', () {
      currentCampaign = 3;
      final outer = castle.rings.first.wallOn(CastleSide.west);
      final onager = soldier(
        UnitType.onager,
        Offset(outer.left - 175, outer.center.dy),
      );
      final battle = battleWith(<BattleUnit>[onager], campaign: 3);

      runFor(battle, 5);

      final picked = onager.attackTargetPart;
      expect(picked, isNotNull, reason: 'it found something to batter');
      expect(
        battle.hasClearShotAtPart(onager, picked!),
        isTrue,
        reason: 'and it can see what it picked',
      );
      expect(picked.ring, 0, reason: 'the outer ring, not the inner one');
      report(
        '7',
        'left to itself the Onager picked $picked — the nearest structure it '
            'has a line to',
      );
    });
  });

  group('8. a player order on a blocked target', () {
    test('it walks round for a line instead of firing through stone', () {
      final stone = outerRing.wallOn(CastleSide.west);
      final archer = soldier(
        UnitType.archer,
        Offset(stone.left - 40, stone.center.dy),
      );
      final mark = soldier(
        UnitType.infantry,
        Offset(stone.right + 25, stone.top + 20),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, mark]);
      final stoodAt = archer.position;

      expect(battle.orderAttackUnit(archer, mark), isTrue);
      expect(
        archer.hasOrder,
        isTrue,
        reason: 'a blocked target is walked at, like one out of range',
      );
      runFor(battle, 120);

      final clear = battle.lineOfSight.isClear(
        from: archer.position,
        to: mark.position,
      );
      expect(
        archer.position,
        isNot(stoodAt),
        reason: 'it went looking for a shot',
      );
      if (clear) {
        expect(
          mark.health,
          lessThan(fullHealth),
          reason: 'and opened fire once it had one',
        );
        report(
          '8',
          'the Archer walked from (${stoodAt.dx.round()}, '
              '${stoodAt.dy.round()}) to (${archer.position.dx.round()}, '
              '${archer.position.dy.round()}), found a clear line and took '
              '${(fullHealth - mark.health).round()} health off',
        );
      } else {
        expect(archer.hasOrder, isFalse, reason: 'it stopped cleanly');
        report(
          '8',
          'no spot with a clear line could be reached, so the Archer walked '
              'to the closest reachable one and stopped cleanly after '
              '$pathStuckSeconds s',
        );
      }
    });

    test('with no reachable line at all it stops cleanly', () {
      final archer = soldier(
        UnitType.archer,
        Offset(castle.footprint.left - 40, castle.footprint.center.dy),
      );
      final mark = soldier(
        UnitType.infantry,
        castle.rings.last.interior.center,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, mark]);

      expect(battle.orderAttackUnit(archer, mark), isTrue);
      runFor(battle, 200);

      expect(mark.health, fullHealth, reason: 'it never got a shot');
      expect(
        archer.hasOrder,
        isFalse,
        reason: 'and it is not still trying: it stopped',
      );
      report(
        '8',
        'ordered at a unit in the middle of the courtyard, the Archer ended '
            'at (${archer.position.dx.round()}, '
            '${archer.position.dy.round()}) with no order left and no shot '
            'fired',
      );
    });

    test('the spots it tries go round the target, nearest first', () {
      const target = Offset(500, 200);
      const from = Offset(300, 200);
      final spots = firingSpotsAround(
        target: target,
        from: from,
        standoff: 100,
        howMany: shootingSpotTries,
      );

      expect(spots.first, const Offset(400, 200), reason: 'straight back');
      expect(spots, hasLength(shootingSpotTries));
      for (final spot in spots) {
        expect(
          (spot - target).distance,
          closeTo(100, 0.001),
          reason: 'every spot is the same standoff from the target',
        );
      }
      for (var i = 1; i < spots.length; i++) {
        expect(
          (spots[i] - from).distance,
          greaterThanOrEqualTo((spots[i - 1] - from).distance - 0.001),
          reason: 'spot $i is nearer than the one before it',
        );
      }
    });
  });

  group('8b. and when a line CAN be reached, it walks round and fires', () {
    test('round the corner of the castle to a mark on the other face', () {
      final footprint = castle.footprint;
      final archer = soldier(
        UnitType.archer,
        Offset(footprint.left - 30, footprint.top + 24),
      );
      final mark = soldier(
        UnitType.infantry,
        Offset(footprint.left + 30, footprint.top - 20),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, mark]);
      expect(archer.canReach(mark), isTrue, reason: 'in range already');
      expect(
        battle.lineOfSight.isClear(from: archer.position, to: mark.position),
        isFalse,
        reason: 'but the corner of the castle is in the way',
      );
      final stoodAt = archer.position;

      expect(battle.orderAttackUnit(archer, mark), isTrue);
      runFor(battle, 60);

      expect(
        battle.lineOfSight.isClear(from: archer.position, to: mark.position),
        isTrue,
        reason: 'it walked until it had a line',
      );
      expect(mark.health, lessThan(fullHealth), reason: 'and then fired');
      report(
        '8b',
        'blocked by the castle corner, the Archer walked from '
            '(${stoodAt.dx.round()}, ${stoodAt.dy.round()}) to '
            '(${archer.position.dx.round()}, ${archer.position.dy.round()}), '
            'got a clear line and took ${(fullHealth - mark.health).round()} '
            'health off',
      );
    });
  });

  group('9. the AI still does its job', () {
    test("campaign 2's Archers still harass defenders on the wall", () {
      currentCampaign = 2;
      playerBattleRole = BattleRole.defense;
      final front = castle.rings.first.wallOn(attackerComesFrom);
      final archers = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          soldier(
            UnitType.archer,
            Offset(BattleField.attackerZone.center.dx, 150.0 + i * 40),
          ),
      ];
      final onager = soldier(
        UnitType.onager,
        Offset(BattleField.attackerZone.center.dx, 280),
      );
      final onWall = <BattleUnit>[
        for (final at in <double>[-50, 50])
          soldier(
            UnitType.infantry,
            Offset(front.center.dx, front.center.dy + at),
            side: BattleRole.defense,
          ),
      ];
      final battle = battleWith(
        <BattleUnit>[...archers, onager, ...onWall],
        campaign: 2,
        playerSide: BattleRole.defense,
      );
      expect(battle.attackerAi, isNotNull);

      runFor(battle, 200);

      final hurt = onWall.where((unit) => unit.health < fullHealth).length;
      final dead = onWall.where((unit) => !unit.isAlive).length;
      expect(
        hurt + dead,
        greaterThan(0),
        reason: 'the Archers formed up and shot at the wall defenders',
      );
      report(
        '9',
        "campaign 2's Archer line still harasses the wall: $hurt of "
            '${onWall.length} defenders were hit — a defender on a wall is '
            'standing ON it, so its own wall never hides it',
      );
    });

    test("campaign 3's breach Archers still fire from the walls", () {
      currentCampaign = 3;
      playerBattleRole = BattleRole.offense;
      final yard = castle.rings.first.interior;
      final gate = CastlePart.gate(ring: 0, side: attackerComesFrom);
      final garrison = <BattleUnit>[
        for (var i = 0; i < 4; i++)
          soldier(
            UnitType.archer,
            Offset(yard.left + 60, 150.0 + i * 36),
            side: BattleRole.defense,
          ),
      ];
      final battle = battleWith(garrison, campaign: 3);
      battle.destroyCastlePart(gate);
      final stone = battle.castleParts.rectOf(gate)!;
      final chargers = <BattleUnit>[
        for (var i = 0; i < 2; i++)
          soldier(UnitType.infantry, stone.center - Offset(30, 20.0 - i * 20)),
      ];
      battle.units.addAll(<BattleUnit>[
        ...chargers,
        soldier(
          UnitType.infantry,
          Offset(BattleField.whole.left + 20, BattleField.whole.bottom - 20),
        ),
      ]);

      runFor(battle, 90);

      expect(
        battle.defenderAi!.archerBreach,
        gate,
        reason: 'it is still covering the hole',
      );
      expect(
        battle.defenderAi!.wallArchers,
        isNotEmpty,
        reason: 'and some are still up on the walls',
      );
      final hit = chargers.where((unit) => unit.health < fullHealth).length;
      expect(
        hit,
        greaterThan(0),
        reason: 'the breach Archers can see into the hole and shoot into it',
      );
      report(
        '9',
        "campaign 3's breach Archers still work: "
            '${battle.defenderAi!.wallArchers.length} up on the walls, '
            '${battle.defenderAi!.courtyardArchers.length} in the yard, and '
            '$hit of ${chargers.length} chargers were hit through the hole',
      );
    });
  });

  group('10. nothing else about the fighting changed', () {
    test('a miss still uses up the attack and does no damage', () {
      final stone = outerRing.wallOn(CastleSide.west);
      final archer = soldier(
        UnitType.archer,
        Offset(stone.left - 160, stone.center.dy),
      );
      final mark = soldier(
        UnitType.infantry,
        Offset(stone.left - 60, stone.center.dy),
        side: BattleRole.defense,
      );
      final battle = BattleState(
        units: <BattleUnit>[archer, mark],
        startingSeconds: 900,
        playerSide: BattleRole.offense,
        campaign: 1,
        random: const FixedRandom(doubleValue: 0),
      );

      runFor(battle, 20);

      expect(archer.attackTargetId, mark.id, reason: 'it kept shooting');
      expect(mark.health, fullHealth, reason: 'and missed every time');
      report(
        '10',
        'with every roll a miss the Archer still aimed and loosed, and its '
            'mark took no damage — the miss chance is untouched',
      );
    });

    test('a paused battle fires nothing', () {
      final stone = outerRing.wallOn(CastleSide.west);
      final archer = soldier(
        UnitType.archer,
        Offset(stone.left - 160, stone.center.dy),
      );
      final mark = soldier(
        UnitType.infantry,
        Offset(stone.left - 60, stone.center.dy),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[archer, mark]);

      battle.pause();
      runFor(battle, 30);
      expect(mark.health, fullHealth, reason: 'nothing happens while paused');

      battle.resume();
      runFor(battle, 20);
      expect(mark.health, lessThan(fullHealth), reason: 'and resumes fine');
      report(
        '10',
        'paused, nothing was fired; resumed, the Archer took '
            '${(fullHealth - mark.health).round()} health off. Pause is '
            'unchanged',
      );
    });

    test('a melee unit is not stopped by a wall, because the rule is for '
        'ranged units only', () {
      final stone = outerRing.wallOn(CastleSide.west);
      final attacker = soldier(
        UnitType.infantry,
        Offset(stone.left - 8, stone.center.dy),
      );
      final mark = soldier(
        UnitType.infantry,
        Offset(stone.right + 8, stone.center.dy),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, mark]);
      expect(attacker.canReach(mark), isTrue, reason: 'inside melee reach');

      runFor(battle, 15);

      expect(
        mark.health,
        lessThan(fullHealth),
        reason: 'melee fights what it can reach, exactly as before',
      );
      report(
        '10',
        'melee is untouched: Infantry either side of a wall still fought, '
            'because the sight rule is for Archers and Onagers only',
      );
    });
  });

  group('11. campaign 1 is as it was, apart from this rule', () {
    test('its garrison still never moves and still fights what it sees', () {
      currentCampaign = 1;
      playerBattleRole = BattleRole.offense;
      final yard = castle.rings.first.interior;
      final garrison = <BattleUnit>[
        soldier(UnitType.archer, yard.center, side: BattleRole.defense),
      ];
      final stoodAt = garrison.single.position;
      final inside = soldier(
        UnitType.infantry,
        yard.center + const Offset(60, 0),
      );
      final outside = soldier(
        UnitType.infantry,
        Offset(castle.footprint.left - 30, castle.footprint.center.dy),
      );
      final battle = battleWith(<BattleUnit>[...garrison, inside, outside]);

      expect(battle.defenderAi, isNull, reason: 'campaign 1 has no brain');
      expect(battle.attackerAi, isNull);

      runFor(battle, 20);

      expect(garrison.single.position, stoodAt, reason: 'it never moves');
      expect(
        inside.health,
        lessThan(fullHealth),
        reason: 'it shot the one in the yard with it',
      );
      expect(
        outside.health,
        fullHealth,
        reason: 'and not the one behind its own wall',
      );
      report(
        '11',
        "campaign 1's garrison stood still as ever, shot the attacker inside "
            'the yard and ignored the one behind the wall — the only change',
      );
    });
  });
}

Offset dueWestOf0(CastlePart part, double away) {
  final stone = outerRing.wallOn(part.side);
  return Offset(stone.left - away, stone.center.dy);
}

Offset justInside0(CastlePart part, double into) {
  final stone = outerRing.wallOn(part.side);
  return Offset(stone.right + into, stone.center.dy);
}
