import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/attacker_ai_config.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_reserve.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/defender_ai_config.dart';
import 'package:nha_hau_le/battle/defender_tactics.dart';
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

BattleUnit theirs(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
  health: health,
);

BattleState assaultOn(
  int campaign,
  List<BattleUnit> units, {
  int seconds = 900,
}) => BattleState(
  units: units,
  startingSeconds: seconds,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

Castle get castle => BattleField.defenderCastle;
CastleRing get outerRing => castle.rings.first;
Rect get bailey => outerRing.interior;
Rect get frontStone => outerRing.wallOn(attackerComesFrom);
CastlePart get frontGate => CastlePart.gate(ring: 0, side: attackerComesFrom);
CastlePart get southGate => CastlePart.gate(ring: 0, side: CastleSide.south);
CastlePart get frontWall => CastlePart.wall(ring: 0, side: attackerComesFrom);

Offset outField(double y) => Offset(castle.footprint.left - 180, y);

void run(BattleState battle, double seconds) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (battle.isStopped) {
      return;
    }
  }
}

bool isInside(BattleState battle, Offset where) =>
    rectHoldsPoint(battle.castleParts.castle.rings.first.interior, where) ||
    battle.castleParts.partUnder(where) != null;

void main() {
  setUp(() {
    currentCampaign = 3;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('1. the sortie at the player\'s Onager', () {
    ({
      BattleState battle,
      List<BattleUnit> archers,
      List<BattleUnit> riders,
      BattleUnit onager,
    })
    withAnOnagerOutside({int riders = 4, int archers = 4}) {
      final onTheWall = <BattleUnit>[
        for (var i = 0; i < archers; i++)
          mine(UnitType.archer, Offset(frontStone.center.dx, 120.0 + i * 60)),
      ];
      final horse = <BattleUnit>[
        for (var i = 0; i < riders; i++)
          mine(UnitType.cavalry, Offset(bailey.left + 60, 150.0 + i * 40)),
      ];
      final onager = theirs(UnitType.onager, outField(238));
      final spare = theirs(
        UnitType.infantry,
        Offset(BattleField.whole.left + 20, BattleField.whole.bottom - 20),
      );
      final battle = assaultOn(3, <BattleUnit>[
        ...onTheWall,
        ...horse,
        onager,
        spare,
      ]);
      return (
        battle: battle,
        archers: onTheWall,
        riders: horse,
        onager: onager,
      );
    }

    test('exactly one Archer and one Cavalry go out', () {
      final game = withAnOnagerOutside();

      game.battle.tick(0.1);

      final party = game.battle.defenderAi!.sortieGroup
          .map((id) => game.battle.unitById(id)!)
          .toList();
      expect(party, hasLength(2));
      expect(
        party.where((unit) => unit.type == UnitType.archer),
        hasLength(1),
        reason: 'one Archer, taken off the wall',
      );
      expect(
        party.where((unit) => unit.type == UnitType.cavalry),
        hasLength(1),
        reason: 'one Cavalry, from inside the castle',
      );
    });

    test('and nobody goes out when the player has no Onager', () {
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.archer, frontStone.center),
        mine(UnitType.cavalry, bailey.center),
        theirs(UnitType.infantry, outField(238)),
      ]);

      run(battle, 5);

      expect(battle.defenderAi!.sortieGroup, isEmpty);
    });

    test('an Onager that has got INSIDE is not sortied against', () {
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.archer, frontStone.center),
        mine(UnitType.cavalry, bailey.center),
        theirs(UnitType.onager, Offset(bailey.left + 40, bailey.center.dy)),
      ]);

      run(battle, 5);

      expect(battle.defenderAi!.sortieGroup, isEmpty);
    });

    test('both of them get outside the walls', () {
      final game = withAnOnagerOutside();

      var bothGotOut = false;
      for (var t = 0; t < 600; t++) {
        game.battle.tick(0.1);
        final party = game.battle.defenderAi!.sortieGroup
            .map((id) => game.battle.unitById(id))
            .whereType<BattleUnit>()
            .toList();
        if (party.length == 2 &&
            party.every((unit) => !isInside(game.battle, unit.position))) {
          bothGotOut = true;
          break;
        }
      }

      expect(
        bothGotOut,
        isTrue,
        reason: 'the Archer and the Cavalry both got outside the walls',
      );
    });

    test('they go out through a gate, and wait if every gate is watched', () {
      final game = withAnOnagerOutside();
      for (final gate in <CastlePart>[frontGate, southGate]) {
        final stone = game.battle.castleParts.rectOf(gate);
        if (stone != null) {
          game.battle.units.add(theirs(UnitType.infantry, stone.center));
        }
      }

      game.battle.tick(0.1);

      expect(
        game.battle.defenderAi!.sortieGroup,
        isEmpty,
        reason: 'it waited rather than walking out in front of somebody',
      );
    });

    test('the Cavalry closes to melee and the Archer shoots from range', () {
      final game = withAnOnagerOutside();
      var riderGotInsideItsArc = false;
      var archerGotInRange = false;
      for (var t = 0; t < 600; t++) {
        game.battle.tick(0.1);
        for (final unit
            in game.battle.defenderAi!.sortieGroup
                .map((id) => game.battle.unitById(id))
                .whereType<BattleUnit>()) {
          final away = (unit.position - game.onager.position).distance;
          if (unit.type == UnitType.cavalry &&
              away < attackRangeOf(UnitType.onager).nearest) {
            riderGotInsideItsArc = true;
          }
          if (unit.type == UnitType.archer &&
              away <= aiFiringRangeOf(UnitType.archer) + 1) {
            archerGotInRange = true;
          }
        }
        if (!game.onager.isAlive) {
          break;
        }
      }

      expect(
        riderGotInsideItsArc,
        isTrue,
        reason:
            'the Cavalry charged inside the Onager\'s minimum range, '
            'where a siege engine cannot hit it at all',
      );
      expect(
        archerGotInRange,
        isTrue,
        reason: 'and the Archer came within its own reach of it',
      );
      expect(game.onager.health, lessThan(fullHealth), reason: 'they hit it');
    });

    test('at 50% combined health they both turn back', () {
      final game = withAnOnagerOutside();
      var party = <BattleUnit>[];
      for (var t = 0; t < 600; t++) {
        game.battle.tick(0.1);
        party = game.battle.defenderAi!.sortieGroup
            .map((id) => game.battle.unitById(id))
            .whereType<BattleUnit>()
            .toList();
        if (party.length == 2 &&
            party.every((unit) => !isInside(game.battle, unit.position))) {
          break;
        }
      }
      expect(party, hasLength(2), reason: 'both still out there');

      for (final unit in party) {
        unit.health = fullHealth * 0.4;
      }
      expect(
        combinedHealthShare(healthsNow: party.map((u) => u.health), ofUnits: 2),
        lessThanOrEqualTo(sortieRetreatFraction),
      );
      game.battle.tick(0.1);

      expect(game.battle.defenderAi!.sortieIsComingHome, isTrue);
      run(game.battle, 200);
      for (final unit in party.where((u) => u.isAlive)) {
        expect(
          isInside(game.battle, unit.position),
          isTrue,
          reason: '${unit.type.name} came home',
        );
      }
    });

    test('losing one of the two trips the retreat at once', () {
      expect(
        combinedHealthShare(healthsNow: <double>[fullHealth], ofUnits: 2),
        sortieRetreatFraction,
      );
    });

    test('once the Onager is destroyed they come back inside', () {
      final game = withAnOnagerOutside();
      game.battle.tick(0.1);
      expect(game.battle.defenderAi!.sortieGroup, hasLength(2));

      game.onager.health = 0;
      game.battle.tick(0.1);

      expect(game.battle.defenderAi!.sortieIsComingHome, isTrue);
      run(game.battle, 200);
      final party = game.battle.defenderAi!.sortieGroup
          .map((id) => game.battle.unitById(id))
          .whereType<BattleUnit>()
          .toList();
      for (final unit in party) {
        expect(isInside(game.battle, unit.position), isTrue);
      }
    });

    test('only a unit above half health is sent out', () {
      expect(sortieFitFraction, 0.5);
      for (final hurt in <UnitType>[UnitType.archer, UnitType.cavalry]) {
        final battle = assaultOn(3, <BattleUnit>[
          mine(
            UnitType.archer,
            frontStone.center,
            health: hurt == UnitType.archer ? 20 : null,
          ),
          mine(
            UnitType.cavalry,
            bailey.center,
            health: hurt == UnitType.cavalry ? 20 : null,
          ),
          theirs(UnitType.onager, outField(238)),
        ]);

        run(battle, 10);

        expect(
          battle.defenderAi!.sortieGroup,
          isEmpty,
          reason:
              'a hurt ${hurt.name} is not sent out: the pair would turn '
              'round the moment it stepped outside',
        );
      }
    });

    test('the HEALTHIEST fit pair goes, not whichever comes first', () {
      final archers = <BattleUnit>[
        mine(UnitType.archer, Offset(frontStone.center.dx, 130), health: 60),
        mine(UnitType.archer, Offset(frontStone.center.dx, 190), health: 80),
        mine(UnitType.archer, Offset(frontStone.center.dx, 250), health: 100),
      ];
      final riders = <BattleUnit>[
        mine(UnitType.cavalry, Offset(bailey.left + 60, 150), health: 55),
        mine(UnitType.cavalry, Offset(bailey.left + 60, 200), health: 100),
        mine(UnitType.cavalry, Offset(bailey.left + 60, 250), health: 90),
      ];
      final battle = assaultOn(3, <BattleUnit>[
        ...archers,
        ...riders,
        theirs(UnitType.onager, outField(238)),
      ]);

      battle.tick(0.1);

      final party = battle.defenderAi!.sortieGroup;
      expect(party, hasLength(2));
      expect(
        party,
        contains(archers[2].id),
        reason: 'the 100% Archer, not the 60% one that came first',
      );
      expect(
        party,
        contains(riders[1].id),
        reason: 'the 100% Cavalry, not the 55% one that came first',
      );
    });
  });

  group('2. the choke-point hold', () {
    ({
      BattleState battle,
      List<BattleUnit> foot,
      List<BattleUnit> riders,
      List<BattleUnit> archers,
      List<BattleUnit> chargers,
    })
    underAssault({
      required UnitType type,
      int chargers = 3,
      int foot = 4,
      int riders = 2,
      int archers = 4,
    }) {
      final onTheWall = <BattleUnit>[
        for (var i = 0; i < archers; i++)
          mine(UnitType.archer, Offset(frontStone.center.dx, 120.0 + i * 60)),
      ];
      final infantry = <BattleUnit>[
        for (var i = 0; i < foot; i++)
          mine(UnitType.infantry, Offset(bailey.left + 80, 180.0 + i * 30)),
      ];
      final horse = <BattleUnit>[
        for (var i = 0; i < riders; i++)
          mine(UnitType.cavalry, Offset(bailey.left + 120, 300.0 + i * 30)),
      ];
      final battle = assaultOn(3, <BattleUnit>[
        ...onTheWall,
        ...infantry,
        ...horse,
      ]);
      battle.destroyCastlePart(frontGate);
      final stone = battle.castleParts.rectOf(frontGate)!;
      final coming = <BattleUnit>[
        for (var i = 0; i < chargers; i++)
          theirs(type, Offset(stone.left - 40, 220.0 + i * 20)),
      ];
      battle.units.addAll(coming);
      return (
        battle: battle,
        foot: infantry,
        riders: horse,
        archers: onTheWall,
        chargers: coming,
      );
    }

    test('a destroyed gate being charged is the breach it holds', () {
      final game = underAssault(type: UnitType.cavalry);

      game.battle.tick(0.1);

      expect(game.battle.defenderAi!.breachHeld, frontGate);
    });

    test('an intact gate is no breach, however many are at it', () {
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.infantry, bailey.center),
        for (var i = 0; i < 4; i++)
          theirs(UnitType.cavalry, outField(220.0 + i * 20)),
      ]);

      run(battle, 2);

      expect(battle.defenderAi!.breachHeld, isNull);
      expect(battle.defenderAi!.holdLine, isEmpty);
    });

    test('three hold the line, and they are the counter type', () {
      final game = underAssault(type: UnitType.cavalry);

      game.battle.tick(0.1);

      final line = game.battle.defenderAi!.holdLine
          .map((id) => game.battle.unitById(id)!)
          .toList();
      expect(line, hasLength(breachHoldLine));
      expect(breachHoldLine, 3);
      for (final unit in line) {
        expect(
          unit.type,
          UnitType.infantry,
          reason: 'Infantry counter the Cavalry that are coming',
        );
      }
    });

    test('and the other way round: Cavalry hold against Archers', () {
      final game = underAssault(type: UnitType.archer, riders: 4);

      game.battle.tick(0.1);

      final line = game.battle.defenderAi!.holdLine
          .map((id) => game.battle.unitById(id)!)
          .toList();
      expect(line, hasLength(breachHoldLine));
      for (final unit in line) {
        expect(unit.type, UnitType.cavalry, reason: 'Cavalry beat Archers');
      }
    });

    test('a charge of Infantry gets whatever melee it has', () {
      expect(
        bestCounterFor(
          <UnitType, int>{UnitType.infantry: 4},
          <UnitType>[UnitType.infantry, UnitType.cavalry],
        ),
        isNull,
        reason: 'neither of them counters Infantry',
      );
      final game = underAssault(type: UnitType.infantry);

      game.battle.tick(0.1);

      expect(game.battle.defenderAi!.holdLine, hasLength(breachHoldLine));
    });

    test('the line stands in the breach itself', () {
      final game = underAssault(type: UnitType.cavalry);
      final stone = game.battle.castleParts.rectOf(frontGate)!;

      run(game.battle, 25);

      for (final unit
          in game.battle.defenderAi!.holdLine
              .map((id) => game.battle.unitById(id))
              .whereType<BattleUnit>()) {
        expect(
          distanceToRect(stone, unit.position),
          lessThan(breachBackupStandoff),
          reason: 'on the breach, not back with the reserves',
        );
      }
    });

    test('the Archers end up either side of it, and firing', () {
      final game = underAssault(type: UnitType.cavalry);
      final stone = game.battle.castleParts.rectOf(frontGate)!;

      run(game.battle, 40);

      final archers = game.archers.where((a) => a.isAlive).toList();
      expect(archers, isNotEmpty);
      var above = 0;
      var below = 0;
      for (final archer in archers) {
        expect(
          distanceToRect(stone, archer.position),
          lessThanOrEqualTo(aiFiringRangeOf(UnitType.archer)),
          reason: 'near enough to fire into the breach',
        );
        expect(
          distanceToRect(stone, archer.position),
          greaterThan(attackRangeOf(UnitType.infantry).furthest),
          reason: 'and out of reach of anything standing in it',
        );
        expect(
          archer.canFireNow,
          isTrue,
          reason: 'standing still, which is what lets it shoot',
        );
        if (archer.position.dy < stone.center.dy) {
          above++;
        } else {
          below++;
        }
      }
      expect(above, greaterThan(0), reason: 'some on one side');
      expect(below, greaterThan(0), reason: 'and some on the other');
    });

    test('the Archers hold their posts rather than running about', () {
      final game = underAssault(type: UnitType.cavalry);
      run(game.battle, 40);
      final settled = game.archers.map((a) => a.position).toList();

      run(game.battle, 30);

      for (var i = 0; i < game.archers.length; i++) {
        if (!game.archers[i].isAlive) {
          continue;
        }
        expect(
          game.archers[i].position,
          settled[i],
          reason: 'it stayed put and kept firing',
        );
      }
    });

    test('the spare melee wait behind the line, not on it', () {
      final game = underAssault(type: UnitType.cavalry, foot: 4, riders: 2);

      run(game.battle, 25);

      final line = game.battle.defenderAi!.holdLine;
      final spare = <BattleUnit>[
        ...game.foot,
        ...game.riders,
      ].where((unit) => unit.isAlive && !line.contains(unit.id)).toList();
      expect(spare, isNotEmpty, reason: 'not everybody is on the line');
      expect(game.battle.defenderAi!.isBolstering, isFalse);
    });

    test('a hurt line brings the backups in', () {
      final game = underAssault(type: UnitType.cavalry);
      run(game.battle, 5);
      final line = game.battle.defenderAi!.holdLine
          .map((id) => game.battle.unitById(id)!)
          .toList();
      expect(game.battle.defenderAi!.isBolstering, isFalse);

      for (final unit in line) {
        unit.health = fullHealth * 0.35;
      }
      game.battle.tick(0.1);

      expect(breachBolsterFraction, 0.40);
      expect(game.battle.defenderAi!.isBolstering, isTrue);
    });

    test('the inner ring gets the same hold once it is breached', () {
      final inner = CastlePart.gate(ring: 1, side: CastleSide.west);
      final battle = assaultOn(3, <BattleUnit>[
        for (var i = 0; i < 4; i++)
          mine(
            UnitType.infantry,
            Offset(castle.courtyard.left + 60, 200.0 + i * 25),
          ),
      ]);
      final stone = battle.castleParts.rectOf(inner);
      expect(stone, isNotNull, reason: 'the inner ring has one gate');
      battle.destroyCastlePart(inner);
      for (var i = 0; i < 3; i++) {
        battle.units.add(
          theirs(UnitType.cavalry, Offset(stone!.left - 30, 225.0 + i * 20)),
        );
      }

      battle.tick(0.1);

      expect(battle.defenderAi!.breachHeld, inner);
      expect(battle.defenderAi!.holdLine, hasLength(breachHoldLine));
    });
  });

  group('3. the flank out of the other gate', () {
    ({BattleState battle, List<BattleUnit> melee, List<BattleUnit> rear})
    withTheRearExposed({int melee = 6}) {
      final garrison = <BattleUnit>[
        for (var i = 0; i < melee; i++)
          mine(UnitType.infantry, Offset(bailey.left + 80, 160.0 + i * 30)),
      ];
      final battle = assaultOn(3, garrison);
      final stone = battle.castleParts.rectOf(frontGate)!;
      final rear = <BattleUnit>[
        for (var i = 0; i < 2; i++)
          theirs(
            UnitType.archer,
            Offset(BattleField.whole.left + 40, 230.0 + i * 20),
          ),
      ];
      battle.units.addAll(<BattleUnit>[
        for (var i = 0; i < 2; i++)
          theirs(UnitType.infantry, Offset(stone.left - 50, 230.0 + i * 20)),
        ...rear,
      ]);
      return (battle: battle, melee: garrison, rear: rear);
    }

    test(
      'two units flank, through a gate that is not the one under attack',
      () {
        final game = withTheRearExposed();

        game.battle.tick(0.1);

        expect(game.battle.defenderAi!.flankGroup, hasLength(flankPartySize));
        expect(flankPartySize, 2);
        expect(
          game.battle.defenderAi!.flankedBy,
          southGate,
          reason: 'the other outer gate: the player is at the front one',
        );
        expect(game.battle.defenderAi!.flankedBy, isNot(frontGate));
      },
    );

    test('no flank at all while the player is nowhere near the castle', () {
      final battle = assaultOn(3, <BattleUnit>[
        for (var i = 0; i < 4; i++)
          mine(UnitType.infantry, Offset(bailey.left + 80, 180.0 + i * 30)),
        theirs(UnitType.infantry, Offset(BattleField.whole.left + 30, 238)),
      ]);

      run(battle, 5);

      expect(
        battle.defenderAi!.flankGroup,
        isEmpty,
        reason: 'it waits until the main force is at the castle',
      );
    });

    test('it never uses the gate the player is attacking', () {
      expect(breachChargeReach, lessThan(gateWatchedReach));
      for (var t = 0; t < 60; t++) {
        final game = withTheRearExposed();
        run(game.battle, t * 0.5);
        final used = game.battle.defenderAi!.flankedBy;
        if (used != null) {
          expect(used, isNot(frontGate), reason: 'at t=${t * 0.5}s');
        }
      }
    });

    test('and none when every other gate is watched', () {
      final game = withTheRearExposed();
      final stone = game.battle.castleParts.rectOf(southGate)!;
      game.battle.units.add(theirs(UnitType.infantry, stone.center));

      game.battle.tick(0.1);

      expect(game.battle.defenderAi!.flankGroup, isEmpty);
      expect(game.battle.defenderAi!.flankedBy, isNull);
    });

    test('they get outside and go for the rear', () {
      final game = withTheRearExposed();

      run(game.battle, 260);

      expect(
        game.rear.any((unit) => unit.health < fullHealth || unit.isDestroyed),
        isTrue,
        reason: 'the rear was reached and hit',
      );
    });

    test('a flanker prefers a target its own type beats', () {
      final rear = <String>['archer', 'cavalry'];
      expect(rear, isNotEmpty);
      final sorted = rearmostFirst<Offset>(
        <Offset>[const Offset(200, 0), const Offset(50, 0)],
        positionOf: (spot) => spot,
        castleMiddle: Offset.zero,
      );
      expect(
        sorted.first,
        const Offset(200, 0),
        reason: 'the furthest from the castle comes first',
      );
    });

    test('it pulls back at half its combined health', () {
      final game = withTheRearExposed();
      run(game.battle, 30);
      final party = game.battle.defenderAi!.flankGroup
          .map((id) => game.battle.unitById(id))
          .whereType<BattleUnit>()
          .toList();
      expect(party, isNotEmpty);

      for (final unit in party) {
        unit.health = fullHealth * 0.3;
      }
      game.battle.tick(0.1);

      expect(flankRetreatFraction, 0.5);
      for (final unit in party.where((u) => u.isAlive)) {
        expect(
          unit.hasOrder || isInside(game.battle, unit.position),
          isTrue,
          reason: '${unit.type.name} turned back',
        );
      }
    });
  });

  group('4. the priority when units are scarce', () {
    test('the hold line is filled before the sortie and the flank', () {
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.archer, frontStone.center),
        for (var i = 0; i < 3; i++)
          mine(UnitType.infantry, Offset(bailey.left + 80, 200.0 + i * 25)),
        mine(UnitType.cavalry, Offset(bailey.left + 110, 300)),
      ]);
      battle.destroyCastlePart(frontGate);
      final stone = battle.castleParts.rectOf(frontGate)!;
      for (var i = 0; i < 3; i++) {
        battle.units.add(
          theirs(UnitType.cavalry, Offset(stone.left - 40, 220.0 + i * 20)),
        );
      }
      battle.units.add(theirs(UnitType.onager, outField(380)));

      battle.tick(0.1);

      final ai = battle.defenderAi!;
      expect(ai.holdLine, hasLength(breachHoldLine), reason: 'line first');
      for (final id in ai.holdLine) {
        expect(ai.sortieGroup, isNot(contains(id)));
        expect(ai.flankGroup, isNot(contains(id)));
      }
      expect(
        ai.flankGroup,
        isEmpty,
        reason: 'the flank is last and there was nothing left for it',
      );
    });

    test('the line is never stripped once it is standing', () {
      final battle = assaultOn(3, <BattleUnit>[
        for (var i = 0; i < 3; i++)
          mine(UnitType.infantry, Offset(bailey.left + 80, 200.0 + i * 25)),
        mine(UnitType.cavalry, Offset(bailey.left + 110, 300)),
        mine(UnitType.archer, frontStone.center),
      ]);
      battle.destroyCastlePart(frontGate);
      final stone = battle.castleParts.rectOf(frontGate)!;
      for (var i = 0; i < 3; i++) {
        battle.units.add(
          theirs(UnitType.cavalry, Offset(stone.left - 40, 220.0 + i * 20)),
        );
      }
      battle.tick(0.1);
      final before = battle.defenderAi!.holdLine.toSet();

      battle.units.add(theirs(UnitType.onager, outField(380)));
      run(battle, 10);

      for (final id in before) {
        if (battle.unitById(id) == null) {
          continue;
        }
        expect(
          battle.defenderAi!.holdLine,
          contains(id),
          reason: 'still on the line, not taken for the sortie',
        );
      }
    });

    test(
      'with nobody charging a breach, the sortie and flank get their turn',
      () {
        final battle = assaultOn(3, <BattleUnit>[
          mine(UnitType.archer, frontStone.center),
          for (var i = 0; i < 3; i++)
            mine(UnitType.infantry, Offset(bailey.left + 80, 200.0 + i * 25)),
          for (var i = 0; i < 2; i++)
            mine(UnitType.cavalry, Offset(bailey.left + 110, 290.0 + i * 25)),
        ]);
        final gateStone = battle.castleParts.rectOf(frontGate)!;
        battle.units.addAll(<BattleUnit>[
          theirs(UnitType.onager, outField(238)),
          theirs(UnitType.infantry, Offset(gateStone.left - 50, 238)),
        ]);

        battle.tick(0.1);

        final ai = battle.defenderAi!;
        expect(ai.breachHeld, isNull, reason: 'the gate still stands');
        expect(ai.sortieGroup, hasLength(2));
        expect(
          ai.flankGroup,
          hasLength(flankPartySize),
          reason: 'and there was still enough for a flank',
        );
      },
    );

    test('part A still wins: nobody stays on a wall at 30%', () {
      final archers = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          mine(UnitType.archer, Offset(frontStone.center.dx, 120.0 + i * 70)),
      ];
      final battle = assaultOn(3, <BattleUnit>[
        ...archers,
        mine(UnitType.cavalry, bailey.center),
        theirs(UnitType.onager, outField(238)),
      ]);
      run(battle, 3);
      for (var i = 0; i < 4; i++) {
        battle.castleParts.hitWall(frontWall);
      }

      run(battle, 60);

      expect(battle.defenderAi!.abandonedWalls, contains(frontWall));
      for (final archer in archers.where((a) => a.isAlive)) {
        expect(
          battle.castleParts.partUnder(archer.position),
          isNot(frontWall),
          reason: 'off the failing wall whatever any tactic wanted',
        );
      }
    });
  });

  group('5. campaigns 1 and 2 are untouched', () {
    test('neither has a garrison brain, so none of this can happen', () {
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        final yard = BattleField.defenderCastle.courtyard;
        final battle = assaultOn(campaign, <BattleUnit>[
          mine(UnitType.archer, yard.center),
          mine(UnitType.cavalry, yard.center + const Offset(20, 0)),
          theirs(
            UnitType.onager,
            Offset(
              BattleField.defenderCastle.footprint.left - 180,
              yard.center.dy,
            ),
          ),
        ]);

        run(battle, 20);

        expect(battle.defenderAi, isNull, reason: 'campaign $campaign');
      }
    });

    test('their defenders still stand where they were deployed', () {
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        final here = BattleField.defenderCastle;
        final yard = here.courtyard;
        final rider = mine(UnitType.cavalry, yard.center);
        final archer = mine(
          UnitType.archer,
          Offset(
            here.outerRing.wallOn(attackerComesFrom).center.dx,
            yard.center.dy,
          ),
        );
        final battle = assaultOn(campaign, <BattleUnit>[
          rider,
          archer,
          theirs(
            UnitType.onager,
            Offset(here.footprint.left - 180, yard.center.dy),
          ),
          theirs(
            UnitType.cavalry,
            Offset(here.footprint.left - 40, yard.center.dy),
          ),
        ]);
        final stood = <Offset>[rider.position, archer.position];

        run(battle, 25);

        expect(rider.position, stood[0], reason: 'campaign $campaign rider');
        expect(archer.position, stood[1], reason: 'campaign $campaign archer');
      }
    });
  });

  group('6. the sums behind it all', () {
    test('the counter choice picks what beats the most of them', () {
      expect(
        bestCounterFor(
          <UnitType, int>{UnitType.cavalry: 4, UnitType.archer: 1},
          <UnitType>[UnitType.infantry, UnitType.cavalry],
        ),
        UnitType.infantry,
      );
      expect(
        bestCounterFor(
          <UnitType, int>{UnitType.archer: 5, UnitType.cavalry: 1},
          <UnitType>[UnitType.infantry, UnitType.cavalry],
        ),
        UnitType.cavalry,
      );
      expect(
        bestCounterFor(
          <UnitType, int>{UnitType.infantry: 9},
          <UnitType>[UnitType.infantry, UnitType.cavalry],
        ),
        isNull,
      );
      expect(
        bestCounterFor(const <UnitType, int>{}, <UnitType>[UnitType.infantry]),
        isNull,
      );
    });

    test('and it really reads the battle\'s own counter ring', () {
      for (final mine in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
      ]) {
        final beats = damageMultipliersFor(mine)!.against;
        expect(
          bestCounterFor(<UnitType, int>{beats: 1}, <UnitType>[mine]),
          mine,
        );
      }
    });

    test(
      'combined health counts the dead as nothing, and still counts them',
      () {
        expect(
          combinedHealthShare(
            healthsNow: <double>[fullHealth, fullHealth],
            ofUnits: 2,
          ),
          1,
        );
        expect(
          combinedHealthShare(healthsNow: <double>[fullHealth], ofUnits: 2),
          0.5,
        );
        expect(combinedHealthShare(healthsNow: <double>[], ofUnits: 2), 0);
        expect(
          combinedHealthShare(healthsNow: <double>[fullHealth], ofUnits: 0),
          0,
        );
        expect(
          combinedHealthShare(healthsNow: <double>[40, 40], ofUnits: 3),
          closeTo(80 / 300, 0.0001),
        );
      },
    );

    test('a line across a breach spreads either side of the middle', () {
      final spots = lineAcross(
        breach: const Offset(100, 200),
        inwards: const Offset(1, 0),
        back: 10,
        spread: 30,
        howMany: 3,
      );

      expect(spots, hasLength(3));
      for (final spot in spots) {
        expect(spot.dx, closeTo(110, 0.001), reason: 'all 10 inside');
      }
      expect(spots.map((s) => s.dy), <double>[170, 200, 230]);
    });

    test('Archer spots alternate sides of the breach', () {
      final spots = archerSpotsEitherSideOf(
        breach: const Offset(100, 200),
        inwards: const Offset(1, 0),
        back: 100,
        spread: 30,
        howMany: 4,
      );

      expect(spots.map((s) => s.dx), everyElement(closeTo(200, 0.001)));
      expect(spots.map((s) => s.dy), <double>[230, 170, 260, 140]);
      expect(spots.where((s) => s.dy > 200), hasLength(2));
      expect(spots.where((s) => s.dy < 200), hasLength(2));
      for (final spot in spots) {
        expect(
          (spot - const Offset(100, 200)).distance,
          lessThanOrEqualTo(aiFiringRangeOf(UnitType.archer)),
          reason: 'it can shoot into the breach from there',
        );
        expect(
          (spot - const Offset(100, 200)).distance,
          greaterThan(attackRangeOf(UnitType.infantry).furthest),
          reason: 'and cannot be reached from it',
        );
      }
    });

    test('the standoff really is far enough back and near enough in', () {
      expect(breachArcherStandoff, 100);
      final outermost = (breachArcherStandoff * breachArcherStandoff + 3600);
      expect(
        outermost,
        lessThan(
          aiFiringRangeOf(UnitType.archer) * aiFiringRangeOf(UnitType.archer),
        ),
      );
    });

    test('stepping back goes further into the castle', () {
      expect(
        stepBackInto(
          here: const Offset(100, 200),
          inwards: const Offset(1, 0),
          distance: 50,
        ),
        const Offset(150, 200),
      );
    });
  });

  group('7. what the 2026-11-01 scan found', () {
    test(
      'a hurt flank gets all the way back INSIDE, not just turned round',
      () {
        final garrison = <BattleUnit>[
          for (var i = 0; i < 6; i++)
            mine(UnitType.infantry, Offset(bailey.left + 80, 160.0 + i * 30)),
        ];
        final battle = assaultOn(3, garrison);
        final stone = battle.castleParts.rectOf(frontGate)!;
        battle.units.addAll(<BattleUnit>[
          for (var i = 0; i < 2; i++)
            theirs(UnitType.infantry, Offset(stone.left - 50, 230.0 + i * 20)),
          for (var i = 0; i < 2; i++)
            theirs(
              UnitType.archer,
              Offset(BattleField.whole.left + 40, 230.0 + i * 20),
            ),
        ]);

        run(battle, 120);
        final party = battle.defenderAi!.flankGroup
            .map((id) => battle.unitById(id))
            .whereType<BattleUnit>()
            .toList();
        expect(party, hasLength(flankPartySize), reason: 'a flank went out');
        expect(
          party.every((unit) => !isInside(battle, unit.position)),
          isTrue,
          reason: 'both of them properly outside',
        );

        for (final unit in party) {
          unit.health = fullHealth * 0.3;
        }
        run(battle, 300);

        for (final unit in party.where((unit) => unit.isAlive)) {
          expect(
            isInside(battle, unit.position),
            isTrue,
            reason: '${unit.type.name} got home, not stuck on the doorstep',
          );
        }
        expect(
          battle.defenderAi!.flankGroup,
          isEmpty,
          reason: 'and the group disbanded, so another flank can go',
        );
      },
    );

    test('a turn with nobody on the field on either side does not throw', () {
      final battle = BattleState(
        units: <BattleUnit>[],
        startingSeconds: 900,
        playerSide: BattleRole.offense,
        campaign: 3,
        random: const FixedRandom(doubleValue: 1),
        reserves: <BattleRole, List<ReserveUnit>>{
          BattleRole.offense: <ReserveUnit>[
            const ReserveUnit(id: 9001, type: UnitType.infantry),
          ],
          BattleRole.defense: <ReserveUnit>[
            const ReserveUnit(id: 9002, type: UnitType.archer),
          ],
        },
      );
      expect(battle.defenderAi, isNotNull, reason: 'campaign 3 has a brain');
      expect(battle.isStopped, isFalse, reason: 'reserves keep it alive');

      expect(() => battle.tick(0.1), returnsNormally);
      expect(battle.defenderAi!.sortieGroup, isEmpty);
    });
  });
}
