import 'dart:ui' show Rect;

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
import 'package:nha_hau_le/battle/combat_rules.dart';
import 'package:nha_hau_le/battle/defender_ai.dart';
import 'package:nha_hau_le/battle/defender_ai_config.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

BattleUnit mine(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
  health: health,
);

BattleUnit theirs(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
);

BattleState assaultOn(
  int campaign,
  List<BattleUnit> units, {
  int seconds = 600,
}) => BattleState(
  units: units,
  startingSeconds: seconds,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

Castle get castle => BattleField.defenderCastle;
CastleRing get outerRing => castle.rings.first;

CastlePart get frontWall => CastlePart.wall(ring: 0, side: attackerComesFrom);
Rect get frontStone => outerRing.wallOn(attackerComesFrom);
CastlePart get frontGate => CastlePart.gate(ring: 0, side: attackerComesFrom);
CastlePart get southGate => CastlePart.gate(ring: 0, side: CastleSide.south);

Offset get outField =>
    Offset(castle.footprint.left - 200, castle.footprint.center.dy);

List<Offset> expectedPosts(int howMany) {
  final top = frontStone.top + wallArcherEndGap;
  final bottom = frontStone.bottom - wallArcherEndGap;
  if (howMany == 1) {
    return <Offset>[Offset(frontStone.center.dx, (top + bottom) / 2)];
  }
  final step = (bottom - top) / (howMany - 1);
  return <Offset>[
    for (var i = 0; i < howMany; i++)
      Offset(frontStone.center.dx, top + step * i),
  ];
}

void run(BattleState battle, double seconds) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (battle.isStopped) {
      return;
    }
  }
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

  group('0. it exists on campaign 3\'s defending side only', () {
    test('campaign 3 gets a garrison brain when the player attacks', () {
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.archer, frontStone.center),
      ]);

      expect(battle.defenderAi, isNotNull);
      expect(battle.attackerAi, isNull, reason: 'the player is attacking');
      expect(DefenderAi.side, BattleState.castleOwner);
      expect(campaignWithDefensiveTactics, 3);
    });

    test('campaign 3 gets NONE when the AI is the one attacking', () {
      playerBattleRole = BattleRole.defense;
      final battle = BattleState(
        units: <BattleUnit>[mine(UnitType.archer, const Offset(300, 180))],
        startingSeconds: 600,
        playerSide: BattleRole.defense,
        campaign: 3,
      );

      expect(
        battle.defenderAi,
        isNull,
        reason: 'the garrison being attacked is the player\'s own',
      );
      expect(battle.attackerAi, isNotNull);
    });

    test('it never commands the player, and the player never commands it', () {
      final ours = mine(UnitType.archer, frontStone.center);
      final theirUnit = theirs(UnitType.infantry, outField);
      final battle = assaultOn(3, <BattleUnit>[ours, theirUnit]);

      expect(battle.orderMove(theirUnit, outField), isTrue);
      expect(battle.orderMove(ours, outField), isFalse);
      expect(battle.orderMove(ours, outField, byAi: true), isTrue);
      expect(
        battle.orderMove(theirUnit, outField, byAi: true),
        isFalse,
        reason: 'the AI must never be able to command the player',
      );
      expect(battle.stopUnit(theirUnit), isTrue);
      expect(battle.stopUnit(ours), isFalse);
      expect(battle.stopUnit(ours, byAi: true), isTrue);
      expect(battle.stopUnit(theirUnit, byAi: true), isFalse);
    });
  });

  group('1. the Archers man the outer wall, evenly spaced', () {
    test('four Archers bunched at one end spread down the wall', () {
      final archers = <BattleUnit>[
        for (var i = 0; i < 4; i++)
          mine(
            UnitType.archer,
            Offset(frontStone.center.dx, frontStone.top + 20 + i * 6),
          ),
      ];
      final battle = assaultOn(3, archers);

      run(battle, 40);

      final posts = expectedPosts(4);
      final settled = archers.map((a) => a.position.dy).toList()..sort();
      for (var i = 0; i < 4; i++) {
        expect(
          settled[i],
          closeTo(posts[i].dy, BattleField.unitRadius + 1),
          reason: 'archer $i stood on its post',
        );
      }
      final gaps = <double>[
        for (var i = 1; i < 4; i++) settled[i] - settled[i - 1],
      ];
      for (final gap in gaps) {
        expect(gap, closeTo(gaps.first, 2), reason: 'even gaps: $gaps');
      }
      expect(gaps.first, greaterThan(BattleField.unitRadius * 2));
    });

    test('they really are on the wall, not beside it', () {
      final archers = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          mine(
            UnitType.archer,
            Offset(frontStone.center.dx, frontStone.top + 20 + i * 6),
          ),
      ];
      final battle = assaultOn(3, archers);

      run(battle, 40);

      for (final archer in archers) {
        expect(
          battle.castleParts.partUnder(archer.position),
          frontWall,
          reason: 'standing on the front wall itself',
        );
      }
    });

    test('a gap left by a fallen Archer is closed up', () {
      final archers = <BattleUnit>[
        for (var i = 0; i < 4; i++)
          mine(
            UnitType.archer,
            Offset(frontStone.center.dx, frontStone.top + 20 + i * 6),
          ),
      ];
      final battle = assaultOn(3, archers);
      run(battle, 40);
      final beforeLoss = archers.map((a) => a.position.dy).toList()..sort();

      archers[1].health = 0;
      run(battle, 40);

      final left = archers.where((a) => a.isAlive).toList();
      expect(left, hasLength(3));
      final after = left.map((a) => a.position.dy).toList()..sort();
      expect(
        after,
        isNot(beforeLoss.sublist(0, 3)),
        reason: 'the survivors shifted rather than leaving the hole',
      );
      for (final archer in left) {
        expect(
          battle.castleParts.partUnder(archer.position),
          frontWall,
          reason: 'still on the wall',
        );
      }
      for (var i = 1; i < 3; i++) {
        expect(
          after[i] - after[i - 1],
          greaterThan(BattleField.unitRadius * 2),
          reason: 'no two of them on top of each other: $after',
        );
      }
      expect(after.first, lessThan(frontStone.center.dy));
      expect(after.last, greaterThan(frontStone.center.dy));
    });

    test('no Archer is ever posted in the gateway', () {
      final gateStone = castle.gateFacing(attackerComesFrom).rect;
      expect(
        gateStone.center.dy,
        closeTo(frontStone.center.dy, 1),
        reason: 'the gateway really is across the middle of this wall',
      );
      final archers = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          mine(
            UnitType.archer,
            Offset(frontStone.center.dx, frontStone.top + 20 + i * 6),
          ),
      ];
      final battle = assaultOn(3, archers);

      run(battle, 40);

      for (final archer in archers) {
        expect(
          battle.castleParts.partUnder(archer.position),
          frontWall,
          reason: 'on the wall, not in the gateway at ${archer.position}',
        );
      }
    });

    test('only the wall\'s worth of them is posted; the rest are left be', () {
      expect(wallArcherCapacity, 4);
      final gateStone = castle.gateFacing(attackerComesFrom).rect;
      final overflow = <BattleUnit>[
        mine(UnitType.archer, Offset(gateStone.right + 20, gateStone.top)),
        mine(UnitType.archer, Offset(gateStone.right + 20, gateStone.bottom)),
      ];
      final onTheWall = <BattleUnit>[
        for (var i = 0; i < 4; i++)
          mine(
            UnitType.archer,
            Offset(frontStone.center.dx, frontStone.top + 30 + i * 60),
          ),
      ];
      final battle = assaultOn(3, <BattleUnit>[...onTheWall, ...overflow]);
      final stoodAt = overflow.map((a) => a.position).toList();

      run(battle, 40);

      for (var i = 0; i < overflow.length; i++) {
        expect(
          overflow[i].position,
          stoodAt[i],
          reason: 'the overflow Archer stayed behind the gate',
        );
      }
      expect(
        battle.castleParts.partUnder(overflow[0].position),
        isNot(frontWall),
      );
    });

    test('nobody is posted onto a wall that is finished with', () {
      final archer = mine(
        UnitType.archer,
        Offset(castle.courtyard.left + 20, castle.courtyard.center.dy),
      );
      final battle = assaultOn(3, <BattleUnit>[archer]);
      battle.destroyCastlePart(frontWall);
      final stoodAt = archer.position;

      run(battle, 20);

      expect(battle.defenderAi!.abandonedWalls, contains(frontWall));
      expect(
        archer.position,
        stoodAt,
        reason: 'it was not marched onto a breach',
      );
    });
  });

  group('2. off a wall that is about to come down', () {
    ({BattleState battle, List<BattleUnit> archers}) manned({int howMany = 3}) {
      final archers = <BattleUnit>[
        for (var i = 0; i < howMany; i++)
          mine(
            UnitType.archer,
            Offset(frontStone.center.dx, frontStone.top + 30 + i * 60),
          ),
      ];
      final battle = assaultOn(3, archers);
      run(battle, 40);
      return (battle: battle, archers: archers);
    }

    test('the threshold is 30% of a section\'s strength', () {
      expect(wallAbandonFraction, 0.30);
    });

    test('at 40% left they stay where they are', () {
      final game = manned();
      for (var i = 0; i < 3; i++) {
        game.battle.castleParts.hitWall(frontWall);
      }
      expect(game.battle.castleParts.strengthLeftOf(frontWall), 0.4);

      run(game.battle, 5);

      expect(game.battle.defenderAi!.abandonedWalls, isEmpty);
      for (final archer in game.archers) {
        expect(game.battle.castleParts.partUnder(archer.position), frontWall);
      }
    });

    test('at 20% left — a wall\'s last hit — everybody comes off', () {
      final game = manned();
      for (var i = 0; i < 4; i++) {
        game.battle.castleParts.hitWall(frontWall);
      }
      expect(
        game.battle.castleParts.strengthLeftOf(frontWall),
        closeTo(0.2, 0.001),
        reason: 'a wall is 5 whole hits, so 20% is the step below 30%',
      );

      run(game.battle, 1);
      expect(game.battle.defenderAi!.abandonedWalls, contains(frontWall));
      run(game.battle, 60);

      for (final archer in game.archers) {
        expect(
          game.battle.castleParts.partUnder(archer.position),
          isNull,
          reason: 'off the masonry altogether',
        );
        expect(
          rectHoldsPoint(outerRing.interior, archer.position),
          isTrue,
          reason: 'and inside the castle, in the bailey',
        );
      }
    });

    test('they stand clear of the section they came off', () {
      final game = manned();
      for (var i = 0; i < 4; i++) {
        game.battle.castleParts.hitWall(frontWall);
      }
      run(game.battle, 60);

      final stone = game.battle.castleParts.rectOf(frontWall)!;
      for (final archer in game.archers) {
        expect(
          distanceToRect(stone, archer.position),
          greaterThan(BattleField.unitRadius * 2),
          reason: 'well clear of the stone, not hugging it',
        );
      }
      expect(safeDistanceFromAFailingWall, wallDistrictReach);
    });

    test('a destroyed section is never manned again', () {
      final game = manned();
      run(game.battle, 1);
      game.battle.destroyCastlePart(frontWall);
      run(game.battle, 60);
      expect(game.battle.defenderAi!.abandonedWalls, contains(frontWall));

      run(game.battle, 60);

      for (final archer in game.archers.where((a) => a.isAlive)) {
        expect(
          game.battle.castleParts.partUnder(archer.position),
          isNot(frontWall),
        );
      }
    });

    test('a section stays abandoned: walls are never repaired', () {
      final game = manned();
      for (var i = 0; i < 4; i++) {
        game.battle.castleParts.hitWall(frontWall);
      }
      run(game.battle, 1);
      expect(game.battle.defenderAi!.abandonedWalls, contains(frontWall));

      run(game.battle, 30);

      expect(game.battle.defenderAi!.abandonedWalls, contains(frontWall));
    });
  });

  group('3. the Onager never fires from inside its own castle', () {
    test('it picks no target at all while it is inside', () {
      final onager = mine(UnitType.onager, castle.courtyard.center);
      final battle = assaultOn(3, <BattleUnit>[
        onager,
        theirs(UnitType.infantry, outField),
      ]);

      battle.tick(0.1);

      expect(battle.defenderAi!.onagerIsOutside, isFalse);
      expect(
        onager.attackTargetPart,
        isNull,
        reason: 'it would be its own wall',
      );
      expect(onager.orderedUnitId, isNull);
    });

    test('and it does its own walls no harm, however long it sits there', () {
      final onager = mine(UnitType.onager, castle.courtyard.center);
      final atTheFrontGate = theirs(UnitType.infantry, outField);
      final atTheSouthGate = theirs(UnitType.infantry, outField);
      final battle = assaultOn(3, <BattleUnit>[
        onager,
        theirs(UnitType.infantry, outField),
        atTheFrontGate,
        atTheSouthGate,
      ]);
      atTheFrontGate.position = battle.castleParts.rectOf(frontGate)!.center;
      atTheSouthGate.position = battle.castleParts.rectOf(southGate)!.center;

      final strengthBefore = <CastlePart, double>{
        for (final part in battle.castleParts.all)
          part: battle.castleParts.strengthLeftOf(part),
      };
      run(battle, 60);

      expect(battle.defenderAi!.onagerIsOutside, isFalse);
      for (final part in strengthBefore.keys) {
        expect(
          battle.castleParts.strengthLeftOf(part),
          strengthBefore[part],
          reason: '$part was not touched by its own side',
        );
      }
    });

    test('a standing attack order is taken off it when it is inside', () {
      final prey = theirs(UnitType.infantry, outField);
      final onager = mine(UnitType.onager, castle.courtyard.center);
      final battle = assaultOn(3, <BattleUnit>[onager, prey]);
      expect(battle.orderAttackUnit(onager, prey, byAi: true), isTrue);
      expect(onager.hasUnitOrder, isTrue);

      battle.tick(0.1);

      expect(
        onager.hasUnitOrder,
        isFalse,
        reason: 'no firing from inside the walls',
      );
    });

    test('with nothing outside the walls it stays put and idle', () {
      final onager = mine(UnitType.onager, castle.courtyard.center);
      final battle = assaultOn(3, <BattleUnit>[
        onager,
        theirs(
          UnitType.infantry,
          castle.courtyard.center + const Offset(60, 0),
        ),
      ]);
      final stoodAt = onager.position;

      run(battle, 20);

      expect(onager.position, stoodAt, reason: 'it did not set off anywhere');
      expect(onager.orderedUnitId, isNull);
      expect(battle.defenderAi!.leavingBy, isNull);
    });
  });

  group('4. out through a gate nobody is watching', () {
    test('it leaves, and ends up outside the walls', () {
      final onager = mine(UnitType.onager, castle.courtyard.center);
      final battle = assaultOn(3, <BattleUnit>[
        onager,
        theirs(UnitType.infantry, outField),
      ]);

      run(battle, 120);

      expect(battle.defenderAi!.onagerIsOutside, isTrue);
      expect(
        rectHoldsPoint(outerRing.interior, onager.position),
        isFalse,
        reason: 'properly out of the castle grounds',
      );
    });

    test('from a corner of the courtyard it uses the inner gate first', () {
      final corner = Offset(
        castle.courtyard.center.dx,
        castle.courtyard.bottom - 25,
      );
      final onager = mine(UnitType.onager, corner);
      final battle = assaultOn(3, <BattleUnit>[
        onager,
        theirs(UnitType.infantry, outField),
      ]);
      final innerGate = CastlePart.gate(ring: 1, side: CastleSide.west);
      expect(
        battle.castleParts.rectOf(innerGate),
        isNotNull,
        reason: 'the inner ring has its one gate',
      );

      battle.tick(0.1);
      expect(
        battle.defenderAi!.leavingBy,
        innerGate,
        reason: 'the inner gate is the first step out, not an outer one',
      );

      run(battle, 200);

      expect(
        battle.defenderAi!.onagerIsOutside,
        isTrue,
        reason: 'and it got all the way out in the end',
      );
    });

    test('it waits inside when every gate is watched', () {
      final onager = mine(UnitType.onager, castle.courtyard.center);
      final battle = assaultOn(3, <BattleUnit>[
        onager,
        theirs(UnitType.infantry, outField),
      ]);
      for (final gate in <CastlePart>[
        frontGate,
        southGate,
        CastlePart.gate(ring: 1, side: CastleSide.west),
      ]) {
        final stone = battle.castleParts.rectOf(gate);
        if (stone != null) {
          battle.units.add(theirs(UnitType.infantry, stone.center));
        }
      }
      final stoodAt = onager.position;

      run(battle, 30);

      expect(battle.defenderAi!.leavingBy, isNull, reason: 'no quiet gate');
      expect(battle.defenderAi!.onagerIsOutside, isFalse);
      expect(onager.position, stoodAt, reason: 'it waited inside');
    });

    test('a gate counts as watched out to an Archer\'s reach', () {
      expect(gateWatchedReach, 140);
      expect(
        gateWatchedReach,
        attackRangeOf(UnitType.archer).furthest,
        reason: 'the furthest any player troop can hit the gateway',
      );
    });

    test('it picks the nearest quiet gate it can get a route to', () {
      final frontStoneOfGate = castle.gateFacing(attackerComesFrom).rect;
      final onager = mine(
        UnitType.onager,
        Offset(outerRing.interior.left + 240, frontStoneOfGate.center.dy),
      );
      final battle = assaultOn(3, <BattleUnit>[
        onager,
        theirs(UnitType.infantry, outField),
      ]);
      final southStone = battle.castleParts.rectOf(southGate)!;
      final frontGateStone = battle.castleParts.rectOf(frontGate)!;
      expect(
        distanceToRect(southStone, onager.position),
        lessThan(distanceToRect(frontGateStone, onager.position)),
        reason: 'the south gate really is the nearer one',
      );
      expect(
        battle.canRouteTo(onager, southStone.center),
        isTrue,
        reason: 'and it can now get a route round the inner ring to it',
      );

      battle.tick(0.1);

      expect(
        battle.defenderAi!.leavingBy,
        southGate,
        reason: 'so the nearest quiet gate it can reach is the south one',
      );
    });

    test('and on a one-ring castle it simply walks out of the one gate', () {
      currentCampaign = 2;
      final oneRing = BattleField.defenderCastle;
      expect(oneRing.rings, hasLength(1));
      final onager = mine(UnitType.onager, oneRing.courtyard.center);
      final battle = BattleState(
        units: <BattleUnit>[
          onager,
          theirs(
            UnitType.infantry,
            Offset(oneRing.footprint.left - 200, oneRing.footprint.center.dy),
          ),
        ],
        startingSeconds: 600,
        playerSide: BattleRole.offense,
        campaign: 3,
        castle: oneRing,
        random: const FixedRandom(doubleValue: 1),
      );

      run(battle, 120);

      expect(battle.defenderAi!.onagerIsOutside, isTrue);
    });
  });

  group('5. outside, it shoots units from its own full range', () {
    ({BattleState battle, BattleUnit onager}) outside(
      List<BattleUnit> enemies, {
      Offset? at,
    }) {
      final onager = mine(
        UnitType.onager,
        at ?? Offset(castle.footprint.left - 60, castle.footprint.center.dy),
      );
      final battle = assaultOn(3, <BattleUnit>[onager, ...enemies]);
      battle.tick(0.1);
      return (battle: battle, onager: onager);
    }

    test('its range is its OWN maximum, 220, not an Archer\'s 140', () {
      expect(aiFiringRangeOf(UnitType.onager), 220);
      expect(aiFiringRangeOf(UnitType.archer), 140);
      expect(attackRangeOf(UnitType.onager).nearest, 130);
    });

    test('it is given the order to shoot at a unit outside the walls', () {
      final prey = theirs(UnitType.infantry, outField);
      final game = outside(<BattleUnit>[prey]);

      run(game.battle, 2);

      expect(
        game.onager.orderedUnitId,
        prey.id,
        reason: 'an order is the only way a siege engine shoots a unit',
      );
      expect(prey.health, lessThan(fullHealth), reason: 'and it fired');
      expect(game.battle.isStopped, isFalse);
    });

    test('it fires once a second, not once a frame', () {
      final prey = theirs(UnitType.infantry, outField);
      final game = outside(<BattleUnit>[prey]);

      run(game.battle, 3);

      final lost = fullHealth - prey.health;
      final onePerSecond = damagePerHit(UnitType.onager, UnitType.infantry);
      expect(
        lost,
        lessThanOrEqualTo(onePerSecond * 4),
        reason: 'about three hits in three seconds, not thirty: lost $lost',
      );
      expect(lost, greaterThan(0), reason: 'but it did fire');
      expect(attackRate, 1);
    });

    test('it fires from inside its range band, never closer than 130', () {
      final prey = theirs(UnitType.infantry, outField);
      final game = outside(<BattleUnit>[prey]);

      run(game.battle, 2);

      final away = (prey.position - game.onager.position).distance;
      expect(
        attackRangeOf(UnitType.onager).reaches(away),
        isTrue,
        reason: 'it stood where it could actually shoot: $away px',
      );
      expect(
        away,
        greaterThan(attackRangeOf(UnitType.infantry).furthest),
        reason: 'and nowhere near melee reach',
      );
    });

    test('it walks out to its full range of a target too far off', () {
      final faraway = theirs(
        UnitType.infantry,
        Offset(BattleField.whole.left + 10, castle.footprint.center.dy),
      );
      final game = outside(<BattleUnit>[faraway]);
      final away = (faraway.position - game.onager.position).distance;
      expect(
        away,
        greaterThan(aiFiringRangeOf(UnitType.onager)),
        reason: 'out of range to begin with',
      );

      tickOnce(game.battle);

      expect(game.onager.target, isNotNull, reason: 'it was given a walk');
      expect(
        (game.onager.target! - faraway.position).distance,
        closeTo(aiFiringRangeOf(UnitType.onager), 1),
        reason: 'aimed at exactly its furthest reach',
      );
    });

    test('a player unit that has got INSIDE is not shot at', () {
      final inside = theirs(
        UnitType.infantry,
        Offset(outerRing.interior.left + 40, outerRing.interior.center.dy),
      );
      final game = outside(<BattleUnit>[inside]);

      run(game.battle, 20);

      expect(
        game.onager.orderedUnitId,
        isNull,
        reason: 'shooting in there would be firing into its own castle',
      );
      expect(inside.health, fullHealth);
    });

    test('an attacker standing ON the wall is not outside either', () {
      final onTheWall = theirs(UnitType.infantry, frontStone.center);
      final game = outside(<BattleUnit>[onTheWall]);

      run(game.battle, 10);

      expect(game.onager.orderedUnitId, isNull);
    });

    test(
      'it steps back the attacker AI\'s retreat distance when approached',
      () {
        final prey = theirs(UnitType.infantry, outField);
        final game = outside(<BattleUnit>[prey]);

        final rusher = theirs(
          UnitType.infantry,
          game.onager.position + const Offset(-60, 0),
        );
        game.battle.units.add(rusher);
        final stoodAt = game.onager.position;
        game.battle.tick(0.1);

        expect(onagerRetreatDistance, 45);
        expect(
          game.onager.target,
          isNotNull,
          reason: 'it was told to back off',
        );
        expect(
          (game.onager.target! - stoodAt).distance,
          closeTo(onagerRetreatDistance, 0.5),
        );
        expect(
          (game.onager.target! - rusher.position).distance,
          greaterThan((stoodAt - rusher.position).distance),
          reason: 'away from the rusher, not towards it',
        );
      },
    );

    test('the retreat trigger is the one the attacker AI already uses', () {
      expect(sallyThreatReach, 110);
    });
  });

  group('6. campaigns 1 and 2 are untouched', () {
    test('neither gets a garrison brain at all', () {
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        expect(hasDefensiveTactics(campaign), isFalse);
        expect(
          assaultOn(campaign, <BattleUnit>[
            mine(UnitType.archer, BattleField.defenderCastle.courtyard.center),
          ]).defenderAi,
          isNull,
          reason: 'campaign $campaign',
        );
      }
    });

    test('their defenders still stand exactly where they were deployed', () {
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        final yard = BattleField.defenderCastle.courtyard;
        final wall = BattleField.defenderCastle.outerRing.wallOn(
          attackerComesFrom,
        );
        final archer = mine(
          UnitType.archer,
          Offset(wall.center.dx, wall.top + 20),
        );
        final foot = mine(UnitType.infantry, yard.center);
        final battle = assaultOn(campaign, <BattleUnit>[
          archer,
          foot,
          theirs(
            UnitType.infantry,
            Offset(
              BattleField.defenderCastle.footprint.left - 200,
              yard.center.dy,
            ),
          ),
        ]);
        final stood = <Offset>[archer.position, foot.position];

        run(battle, 30);

        expect(archer.position, stood[0], reason: 'campaign $campaign archer');
        expect(foot.position, stood[1], reason: 'campaign $campaign infantry');
      }
    });

    test('and their Onager still does nothing inside, as before', () {
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        final yard = BattleField.defenderCastle.courtyard;
        final onager = mine(UnitType.onager, yard.center);
        final battle = assaultOn(campaign, <BattleUnit>[
          onager,
          theirs(
            UnitType.infantry,
            Offset(
              BattleField.defenderCastle.footprint.left - 200,
              yard.center.dy,
            ),
          ),
        ]);
        final stoodAt = onager.position;

        run(battle, 30);

        expect(onager.position, stoodAt, reason: 'campaign $campaign');
        expect(onager.orderedUnitId, isNull);
        expect(
          onager.attackTargetPart,
          isNull,
          reason: 'the engine already refuses it its own castle',
        );
      }
    });
  });
}

void tickOnce(BattleState battle) => battle.tick(0.1);
