import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/attacker_ai.dart';
import 'package:nha_hau_le/battle/attacker_ai_config.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/siege_tactics.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

BattleUnit mine(UnitType type, Offset at, {int laddersCarried = 0}) =>
    BattleUnit(
      id: nextFieldUnitId(),
      type: type,
      side: BattleRole.offense,
      position: at,
      laddersCarried: laddersCarried,
    );

BattleUnit theirs(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
);

BattleState siegeIn(
  int campaign,
  List<BattleUnit> units, {
  int seconds = 600,
}) => BattleState(
  units: units,
  startingSeconds: seconds,
  playerSide: BattleRole.defense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

Offset get muster => Offset(BattleField.attackerZone.center.dx, 200);

double get advanceLine =>
    BattleField.whole.right - BattleField.whole.width * advanceLineShare;

Offset onTheLine(double y) => Offset(advanceLine, y);

Castle get castle => BattleField.defenderCastle;
CastleRing get outerRing => castle.rings.first;

CastlePart get frontWall => CastlePart.wall(ring: 0, side: attackerComesFrom);
CastlePart get frontGate => CastlePart.gate(ring: 0, side: attackerComesFrom);
CastlePart get northWall => CastlePart.wall(ring: 0, side: CastleSide.north);
CastlePart get southWall => CastlePart.wall(ring: 0, side: CastleSide.south);

void run(BattleState battle, double seconds) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (battle.isStopped) {
      return;
    }
  }
}

void runUntil(BattleState battle, AttackStep step, {double seconds = 120}) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (battle.attackerAi!.step == step || battle.isStopped) {
      return;
    }
  }
}

