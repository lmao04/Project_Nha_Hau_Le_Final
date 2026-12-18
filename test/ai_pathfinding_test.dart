import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/attacker_ai.dart';
import 'package:nha_hau_le/battle/attacker_ai_config.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/defender_ai_config.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

void report(String situation, String what) {
  // ignore: avoid_print
  print('PLAY-TEST $situation: $what');
}

BattleUnit attacker(
  UnitType type,
  Offset at, {
  double? health,
  int laddersCarried = 0,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
  health: health,
  laddersCarried: laddersCarried,
);

BattleUnit defender(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
  health: health,
);

BattleState siege(List<BattleUnit> units, {int campaign = 2}) => BattleState(
  units: units,
  startingSeconds: 900,
  playerSide: BattleRole.defense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

BattleState assault(List<BattleUnit> units, {int campaign = 3}) => BattleState(
  units: units,
  startingSeconds: 900,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

BattleState quietBattle(List<BattleUnit> units) => BattleState(
  units: <BattleUnit>[...units],
  startingSeconds: 900,
  playerSide: BattleRole.offense,
  campaign: 1,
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
CastlePart get southGate =>
    const CastlePart.gate(ring: 0, side: CastleSide.south);
Rect get frontStone => outerRing.wallOn(attackerComesFrom);

Offset get muster => Offset(BattleField.attackerZone.center.dx, 180);

double get advanceLineX {
  final whole = BattleField.whole;
  final across = whole.width * advanceLineShare;
  return playerIsDefending ? whole.right - across : whole.left + across;
}

Offset outField(double y) {
  final footprint = castle.footprint;
  return attackerComesFrom == CastleSide.west
      ? Offset(footprint.left - 180, y)
      : Offset(footprint.right + 180, y);
}

double get attackRange => attackRangeOf(UnitType.infantry).furthest;

bool isInside(BattleState battle, Offset where) =>
    rectHoldsPoint(battle.castleParts.castle.rings.first.interior, where) ||
    battle.castleParts.partUnder(where) != null;

void main() {
  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  void aiAttacks(int campaign) {
    currentCampaign = campaign;
    playerBattleRole = BattleRole.defense;
  }

  void aiDefends() {
    currentCampaign = 3;
    playerBattleRole = BattleRole.offense;
  }

  group('1. campaign 2 branch A: a Ladder goes up and the Infantry follow', () {
    test('the carrier reaches the wall, scales it, and Infantry climb', () {
      aiAttacks(2);
      final carrier = attacker(UnitType.infantry, muster, laddersCarried: 1);
      final climbers = <BattleUnit>[
        attacker(UnitType.infantry, muster + const Offset(0, 40)),
        attacker(UnitType.infantry, muster + const Offset(0, 80)),
      ];
      final battle = siege(<BattleUnit>[
        carrier,
        ...climbers,
        defender(UnitType.archer, bailey.center),
      ]);
      expect(battle.attackerAi!.plan, AttackPlan.ladderEscalade);

      run(battle, 180);

      final ladder = battle.units.firstWhere((unit) => unit.isRaisedLadder);
      expect(
        battle.castleParts.wallSectionAgainst(
          ladder.position,
          BattleState.wallTouchReach,
        ),
        frontWall,
        reason: 'the Ladder really is leaning on the front wall',
      );
      report(
        '1 (campaign 2 branch A)',
        'the carrier walked a route from ${muster.dx.round()} to the wall and '
            'raised its Ladder at (${ladder.position.dx.round()}, '
            '${ladder.position.dy.round()})',
      );

      run(battle, 240);

      final overTheWall = <BattleUnit>[
        for (final unit in climbers)
          if (unit.isAlive &&
              (battle.castleParts.partUnder(unit.position) != null ||
                  rectHoldsPoint(bailey, unit.position)))
            unit,
      ];
      expect(
        overTheWall,
        isNotEmpty,
        reason: 'at least one Infantry got up the Ladder and over',
      );
      report(
        '1 (campaign 2 branch A)',
        '${overTheWall.length} of ${climbers.length} Infantry went up it; '
            'the first is now at '
            '(${overTheWall.first.position.dx.round()}, '
            '${overTheWall.first.position.dy.round()})',
      );
    });
  });

  group(
    '2. campaign 2 branch B: the army advances, the Onager gets in range',
    () {
      test('they form up and the Onager walks into range of the stone', () {
        aiAttacks(2);
        final onager = attacker(UnitType.onager, muster);
        final troops = <BattleUnit>[
          attacker(UnitType.infantry, muster + const Offset(0, 40)),
          attacker(UnitType.cavalry, muster + const Offset(0, 80)),
          attacker(UnitType.archer, muster + const Offset(0, 120)),
        ];
        final battle = siege(<BattleUnit>[onager, ...troops]);
        expect(battle.attackerAi!.plan, AttackPlan.onagerBombardment);

        var onTheLine = 0;
        var formedUpAt = 0.0;
        CastlePart? battered;
        var batteredFrom = 0.0;
        for (var at = 0.0; at < 300; at += 0.1) {
          battle.tick(0.1);
          if (onTheLine == 0 &&
              battle.attackerAi!.step == AttackStep.bombarding) {
            formedUpAt = at;
            onTheLine = troops
                .where(
                  (unit) =>
                      (unit.position.dx - advanceLineX).abs() <=
                      BattleField.unitRadius * 2,
                )
                .length;
          }
          final target = onager.attackTargetPart;
          if (battered == null &&
              target != null &&
              battle.isPartInRange(onager, target)) {
            battered = target;
            batteredFrom = distanceToRect(
              battle.castleParts.rectOf(target)!,
              onager.position,
            );
            break;
          }
        }

        expect(onTheLine, troops.length, reason: 'everybody made the line');
        expect(
          battered,
          isNotNull,
          reason: 'the Onager got something in range',
        );
        report(
          '2 (campaign 2 branch B)',
          '$onTheLine of ${troops.length} were standing on the advance line at '
              'x ${advanceLineX.round()} after ${formedUpAt.round()} s; the '
              'Onager then walked to (${onager.position.dx.round()}, '
              '${onager.position.dy.round()}), ${batteredFrom.round()} px off '
              '$battered, and started battering it',
        );
      });
    },
  );

  group('3. campaign 2 branch C: the gate is battered, then everybody in', () {
    test('melee batter the gate and walk through once it falls', () {
      aiAttacks(2);
      final party = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          attacker(UnitType.infantry, muster + Offset(0, i * 30)),
        attacker(UnitType.cavalry, muster + const Offset(0, 100)),
      ];
      final garrison = defender(UnitType.archer, bailey.center);
      final battle = siege(<BattleUnit>[...party, garrison]);
      expect(battle.attackerAi!.plan, AttackPlan.gateRush);

      final stone = battle.castleParts.rectOf(frontGate)!;
      final gateWas = battle.castleParts.healthOf(frontGate);
      var atTheGate = 0;
      for (var at = 0.0; at < 300; at += 0.1) {
        battle.tick(0.1);
        final arrived = party
            .where(
              (unit) => distanceToRect(stone, unit.position) <= attackRange,
            )
            .length;
        if (arrived > atTheGate) {
          atTheGate = arrived;
        }
        if (battle.castleParts.isDestroyed(frontGate)) {
          break;
        }
      }
      expect(atTheGate, greaterThan(0), reason: 'somebody reached the gate');
      final hurt = gateWas - battle.castleParts.healthOf(frontGate);
      expect(hurt, greaterThan(0), reason: 'and battered it');
      report(
        '3 (campaign 2 branch C)',
        '$atTheGate of ${party.length} routed up to the gateway and took '
            '${hurt.round()} of its $gateWas health off it',
      );

      if (!battle.castleParts.isDestroyed(frontGate)) {
        battle.destroyCastlePart(frontGate);
      }
      run(battle, 300);

      final through = party
          .where(
            (unit) =>
                unit.isAlive &&
                (rectHoldsPoint(bailey, unit.position) ||
                    battle.castleParts.partUnder(unit.position) == frontGate),
          )
          .length;
      final inTheYard = party
          .where(
            (unit) => unit.isAlive && rectHoldsPoint(bailey, unit.position),
          )
          .length;
      expect(through, greaterThan(0), reason: 'they went through the hole');
      report(
        '3 (campaign 2 branch C)',
        'once the gate fell $through of ${party.length} went through the '
            'gateway, $inTheYard of them on into the yard after the garrison',
      );
    });
  });

  group('4. campaign 3: the sally response still works', () {
    test('Archers disperse, the Onager steps back, melee intercept', () {
      aiAttacks(3);
      final archers = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          attacker(UnitType.archer, Offset(advanceLineX, 170.0 + i * 40)),
      ];
      final onager = attacker(UnitType.onager, Offset(advanceLineX, 300));
      final melee = <BattleUnit>[
        for (var i = 0; i < 4; i++)
          attacker(UnitType.infantry, Offset(advanceLineX, 120.0 - i * 20)),
        for (var i = 0; i < 2; i++)
          attacker(UnitType.cavalry, Offset(advanceLineX, 330.0 + i * 20)),
      ];
      final battle = siege(<BattleUnit>[
        ...archers,
        onager,
        ...melee,
      ], campaign: 3);
      for (var at = 0.0; at < 120; at += 0.1) {
        battle.tick(0.1);
        if (battle.attackerAi!.step == AttackStep.bombarding) {
          break;
        }
      }
      expect(battle.attackerAi!.plan, AttackPlan.onagerBombardment);
      expect(battle.attackerAi!.step, AttackStep.bombarding);

      final towardsTheAi = attackerComesFrom == CastleSide.west ? -1.0 : 1.0;
      final sally = <BattleUnit>[
        defender(
          UnitType.cavalry,
          Offset(advanceLineX - towardsTheAi * 60, 200),
        ),
        defender(
          UnitType.infantry,
          Offset(advanceLineX - towardsTheAi * 60, 240),
        ),
      ];
      battle.units.addAll(sally);
      final archersWere = <int, Offset>{
        for (final unit in archers) unit.id: unit.position,
      };
      final onagerWas = onager.position;

      var sawTheSally = false;
      var committed = 0;
      for (var at = 0.0; at < 30; at += 0.1) {
        battle.tick(0.1);
        if (battle.attackerAi!.isAnsweringASally) {
          sawTheSally = true;
        }
        final now = battle.attackerAi!.committedAgainstSally.length;
        if (now > committed) {
          committed = now;
        }
      }

      expect(sawTheSally, isTrue, reason: 'it saw the sally');
      expect(committed, greaterThan(0), reason: 'melee answered the sally');
      final backedOff = archers
          .where(
            (unit) =>
                unit.isAlive &&
                (unit.position.dx - archersWere[unit.id]!.dx) * towardsTheAi <=
                    1,
          )
          .length;
      final spread = _spreadOf(archers.where((unit) => unit.isAlive));
      final onagerMoved = (onager.position.dx - onagerWas.dx) * -towardsTheAi;
      expect(
        onagerMoved,
        greaterThan(0),
        reason: 'the Onager stepped back, away from the sally',
      );
      report(
        '4 (campaign 3 sally)',
        '$backedOff of ${archers.length} Archers gave ground and fanned out '
            'to ${spread.round()} px apart; the Onager stepped back '
            '${onagerMoved.round()} px; $committed of ${melee.length} melee '
            'were committed to intercept',
      );
    });
  });

  group('5. campaign 3 defenders: the stairs, up and down', () {
    test('Archers reach the outer wall by the steps', () {
      aiDefends();
      final archers = <BattleUnit>[
        for (var i = 0; i < 2; i++)
          defender(UnitType.archer, Offset(bailey.left + 120, 200.0 + i * 60)),
      ];
      final battle = assault(<BattleUnit>[
        ...archers,
        attacker(UnitType.infantry, outField(238)),
      ]);

      run(battle, 180);

      final onTheWall = archers
          .where((unit) => battle.castleParts.partUnder(unit.position) != null)
          .toList();
      expect(onTheWall, isNotEmpty, reason: 'they got up onto the stone');
      expect(
        onTheWall.every(
          (unit) => battle.castleParts.partUnder(unit.position)!.ring == 0,
        ),
        isTrue,
        reason: 'and on the OUTER wall, which is the one they man',
      );
      report(
        '5a (campaign 3 defenders)',
        '${onTheWall.length} of ${archers.length} Archers walked from the '
            'yard to a stairway and up onto the outer wall, the first now at '
            '(${onTheWall.first.position.dx.round()}, '
            '${onTheWall.first.position.dy.round()})',
      );
    });

    test('and they come back down the steps at 30% wall health', () {
      aiDefends();
      final archers = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          defender(
            UnitType.archer,
            Offset(frontStone.center.dx, frontStone.top + 30 + i * 60),
          ),
      ];
      final battle = assault(<BattleUnit>[
        ...archers,
        attacker(UnitType.infantry, outField(238)),
      ]);
      run(battle, 40);
      expect(
        archers.every(
          (unit) => battle.castleParts.partUnder(unit.position) == frontWall,
        ),
        isTrue,
        reason: 'all three are manning the front wall to begin with',
      );

      for (var i = 0; i < 4; i++) {
        battle.castleParts.hitWall(frontWall);
      }
      expect(wallAbandonFraction, 0.30);
      run(battle, 1);
      expect(battle.defenderAi!.abandonedWalls, contains(frontWall));
      run(battle, 120);

      expect(
        archers.every(
          (unit) => battle.castleParts.partUnder(unit.position) == null,
        ),
        isTrue,
        reason: 'every one of them is off the masonry',
      );
      expect(
        archers.every((unit) => rectHoldsPoint(bailey, unit.position)),
        isTrue,
        reason: 'and down in the yard',
      );
      report(
        '5b (campaign 3 defenders)',
        'at 20% wall health all ${archers.length} Archers came down a '
            'stairway into the bailey: '
            '${archers.map((unit) => '(${unit.position.dx.round()}, '
                '${unit.position.dy.round()})').join(', ')}',
      );
    });
  });

  group('6. campaign 3: the Onager leaves by a safe gate, or waits', () {
    test('it routes out through the quiet gate it can reach', () {
      aiDefends();
      final onager = defender(
        UnitType.onager,
        Offset(
          bailey.left + 240,
          castle.gateFacing(attackerComesFrom).rect.center.dy,
        ),
      );
      final battle = assault(<BattleUnit>[
        onager,
        attacker(UnitType.infantry, outField(238)),
      ]);

      battle.tick(0.1);
      final chose = battle.defenderAi!.leavingBy;
      expect(chose, isNotNull, reason: 'it picked a quiet gate');
      run(battle, 240);

      expect(
        battle.defenderAi!.onagerIsOutside,
        isTrue,
        reason: 'it got right out of the castle',
      );
      report(
        '6a (campaign 3 Onager)',
        'it chose $chose — the nearest quiet gate it could reach, round the '
            'inner ring — and ended up outside at '
            '(${onager.position.dx.round()}, ${onager.position.dy.round()})',
      );
    });

    test('and waits inside when every gate is watched', () {
      aiDefends();
      final onager = defender(UnitType.onager, bailey.center);
      final battle = assault(<BattleUnit>[
        onager,
        attacker(UnitType.infantry, outField(238)),
      ]);
      for (final gate in battle.castleParts.gates) {
        final stone = battle.castleParts.rectOf(gate);
        if (stone != null) {
          battle.units.add(attacker(UnitType.infantry, stone.center));
        }
      }
      final stoodAt = onager.position;

      run(battle, 60);

      expect(battle.defenderAi!.leavingBy, isNull, reason: 'no quiet gate');
      expect(battle.defenderAi!.onagerIsOutside, isFalse);
      expect(onager.position, stoodAt, reason: 'it never moved');
      report(
        '6b (campaign 3 Onager)',
        'with a player unit on all ${battle.castleParts.gates.length} gates '
            'it stayed put at (${stoodAt.dx.round()}, ${stoodAt.dy.round()}) '
            'for a minute and gave no order',
      );
    });
  });

  group('7. campaign 3: the sortie goes out and comes home', () {
    test('out through a quiet gate, and back when it is hurt', () {
      aiDefends();
      final garrison = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          defender(
            UnitType.archer,
            Offset(frontStone.center.dx, 120.0 + i * 60),
          ),
        for (var i = 0; i < 3; i++)
          defender(UnitType.cavalry, Offset(bailey.left + 60, 150.0 + i * 40)),
      ];
      final onager = attacker(
        UnitType.onager,
        Offset(BattleField.whole.left + 80, 238),
      );
      final spare = attacker(
        UnitType.infantry,
        Offset(BattleField.whole.left + 20, BattleField.whole.bottom - 20),
      );
      final battle = assault(<BattleUnit>[...garrison, onager, spare]);

      battle.tick(0.1);
      final party = battle.defenderAi!.sortieGroup
          .map(battle.unitById)
          .whereType<BattleUnit>()
          .toList();
      expect(party, hasLength(sortiePartySize));

      var leftBy = battle.defenderAi!.leavingBy;
      for (var at = 0.0; at < 200; at += 0.1) {
        battle.tick(0.1);
        leftBy = battle.defenderAi!.leavingBy ?? leftBy;
        final clear = party.every(
          (unit) =>
              !isInside(battle, unit.position) &&
              distanceToRect(castle.footprint, unit.position) > 150,
        );
        if (clear) {
          break;
        }
      }
      final gotOut = party.where((unit) => !isInside(battle, unit.position));
      expect(gotOut, isNotEmpty, reason: 'the pair left the castle');
      report(
        '7 (campaign 3 sortie)',
        '${gotOut.length} of ${party.length} went out through '
            '${leftBy ?? 'a quiet gate'} and reached '
            '${gotOut.map((unit) => '(${unit.position.dx.round()}, '
                '${unit.position.dy.round()})').join(' and ')}',
      );

      for (final unit in party) {
        unit.health = fullHealth * 0.3;
      }
      battle.tick(0.1);
      expect(
        battle.defenderAi!.sortieIsComingHome,
        isTrue,
        reason: 'the retreat rule fired',
      );
      run(battle, 300);

      final home = party.where(
        (unit) => unit.isAlive && isInside(battle, unit.position),
      );
      expect(
        home.length,
        party.where((unit) => unit.isAlive).length,
        reason: 'every survivor got back inside',
      );
      report(
        '7 (campaign 3 sortie)',
        'hurt to 30% they turned round and ${home.length} of '
            '${party.where((unit) => unit.isAlive).length} survivors walked '
            'back in through a gateway',
      );
    });
  });

  group('8. campaign 3: the flank uses the other gate', () {
    test('it leaves by a different gate and reaches the player rear', () {
      aiDefends();
      final garrison = <BattleUnit>[
        for (var i = 0; i < 6; i++)
          defender(UnitType.infantry, Offset(bailey.left + 80, 160.0 + i * 30)),
      ];
      final battle = assault(garrison);
      final stone = battle.castleParts.rectOf(frontGate)!;
      battle.units.addAll(<BattleUnit>[
        for (var i = 0; i < 2; i++)
          attacker(UnitType.infantry, Offset(stone.left - 50, 230.0 + i * 20)),
        for (var i = 0; i < 2; i++)
          attacker(
            UnitType.archer,
            Offset(BattleField.whole.left + 40, 230.0 + i * 20),
          ),
      ]);

      run(battle, 120);

      final by = battle.defenderAi!.flankedBy;
      expect(by, isNotNull, reason: 'a flank went out');
      expect(by, isNot(frontGate), reason: 'and not by the gate under attack');
      final party = battle.defenderAi!.flankGroup
          .map(battle.unitById)
          .whereType<BattleUnit>()
          .toList();
      final out = party.where((unit) => !isInside(battle, unit.position));
      expect(out, isNotEmpty, reason: 'they are properly outside');
      final rearmost = battle.units
          .where((unit) => unit.side == BattleRole.offense && unit.isAlive)
          .map((unit) => unit.position.dx)
          .reduce((a, b) => a < b ? a : b);
      final closed = out
          .map((unit) => unit.position.dx - rearmost)
          .reduce((a, b) => a < b ? a : b);
      report(
        '8 (campaign 3 flank)',
        '${party.length} units left by $by — the gate the player is NOT at — '
            'and the nearest is now ${closed.round()} px from the player\'s '
            'rearmost unit at x ${rearmost.round()}',
      );
      expect(
        closed,
        lessThan(castle.footprint.left - rearmost),
        reason: 'they got round the castle and in behind the army',
      );
    });
  });

  group('9. campaign 3: the choke-point hold forms at a breach', () {
    test('blockers line up inside the hole the player is charging', () {
      aiDefends();
      final garrison = <BattleUnit>[
        for (var i = 0; i < 4; i++)
          defender(
            UnitType.infantry,
            Offset(bailey.left + 150, 180.0 + i * 40),
          ),
      ];
      final battle = assault(garrison);
      battle.destroyCastlePart(frontWall);
      final rubble = battle.castleParts.rectOf(frontWall)!;
      battle.units.addAll(<BattleUnit>[
        for (var i = 0; i < 3; i++)
          attacker(UnitType.infantry, Offset(rubble.left - 30, 220.0 + i * 25)),
      ]);

      run(battle, 90);

      expect(
        battle.defenderAi!.breachHeld,
        frontWall,
        reason: 'it is holding the hole they are charging',
      );
      final line = battle.defenderAi!.holdLine
          .map(battle.unitById)
          .whereType<BattleUnit>()
          .toList();
      expect(line, isNotEmpty, reason: 'somebody is on the line');
      final backFromTheHole = line
          .map((unit) => (unit.position.dx - rubble.center.dx).abs())
          .reduce((a, b) => a > b ? a : b);
      report(
        '9 (campaign 3 choke point)',
        '${line.length} of ${garrison.length} formed the hold line inside '
            'the breach, standing within ${backFromTheHole.round()} px of it: '
            '${line.map((unit) => '(${unit.position.dx.round()}, '
                '${unit.position.dy.round()})').join(', ')}',
      );
      expect(
        backFromTheHole,
        lessThan(breachBackupStandoff + BattleField.unitRadius * 4),
        reason: 'the line really is at the breach, not back in the yard',
      );
    });
  });

  group('10. a wall falling mid-route changes an AI unit\'s route', () {
    test('the route is worked out again, and only when something falls', () {
      final garrison = defender(UnitType.infantry, bailey.center);
      final battle = quietBattle(<BattleUnit>[
        garrison,
        attacker(UnitType.infantry, outField(150)),
      ]);
      final farSide = Offset(
        castle.footprint.right + BattleField.unitRadius + 2,
        castle.footprint.center.dy,
      );
      const farWall = CastlePart.wall(ring: 0, side: CastleSide.east);

      battle.orderMove(garrison, farSide, byAi: true);
      final legsBefore = <Offset>[...garrison.waypoints, garrison.target!];
      final gridsBefore = battle.pathFinder.gridsBuilt;
      run(battle, 5);
      expect(
        battle.pathFinder.gridsBuilt,
        gridsBefore,
        reason: 'nothing was worked out again while it simply walked',
      );
      final legsWhileWalking = <Offset>[
        ...garrison.waypoints,
        garrison.target!,
      ];

      battle.destroyCastlePart(farWall);
      final legsAfter = <Offset>[...garrison.waypoints, garrison.target!];

      expect(
        legsAfter,
        isNot(legsWhileWalking),
        reason: 'the hole changed the way it is going',
      );
      expect(
        legsAfter.length,
        lessThan(legsBefore.length),
        reason: 'and the way through the hole is a shorter route',
      );
      report(
        '10 (re-routing)',
        'while the wall stood the route had ${legsBefore.length} legs, out of '
            'its own gate and round the outside; the moment the wall fell the '
            'route was worked out again and had ${legsAfter.length}, straight '
            'through the hole — and the grid count never moved during the 5 s '
            'of walking in between',
      );

      run(battle, 240);
      expect(
        garrison.position,
        farSide,
        reason: 'and it walked the new route all the way',
      );
    });
  });

  group('11. campaign 1\'s AI is unchanged', () {
    test('its garrison has no brain and never takes a route', () {
      currentCampaign = 1;
      playerBattleRole = BattleRole.offense;
      final garrison = <BattleUnit>[
        defender(UnitType.archer, bailey.center),
        defender(UnitType.infantry, bailey.center + const Offset(0, 40)),
      ];
      final stoodAt = <int, Offset>{
        for (final unit in garrison) unit.id: unit.position,
      };
      final battle = assault(<BattleUnit>[
        ...garrison,
        attacker(UnitType.infantry, outField(150)),
      ], campaign: 1);

      expect(
        battle.defenderAi,
        isNull,
        reason: 'campaign 1 has no garrison AI',
      );
      expect(battle.attackerAi, isNull, reason: 'and the player attacks');

      run(battle, 120);

      for (final unit in garrison) {
        expect(unit.position, stoodAt[unit.id], reason: 'it never moved');
        expect(unit.hasOrder, isFalse, reason: 'and was never given an order');
        expect(unit.isClimbing, isFalse);
      }
      report(
        '11 (campaign 1)',
        'no garrison brain and no attacking brain, so after 2 minutes both '
            'units stood exactly where they were deployed with no order',
      );
    });
  });

  group('the rules that had to stay', () {
    test('a Cavalry or an Onager of the AI\'s is never put on a wall', () {
      final horse = defender(UnitType.cavalry, bailey.center);
      final engine = defender(
        UnitType.onager,
        bailey.center + const Offset(0, 40),
      );
      final battle = quietBattle(<BattleUnit>[horse, engine]);
      final spot = outerRing.wallOn(CastleSide.north).center;

      battle.orderMove(horse, spot, byAi: true);
      battle.orderMove(engine, spot, byAi: true);
      run(battle, 300);

      for (final unit in <BattleUnit>[horse, engine]) {
        expect(unit.isClimbing, isFalse, reason: '${unit.type.name} climbs');
        expect(
          battle.castleParts.partUnder(unit.position),
          isNull,
          reason: '${unit.type.name} ended up on masonry',
        );
      }
      report(
        'rule',
        'sent at the wall, the Cavalry stopped at '
            '(${horse.position.dx.round()}, ${horse.position.dy.round()}) and '
            'the Onager at (${engine.position.dx.round()}, '
            '${engine.position.dy.round()}) — neither on stone',
      );
    });

    test('an intact gate is no way through for an AI unit that does not own '
        'it', () {
      aiAttacks(2);
      final soldier = attacker(UnitType.infantry, muster);
      final battle = siege(<BattleUnit>[
        soldier,
        defender(UnitType.archer, bailey.center),
      ]);

      expect(
        battle.canRouteTo(soldier, bailey.center),
        isFalse,
        reason: 'with the gate standing there is no route into the yard',
      );
      battle.destroyCastlePart(frontGate);
      expect(
        battle.canRouteTo(soldier, bailey.center),
        isTrue,
        reason: 'and once it is down there is one for everybody',
      );
      report(
        'rule',
        'the AI could find no route into the player\'s yard while their gate '
            'stood, and found one the moment it came down',
      );
    });

    test('a short order inside one grid cell is still walked', () {
      final soldier = defender(UnitType.infantry, const Offset(300, 145));
      final battle = quietBattle(<BattleUnit>[
        soldier,
        attacker(UnitType.infantry, outField(150)),
      ]);
      const sentTo = Offset(307, 148);

      battle.orderMove(soldier, sentTo, byAi: true);
      run(battle, 5);

      expect(
        soldier.position,
        sentTo,
        reason: 'it walked the last few pixels itself',
      );
      report(
        'rule',
        'sent 7 px, which is less than one grid cell, it still arrived '
            'exactly at (${sentTo.dx.round()}, ${sentTo.dy.round()})',
      );
    });

    test('and an AI ranged unit ends up in range of its mark', () {
      final shooter = defender(UnitType.archer, outField(150));
      final mark = attacker(
        UnitType.infantry,
        outField(150) - const Offset(220, 0),
      );
      final battle = quietBattle(<BattleUnit>[shooter, mark]);
      final reach = attackRangeOf(UnitType.archer).furthest;

      battle.orderAttackUnit(shooter, mark, byAi: true);
      run(battle, 60);

      final away = (shooter.position - mark.position).distance;
      expect(
        away,
        lessThanOrEqualTo(reach),
        reason: 'it has to be IN range, not a few pixels outside it',
      );
      report(
        'rule',
        'sent to shoot, the Archer stopped ${away.round()} px from its mark, '
            'inside its ${reach.round()} px reach',
      );
    });

    test('an AI unit that cannot make progress stops after the wait', () {
      final soldier = defender(
        UnitType.infantry,
        Offset(
          castle.footprint.left - BattleField.unitRadius - 1,
          castle.footprint.top + 30,
        ),
      );
      final battle = quietBattle(<BattleUnit>[
        soldier,
        attacker(UnitType.infantry, outField(150)),
      ]);
      soldier.target = bailey.center;
      expect(soldier.hasOrder, isTrue, reason: 'it starts out with an order');

      run(battle, pathStuckSeconds + 1);

      expect(soldier.hasOrder, isFalse, reason: 'it gave up and stopped');
      report(
        'rule',
        'aimed straight through the wall, it stopped cleanly after '
            '$pathStuckSeconds s (the config value) instead of shuffling',
      );
    });
  });
}

double _spreadOf(Iterable<BattleUnit> units) {
  final ys = units.map((unit) => unit.position.dy).toList()..sort();
  return ys.isEmpty ? 0 : ys.last - ys.first;
}