void main() {
  setUp(() {
    currentCampaign = 3;
    playerBattleRole = BattleRole.defense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('1. campaign 3 reuses part 1 unchanged', () {
    test('both campaigns pick the same branch from the same equipment', () {
      for (final campaign in <int>[2, 3]) {
        currentCampaign = campaign;
        expect(
          siegeIn(campaign, <BattleUnit>[
            mine(UnitType.infantry, muster, laddersCarried: 1),
            mine(UnitType.onager, muster),
          ]).attackerAi!.plan,
          AttackPlan.ladderEscalade,
          reason: 'campaign $campaign',
        );
        expect(
          siegeIn(campaign, <BattleUnit>[
            mine(UnitType.infantry, muster),
            mine(UnitType.onager, muster),
          ]).attackerAi!.plan,
          AttackPlan.onagerBombardment,
          reason: 'campaign $campaign',
        );
        expect(
          siegeIn(campaign, <BattleUnit>[
            mine(UnitType.infantry, muster),
          ]).attackerAi!.plan,
          AttackPlan.gateRush,
          reason: 'campaign $campaign',
        );
      }
    });

    test('branch A runs the same in campaign 3 as in campaign 2', () {
      final steps = <int, AttackStep>{};
      final ladders = <int, int>{};
      for (final campaign in <int>[2, 3]) {
        currentCampaign = campaign;
        final carrier = mine(UnitType.infantry, muster, laddersCarried: 1);
        final battle = siegeIn(campaign, <BattleUnit>[carrier]);

        run(battle, 90);

        steps[campaign] = battle.attackerAi!.step;
        ladders[campaign] = battle.units
            .where((unit) => unit.isRaisedLadder)
            .length;
        expect(
          carrier.laddersCarried,
          0,
          reason: 'campaign $campaign raised it',
        );
      }
      expect(steps[3], steps[2], reason: 'the same step either way');
      expect(ladders[3], ladders[2]);
      expect(ladders[3], 1);
    });

    test('branch C runs the same in campaign 3 as in campaign 2', () {
      final onTheGate = <int, int>{};
      for (final campaign in <int>[2, 3]) {
        currentCampaign = campaign;
        final battle = siegeIn(campaign, <BattleUnit>[
          for (var i = 0; i < 6; i++) mine(UnitType.infantry, muster),
          mine(UnitType.archer, muster),
        ]);

        run(battle, 1);

        expect(battle.attackerAi!.step, AttackStep.batteringTheGate);
        onTheGate[campaign] = battle.units
            .where((unit) => unit.attackTargetPart == frontGate)
            .length;
      }
      expect(onTheGate[3], onTheGate[2]);
      expect(onTheGate[3], gateBatteringParty);
    });

    test('the unit-count decision works the same in campaign 3', () {
      final yard = castle.courtyard;
      for (final campaign in <int>[2, 3]) {
        currentCampaign = campaign;
        final outnumbering = siegeIn(campaign, <BattleUnit>[
          for (var i = 0; i < 3; i++)
            mine(UnitType.infantry, yard.center + Offset(0, i * 2)),
          theirs(UnitType.infantry, yard.center + const Offset(150, 0)),
        ])..destroyCastlePart(frontGate);
        run(outnumbering, 1);
        expect(
          outnumbering.attackerAi!.stance,
          AttackStance.searchAndDestroy,
          reason: 'campaign $campaign',
        );

        final outnumbered = siegeIn(campaign, <BattleUnit>[
          mine(UnitType.infantry, yard.center),
          for (var i = 0; i < 4; i++)
            theirs(UnitType.infantry, yard.center + Offset(150, i * 2)),
        ])..destroyCastlePart(frontGate);
        run(outnumbered, 1);
        expect(
          outnumbered.attackerAi!.stance,
          AttackStance.rushToCapture,
          reason: 'campaign $campaign',
        );
      }
    });

    test('only campaign 3 has the extra tactics', () {
      expect(campaignWithSiegeTactics, 3);
      expect(hasSiegeTactics(3), isTrue);
      expect(hasSiegeTactics(2), isFalse);
      expect(hasSiegeTactics(1), isFalse);
      expect(
        siegeIn(3, <BattleUnit>[
          mine(UnitType.infantry, muster),
        ]).attackerAi!.hasExtraTactics,
        isTrue,
      );
      expect(
        siegeIn(2, <BattleUnit>[
          mine(UnitType.infantry, muster),
        ]).attackerAi!.hasExtraTactics,
        isFalse,
      );
    });
  });

  group('2. the Onager picks what to batter, campaign 3 only', () {
    ({BattleState battle, BattleUnit onager}) bombarding(
      int campaign, {
      required List<BattleUnit> defenders,
    }) {
      currentCampaign = campaign;
      final onager = mine(UnitType.onager, onTheLine(200));
      final battle = siegeIn(campaign, <BattleUnit>[
        onager,
        mine(UnitType.infantry, onTheLine(240)),
        ...defenders,
      ]);
      runUntil(battle, AttackStep.bombarding);
      return (battle: battle, onager: onager);
    }

    List<BattleUnit> bunchedAt(CastlePart wall, int howMany) {
      final stone = outerRing.wallOn(wall.side);
      final inwards = Offset(
        castle.footprint.center.dx - stone.center.dx,
        castle.footprint.center.dy - stone.center.dy,
      );
      final step = inwards.distance <= 0
          ? Offset.zero
          : inwards / inwards.distance;
      return <BattleUnit>[
        for (var i = 0; i < howMany; i++)
          theirs(UnitType.archer, stone.center + step * 20 + Offset(0, i * 6)),
      ];
    }

    test('priority 1: the wall with the most player troops near it', () {
      final game = bombarding(
        3,
        defenders: <BattleUnit>[
          ...bunchedAt(northWall, 3),
          ...bunchedAt(frontWall, 1),
        ],
      );

      expect(game.onager.attackTargetPart, northWall);
      expect(
        game.onager.attackTargetPart,
        isNot(frontWall),
        reason: 'it left the front wall for the defended one',
      );
    });

    test('and it really is the MOST, not just any defended wall', () {
      final game = bombarding(
        3,
        defenders: <BattleUnit>[
          ...bunchedAt(northWall, 1),
          ...bunchedAt(southWall, 4),
        ],
      );

      expect(game.onager.attackTargetPart, southWall);
    });

    test('campaign 2 ignores all that and takes the nearest', () {
      final game = bombarding(
        2,
        defenders: <BattleUnit>[...bunchedAt(northWall, 5)],
      );

      expect(
        game.onager.attackTargetPart,
        frontWall,
        reason: 'campaign 2 keeps part 1 behaviour: whatever is nearest',
      );
    });

    test('priority 2: nobody defending, so any structure in range', () {
      final game = bombarding(3, defenders: <BattleUnit>[]);
      var everWasInRange = false;
      for (var t = 0; t < 600; t++) {
        game.battle.tick(0.1);
        final target = game.onager.attackTargetPart;
        if (target != null && game.battle.isPartInRange(game.onager, target)) {
          everWasInRange = true;
          break;
        }
      }

      expect(
        everWasInRange,
        isTrue,
        reason: 'it ended up battering something it can actually reach',
      );
    });

    test('priority 3: nothing in range, so it walks to the nearest', () {
      currentCampaign = 3;
      final onager = mine(UnitType.onager, muster);
      final battle = siegeIn(3, <BattleUnit>[
        onager,
        mine(UnitType.infantry, muster),
      ]);
      final stone = battle.castleParts.rectOf(frontWall)!;
      expect(
        distanceToRect(stone, onager.position),
        greaterThan(attackRangeOf(UnitType.onager).furthest),
        reason: 'nothing is in range to begin with',
      );

      runUntil(battle, AttackStep.bombarding);
      battle.tick(0.1);

      expect(onager.attackTargetPart, isNotNull);
      expect(
        onager.target,
        isNotNull,
        reason: 'it was given somewhere to walk',
      );

      run(battle, 60);
      final target = onager.attackTargetPart;
      if (target != null) {
        expect(battle.isPartInRange(onager, target), isTrue);
      }
    });

    test('it sticks to its wall while that wall is still defended', () {
      final game = bombarding(3, defenders: bunchedAt(northWall, 3));
      expect(game.onager.attackTargetPart, northWall);

      game.battle.units.addAll(bunchedAt(southWall, 5));
      run(game.battle, 1);

      expect(game.onager.attackTargetPart, northWall);
    });

    test('and looks again once its own wall is clear', () {
      final game = bombarding(3, defenders: bunchedAt(northWall, 2));
      expect(game.onager.attackTargetPart, northWall);

      for (final unit
          in game.battle.units
              .where((unit) => unit.side == BattleRole.defense)
              .toList()) {
        unit.health = 0;
      }
      game.battle.units.addAll(bunchedAt(southWall, 3));
      run(game.battle, 1);

      expect(game.onager.attackTargetPart, southWall);
    });
  });

  group('3. the sally trigger, campaign 3 branch B only', () {
    ({BattleState battle, AttackerAi ai, BattleUnit sally}) withSally(
      int campaign, {
      required double away,
      bool onTheWall = false,
    }) {
      currentCampaign = campaign;
      final archer = mine(UnitType.archer, onTheLine(200));
      final onager = mine(UnitType.onager, onTheLine(220));
      final battle = siegeIn(campaign, <BattleUnit>[
        archer,
        onager,
        mine(UnitType.infantry, onTheLine(240)),
        mine(UnitType.cavalry, onTheLine(260)),
      ]);
      runUntil(battle, AttackStep.bombarding);
      final sally = theirs(
        UnitType.infantry,
        onTheWall
            ? outerRing.wallOn(attackerComesFrom).center
            : archer.position - Offset(away, 0),
      );
      battle.units.add(sally);
      battle.tick(0.1);
      return (battle: battle, ai: battle.attackerAi!, sally: sally);
    }

    test('it fires when the player comes out within 110 px', () {
      expect(sallyThreatReach, 110);
      final game = withSally(3, away: 80);

      expect(game.ai.isAnsweringASally, isTrue);
      expect(game.ai.isBeingChased, isTrue, reason: 'a new sally is coming');
    });

    test('it does NOT fire from further off than that', () {
      final game = withSally(3, away: 200);

      expect(game.ai.isAnsweringASally, isFalse);
    });

    test('a defender on its own wall is not a sally, however near', () {
      final game = withSally(3, away: 0, onTheWall: true);

      expect(
        game.ai.isAnsweringASally,
        isFalse,
        reason: 'it never left the castle',
      );
    });

    test('CAMPAIGN 2 never answers a sally at all', () {
      final game = withSally(2, away: 80);

      expect(game.ai.isAnsweringASally, isFalse);
      expect(game.ai.committedAgainstSally, isEmpty);
      expect(
        game.ai.step,
        AttackStep.bombarding,
        reason: 'it just keeps battering, as part 1 built it',
      );
    });

    test('it does not fire outside branch B, even in campaign 3', () {
      currentCampaign = 3;
      final archer = mine(UnitType.archer, onTheLine(200));
      final battle = siegeIn(3, <BattleUnit>[
        archer,
        mine(UnitType.infantry, onTheLine(240)),
      ]);
      run(battle, 1);
      expect(battle.attackerAi!.plan, AttackPlan.gateRush);

      battle.units.add(
        theirs(UnitType.infantry, archer.position + const Offset(40, 0)),
      );
      battle.tick(0.1);

      expect(battle.attackerAi!.isAnsweringASally, isFalse);
    });
  });

  group('4. what the AI does about a sally', () {
    ({
      BattleState battle,
      AttackerAi ai,
      List<BattleUnit> archers,
      BattleUnit onager,
      List<BattleUnit> melee,
      BattleUnit horse,
      BattleUnit foot,
    })
    sallyUnderway() {
      currentCampaign = 3;
      final archers = <BattleUnit>[
        mine(UnitType.archer, onTheLine(170)),
        mine(UnitType.archer, onTheLine(200)),
      ];
      final onager = mine(UnitType.onager, onTheLine(230));
      final melee = <BattleUnit>[
        mine(UnitType.infantry, onTheLine(240)),
        mine(UnitType.cavalry, onTheLine(250)),
        mine(UnitType.infantry, onTheLine(260)),
        mine(UnitType.cavalry, onTheLine(270)),
        mine(UnitType.infantry, onTheLine(280)),
        mine(UnitType.cavalry, onTheLine(290)),
      ];
      final battle = siegeIn(3, <BattleUnit>[...archers, onager, ...melee]);
      runUntil(battle, AttackStep.bombarding);

      final horse = theirs(
        UnitType.cavalry,
        archers.first.position - const Offset(70, 0),
      );
      final foot = theirs(
        UnitType.infantry,
        archers.first.position - const Offset(80, -20),
      );
      battle.units.addAll(<BattleUnit>[horse, foot]);
      battle.tick(0.1);
      return (
        battle: battle,
        ai: battle.attackerAi!,
        archers: archers,
        onager: onager,
        melee: melee,
        horse: horse,
        foot: foot,
      );
    }

    test('the Archers disperse away from the sally', () {
      final game = sallyUnderway();
      final startedAt = game.archers.map((a) => a.position).toList();

      for (var t = 0; t < 10; t++) {
        game.horse.position += const Offset(4, 0);
        game.foot.position += const Offset(4, 0);
        game.battle.tick(0.1);
      }

      expect(game.ai.isBeingChased, isTrue);
      for (var i = 0; i < game.archers.length; i++) {
        final moved = (game.archers[i].position - startedAt[i]).distance;
        expect(moved, greaterThan(0), reason: 'archer $i backed off');
      }
      final goals = game.archers.map((a) => a.target).toSet();
      expect(
        goals.length,
        game.archers.length,
        reason: 'each has its own spot',
      );
    });

    test('they stop, reform and fire again once the chase stops', () {
      final game = sallyUnderway();
      for (var t = 0; t < 6; t++) {
        game.horse.position += const Offset(4, 0);
        game.battle.tick(0.1);
      }
      expect(game.ai.isBeingChased, isTrue);

      run(game.battle, 3);

      expect(game.ai.isBeingChased, isFalse);
      final facing = game.onager.attackTargetPart ?? frontWall;
      final stone = game.battle.castleParts.rectOf(facing)!;
      for (final archer in game.archers) {
        if (archer.target != null) {
          expect(
            distanceToRect(stone, archer.target!),
            closeTo(attackRangeOf(UnitType.archer).furthest, lineSpacing * 2),
            reason: 'reformed at its full reach',
          );
        }
      }
    });

    test('the Onager steps back exactly its retreat distance', () {
      final game = sallyUnderway();
      expect(game.ai.isBeingChased, isTrue);

      final stoodAt = game.onager.position;
      game.horse.position += const Offset(4, 0);
      game.battle.tick(0.1);
      final sentTo = game.onager.target;

      expect(onagerRetreatDistance, 45);
      expect(sentTo, isNotNull, reason: 'it was told to step back');
      expect((sentTo! - stoodAt).distance, closeTo(onagerRetreatDistance, 0.5));
      expect(
        (sentTo - game.horse.position).distance,
        greaterThan((stoodAt - game.horse.position).distance),
      );
    });

    test('it commits two thirds of its melee, inside the half-to-3/4 band', () {
      final game = sallyUnderway();

      expect(game.melee, hasLength(6));
      expect(game.ai.committedAgainstSally, hasLength(sallyCommitCount(6)));
      expect(sallyCommitCount(6), 4);
      expect(4, greaterThanOrEqualTo((6 / 2).ceil()));
      expect(4, lessThanOrEqualTo((6 * 3 / 4).floor()));
    });

    test('the rest stay on the advance line and keep the siege', () {
      final game = sallyUnderway();
      final left = game.melee
          .where((unit) => !game.ai.committedAgainstSally.contains(unit.id))
          .toList();

      expect(left, isNotEmpty, reason: 'never all of them');
      for (final unit in left) {
        if (unit.target != null) {
          expect(
            unit.target!.dx,
            closeTo(advanceLine, lineSpacing),
            reason: 'holding the line, not joining the fight',
          );
        }
      }
    });

    test('Infantry go for the player\'s Cavalry first', () {
      final game = sallyUnderway();
      final committedFoot = game.melee.where(
        (unit) =>
            unit.type == UnitType.infantry &&
            game.ai.committedAgainstSally.contains(unit.id),
      );

      expect(committedFoot, isNotEmpty);
      for (final soldier in committedFoot) {
        if (soldier.target == null) {
          continue;
        }
        final toHorse = (soldier.target! - game.horse.position).distance;
        final toFoot = (soldier.target! - game.foot.position).distance;
        expect(
          toHorse,
          lessThanOrEqualTo(toFoot),
          reason: 'sent at the Cavalry, not the Infantry',
        );
      }
    });

    test('and at the nearest sallying unit when there is no Cavalry', () {
      currentCampaign = 3;
      final archer = mine(UnitType.archer, onTheLine(200));
      final soldier = mine(UnitType.infantry, onTheLine(240));
      final battle = siegeIn(3, <BattleUnit>[
        archer,
        mine(UnitType.onager, onTheLine(220)),
        soldier,
      ]);
      runUntil(battle, AttackStep.bombarding);
      final foot = theirs(
        UnitType.infantry,
        archer.position - const Offset(70, 0),
      );
      battle.units.add(foot);
      battle.tick(0.1);

      expect(battle.attackerAi!.isAnsweringASally, isTrue);
      expect(battle.attackerAi!.committedAgainstSally, contains(soldier.id));
      if (soldier.target != null) {
        expect(
          (soldier.target! - foot.position).distance,
          lessThan(lineSpacing),
          reason: 'it went for the only one out there',
        );
      }
    });

    test('Cavalry are sent round behind, to cut off the way home', () {
      final game = sallyUnderway();
      final committedHorse = game.melee.where(
        (unit) =>
            unit.type == UnitType.cavalry &&
            game.ai.committedAgainstSally.contains(unit.id),
      );

      expect(committedHorse, isNotEmpty);
      final home = game.battle.baseArea.center;
      for (final rider in committedHorse) {
        if (rider.target == null) {
          continue;
        }
        final target = game.foot.position;
        expect(
          (rider.target! - home).distance,
          lessThan((target - home).distance),
          reason: 'it got between the sally and its way home',
        );
      }
    });
  });

  group('5. and back to the siege afterwards', () {
    test('the sally is seen off, so the melee go back to the line', () {
      currentCampaign = 3;
      final archer = mine(UnitType.archer, onTheLine(200));
      final melee = <BattleUnit>[
        for (var i = 0; i < 4; i++)
          mine(UnitType.infantry, onTheLine(240.0 + i * 8)),
      ];
      final battle = siegeIn(3, <BattleUnit>[
        archer,
        mine(UnitType.onager, onTheLine(220)),
        ...melee,
      ]);
      runUntil(battle, AttackStep.bombarding);
      final sally = theirs(
        UnitType.infantry,
        archer.position - const Offset(70, 0),
      );
      battle.units.add(sally);
      battle.tick(0.1);
      expect(battle.attackerAi!.isAnsweringASally, isTrue);
      expect(battle.attackerAi!.committedAgainstSally, isNotEmpty);

      sally.health = 0;
      run(battle, 2);

      expect(battle.attackerAi!.isAnsweringASally, isFalse);
      expect(battle.attackerAi!.committedAgainstSally, isEmpty);
      expect(
        battle.attackerAi!.step,
        AttackStep.bombarding,
        reason: 'straight back to branch B where it left off',
      );
    });

    test('the Onager goes back to battering once the sally is gone', () {
      currentCampaign = 3;
      final archer = mine(UnitType.archer, onTheLine(200));
      final onager = mine(UnitType.onager, onTheLine(220));
      final battle = siegeIn(3, <BattleUnit>[
        archer,
        onager,
        mine(UnitType.infantry, onTheLine(240)),
      ]);
      runUntil(battle, AttackStep.bombarding);
      run(battle, 30);
      expect(onager.attackTargetPart, isNotNull, reason: 'it was battering');

      final sally = theirs(
        UnitType.infantry,
        archer.position - const Offset(70, 0),
      );
      battle.units.add(sally);
      battle.tick(0.1);

      expect(onager.target, isNotNull, reason: 'it was told to step back');
      expect(
        onager.canFireNow,
        isFalse,
        reason: 'walking, so it is not battering anything',
      );

      sally.health = 0;
      var batteringAgain = false;
      for (var t = 0; t < 100; t++) {
        battle.tick(0.1);
        if (onager.target == null && onager.attackTargetPart != null) {
          batteringAgain = true;
          break;
        }
      }

      expect(
        batteringAgain,
        isTrue,
        reason: 'it stopped retreating and went back to work',
      );
      expect(onager.canFireNow, isTrue);
    });

    test('the siege still gets to its two-breach trigger afterwards', () {
      currentCampaign = 3;
      final battle = siegeIn(3, <BattleUnit>[
        mine(UnitType.onager, onTheLine(200)),
        mine(UnitType.infantry, onTheLine(240)),
        mine(UnitType.cavalry, onTheLine(260)),
      ]);
      runUntil(battle, AttackStep.bombarding);

      battle
        ..destroyCastlePart(northWall)
        ..destroyCastlePart(southWall);
      run(battle, 1);

      expect(
        battle.attackerAi!.step,
        anyOf(AttackStep.pushingThrough, AttackStep.done),
        reason: 'part 1\'s trigger is untouched by any of this',
      );
    });
  });

  group('6. the sums behind it all', () {
    test('the commit count keeps to at least half and at most 3/4', () {
      for (var melee = 2; melee <= 20; melee++) {
        final sent = sallyCommitCount(melee);
        expect(
          sent,
          greaterThanOrEqualTo((melee / 2).ceil()),
          reason: '$melee melee sent $sent: at least half',
        );
        expect(
          sent,
          lessThanOrEqualTo((melee * 3 / 4).floor()),
          reason: '$melee melee sent $sent: at most three quarters',
        );
      }
      expect(sallyCommitCount(0), 0);
      expect(
        sallyCommitCount(1),
        1,
        reason: 'you cannot send half a soldier, so the one goes',
      );
      expect(
        sallyCommitNumerator / sallyCommitDenominator,
        closeTo(2 / 3, 0.001),
      );
    });

    test('a retreat goes straight away from the threat', () {
      final spot = retreatSpot(
        here: const Offset(100, 100),
        threat: const Offset(60, 100),
        distance: 20,
      );

      expect(spot.dx, closeTo(120, 0.001), reason: 'away from the threat');
      expect(spot.dy, closeTo(100, 0.001));
    });

    test('and a sidestep fans it out without changing how far it goes', () {
      final straight = retreatSpot(
        here: const Offset(100, 100),
        threat: const Offset(60, 100),
        distance: 20,
      );
      final fanned = retreatSpot(
        here: const Offset(100, 100),
        threat: const Offset(60, 100),
        distance: 20,
        sidestep: 30,
      );

      expect(fanned.dx, closeTo(straight.dx, 0.001));
      expect(fanned.dy, isNot(closeTo(straight.dy, 1)));
    });

    test('an encircling spot is on the far side, towards the way home', () {
      const target = Offset(500, 200);
      const home = Offset(100, 200);
      final spot = encircleSpot(
        target: target,
        escapingTowards: home,
        standoff: 30,
      );

      expect(spot.dx, closeTo(470, 0.001), reason: 'past the target, homeward');
      expect(
        (spot - home).distance,
        lessThan((target - home).distance),
        reason: 'in the way of its retreat',
      );
    });

    test('several riders fan around that side rather than stacking up', () {
      const target = Offset(500, 200);
      const home = Offset(100, 200);
      final spots = <Offset>[
        for (var i = 0; i < 3; i++)
          encircleSpot(
            target: target,
            escapingTowards: home,
            standoff: 30,
            index: i,
            ofTotal: 3,
          ),
      ];

      expect(spots.toSet(), hasLength(3), reason: 'three different spots');
      for (final spot in spots) {
        expect(spot.dx, lessThan(target.dx), reason: 'all of them homeward');
      }
    });

    test('a chaser is judged by its own movement, not by the gap', () {
      expect(
        isStillChasing(
          wasAt: const Offset(200, 0),
          isAt: const Offset(190, 0),
          towards: Offset.zero,
        ),
        isTrue,
      );
      expect(
        isStillChasing(
          wasAt: const Offset(200, 0),
          isAt: const Offset(200, 0),
          towards: Offset.zero,
        ),
        isFalse,
      );
      expect(stillChasingSlack, 1);
      expect(
        isStillChasing(
          wasAt: const Offset(200, 0),
          isAt: const Offset(199.5, 0),
          towards: Offset.zero,
        ),
        isFalse,
      );
      expect(
        isStillChasing(
          wasAt: const Offset(200, 0),
          isAt: const Offset(260, 0),
          towards: Offset.zero,
        ),
        isFalse,
      );
    });
  });
}
