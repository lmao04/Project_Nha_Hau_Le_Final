import 'dart:ui' show Offset, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/defender_ai_config.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/garrison_ai.dart';
import 'package:nha_hau_le/battle/garrison_ai_config.dart';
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

const double unkillable = 100000;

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
Rect get yard => castle.courtyard;

CastlePart get frontGatePart =>
    CastlePart.gate(ring: 0, side: attackerComesFrom);

CastlePart get frontWallPart =>
    CastlePart.wall(ring: 0, side: attackerComesFrom);

Offset spotOf(BattleState battle, CastlePart part) =>
    battle.castleParts.rectOf(part)!.center;

void breachOpen(BattleState battle, CastlePart part) {
  expect(battle.castleParts.destroy(part), isTrue);
}

void run(BattleState battle, double seconds) {
  for (var left = seconds; left > 0; left -= 0.1) {
    battle.tick(0.1);
    if (battle.isStopped) {
      return;
    }
  }
}

bool isInsideTheCastle(BattleUnit unit) =>
    rectHoldsPoint(castle.footprint, unit.position);

int? ringUnderFoot(BattleState battle, BattleUnit unit) {
  final under = battle.castleParts.partUnder(unit.position);
  if (under == null || !under.isWall || battle.castleParts.isDestroyed(under)) {
    return null;
  }
  return under.ring;
}

int ticksUntilMobilised(BattleState battle, {int giveUpAfter = 100}) {
  for (var tick = 1; tick <= giveUpAfter; tick++) {
    battle.tick(0.1);
    if (!battle.garrisonAi!.isHoldingFormation) {
      return tick;
    }
  }
  return giveUpAfter + 1;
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

  group('0. it belongs to campaigns 1 and 2, defending only', () {
    test('the config names campaigns 1 and 2, and not 3', () {
      expect(campaignsWithThinkingGarrison, <int>{1, 2});
      expect(hasThinkingGarrison(1), isTrue);
      expect(hasThinkingGarrison(2), isTrue);
      expect(hasThinkingGarrison(3), isFalse);
    });

    test('campaigns 1 and 2 get this brain and not campaign 3\'s', () {
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        final battle = assaultOn(campaign, <BattleUnit>[
          mine(UnitType.infantry, yard.center),
        ]);

        expect(battle.garrisonAi, isNotNull, reason: 'campaign $campaign');
        expect(
          battle.defenderAi,
          isNull,
          reason: 'campaign 3\'s brain stays on campaign 3',
        );
        expect(battle.garrisonAi!.stance, GarrisonStance.holdingFormation);
      }
    });

    test('the player defending their own base never gets one', () {
      playerBattleRole = BattleRole.defense;
      final battle = BattleState(
        units: <BattleUnit>[mine(UnitType.infantry, yard.center)],
        startingSeconds: 600,
        playerSide: BattleRole.defense,
        campaign: 2,
      );

      expect(battle.garrisonAi, isNull);
    });
  });

  group('1. with intact walls and gates, the garrison stays put', () {
    test('nobody moves at all in 30 seconds', () {
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        final wall = castle.rings.first.wallOn(attackerComesFrom);
        final archer = mine(
          UnitType.archer,
          Offset(wall.center.dx, wall.top + 20),
        );
        final foot = mine(UnitType.infantry, yard.center);
        final rider = mine(
          UnitType.cavalry,
          yard.centerLeft + const Offset(40, 0),
        );
        final battle = assaultOn(campaign, <BattleUnit>[
          archer,
          foot,
          rider,
          theirs(
            UnitType.infantry,
            Offset(castle.footprint.left - 200, yard.center.dy),
          ),
        ]);
        final stood = <int, Offset>{
          for (final unit in <BattleUnit>[archer, foot, rider])
            unit.id: unit.position,
        };

        run(battle, 30);

        for (final unit in <BattleUnit>[archer, foot, rider]) {
          expect(
            unit.position,
            stood[unit.id],
            reason: 'campaign $campaign ${unit.type.displayName} moved',
          );
          expect(unit.hasOrder, isFalse);
        }
        expect(battle.garrisonAi!.stance, GarrisonStance.holdingFormation);
      }
    });

    test('a defender moved by something else is left where it is', () {
      final foot = mine(UnitType.infantry, yard.center);
      final battle = assaultOn(1, <BattleUnit>[
        foot,
        theirs(
          UnitType.infantry,
          Offset(castle.footprint.left - 300, yard.center.dy),
        ),
      ]);
      expect(battle.garrisonAi!.mobilised, isEmpty);

      final sentTo = yard.centerRight - const Offset(30, 0);
      battle.orderMove(foot, sentTo, byAi: true);
      run(battle, 60);

      expect(foot.position, sentTo, reason: 'it stayed where it was sent');
      expect(battle.garrisonAi!.mobilised, isEmpty);
    });

    test('a breach with nobody near it still moves nobody', () {
      final foot = mine(UnitType.infantry, yard.center);
      final battle = assaultOn(1, <BattleUnit>[
        foot,
        theirs(
          UnitType.infantry,
          Offset(castle.footprint.left - 300, yard.center.dy),
        ),
      ]);
      breachOpen(battle, frontGatePart);
      final stoodAt = foot.position;

      run(battle, 30);

      expect(foot.position, stoodAt);
      expect(battle.garrisonAi!.isHoldingFormation, isTrue);
    });
  });

  group('2. the breach has to be approached before anything happens', () {
    test('a player unit just outside the 20 px ring triggers nothing', () {
      final foot = mine(UnitType.infantry, yard.center);
      final battle = assaultOn(1, <BattleUnit>[
        foot,
        theirs(UnitType.infantry, const Offset(780, 176)),
      ]);
      breachOpen(battle, frontGatePart);
      final stoodAt = foot.position;

      run(battle, 20);

      expect(battle.garrisonAi!.breachDefended, isNull);
      expect(battle.garrisonAi!.isHoldingFormation, isTrue);
      expect(foot.position, stoodAt);
    });

    test('stepping inside the ring mobilises the garrison', () {
      final foot = mine(UnitType.infantry, yard.center);
      final rusher = theirs(UnitType.infantry, const Offset(780, 176));
      final battle = assaultOn(1, <BattleUnit>[foot, rusher]);
      breachOpen(battle, frontGatePart);

      run(battle, 5);
      expect(
        battle.garrisonAi!.isHoldingFormation,
        isTrue,
        reason: 'still out',
      );

      rusher.position = const Offset(810, 176);
      run(battle, 5);

      expect(battle.garrisonAi!.stance, GarrisonStance.defendingBreach);
      expect(battle.garrisonAi!.breachDefended, frontGatePart);
      expect(
        (foot.position - yard.center).distance,
        greaterThan(BattleField.unitRadius),
        reason: 'it left its formation spot',
      );
    });

    test('an Archer of the player\'s triggers it just as an Infantry does', () {
      final foot = mine(UnitType.infantry, yard.center);
      final battle = assaultOn(1, <BattleUnit>[
        foot,
        theirs(UnitType.archer, const Offset(812, 176)),
      ]);
      breachOpen(battle, frontGatePart);

      run(battle, 5);

      expect(battle.garrisonAi!.stance, GarrisonStance.defendingBreach);
    });

    test('with two breaches it holds the one a player unit is at', () {
      final foot = mine(UnitType.infantry, yard.center);
      final southWall = CastlePart.wall(ring: 0, side: CastleSide.south);
      final battle = assaultOn(1, <BattleUnit>[
        foot,
        theirs(UnitType.infantry, Offset(yard.center.dx, 286)),
      ]);
      breachOpen(battle, frontGatePart);
      breachOpen(battle, southWall);

      run(battle, 5);

      expect(battle.garrisonAi!.breachDefended, southWall);
    });
  });

  group('3. Infantry and Cavalry hold the breach and fight there', () {
    test('they walk to the gap and stop just inside it', () {
      final foot = mine(
        UnitType.infantry,
        yard.centerRight - const Offset(20, 0),
      );
      final rider = mine(
        UnitType.cavalry,
        yard.centerRight - const Offset(20, 20),
      );
      final battle = assaultOn(1, <BattleUnit>[
        foot,
        rider,
        theirs(UnitType.infantry, const Offset(812, 176)),
      ]);
      breachOpen(battle, frontGatePart);
      final gap = spotOf(battle, frontGatePart);
      final startedAway = <int, double>{
        for (final unit in <BattleUnit>[foot, rider])
          unit.id: (unit.position - gap).distance,
      };

      run(battle, 40);

      for (final unit in <BattleUnit>[foot, rider]) {
        expect(
          (unit.position - gap).distance,
          lessThan(startedAway[unit.id]!),
          reason: '${unit.type.displayName} moved towards the breach',
        );
        expect(
          (unit.position - gap).distance,
          lessThan(breachChargeReach),
          reason: '${unit.type.displayName} is at the breach',
        );
        expect(isInsideTheCastle(unit), isTrue);
      }
      expect(
        (foot.position - rider.position).distance,
        greaterThan(BattleField.unitRadius),
        reason: 'a line across the gap, not two units on one spot',
      );
    });

    test('they attack a player unit standing in the gap', () {
      final foot = mine(UnitType.infantry, const Offset(960, 176));
      final intruder = theirs(
        UnitType.infantry,
        const Offset(830, 176),
        health: unkillable,
      );
      final battle = assaultOn(1, <BattleUnit>[foot, intruder]);
      breachOpen(battle, frontGatePart);

      run(battle, 40);

      expect(battle.garrisonAi!.stance, GarrisonStance.defendingBreach);
      expect(
        intruder.health,
        lessThan(unkillable),
        reason: 'the hold line struck it',
      );
      expect(isInsideTheCastle(foot), isTrue);
    });
  });

  group('4. the Archers on a wall walk along it towards the breach', () {
    test('one at the far end of the wall closes up, and stays on stone', () {
      final southWall = castle.rings.first.wallOn(CastleSide.south);
      final archer = mine(
        UnitType.archer,
        Offset(southWall.right - 30, southWall.center.dy),
      );
      final battle = assaultOn(1, <BattleUnit>[
        archer,
        theirs(UnitType.infantry, const Offset(812, 176)),
      ]);
      breachOpen(battle, frontGatePart);
      final gap = spotOf(battle, frontGatePart);
      final startedAway = (archer.position - gap).distance;

      expect(ringUnderFoot(battle, archer), 0, reason: 'it starts up there');

      run(battle, 60);

      expect(
        ringUnderFoot(battle, archer),
        0,
        reason: 'still on the wall top, never came down',
      );
      expect((archer.position - gap).distance, lessThan(startedAway));
      expect(
        (archer.position - gap).distance,
        greaterThanOrEqualTo(breachArcherNearest - BattleField.unitRadius),
        reason: 'it keeps its shooting distance',
      );
    });

    test('and it fires at a player unit in range', () {
      final wall = castle.rings.first.wallOn(attackerComesFrom);
      final archer = mine(
        UnitType.archer,
        Offset(wall.center.dx, wall.top + 20),
      );
      final intruder = theirs(
        UnitType.infantry,
        Offset(wall.center.dx + 80, wall.top + 20),
      );
      final battle = assaultOn(1, <BattleUnit>[archer, intruder]);
      breachOpen(battle, frontGatePart);

      run(battle, 20);

      expect(intruder.health, lessThan(fullHealth));
      expect(
        ringUnderFoot(battle, archer),
        0,
        reason: 'it fired from the wall',
      );
    });
  });

  group('5. the Archers in the courtyard keep their distance', () {
    test('one walks towards the breach and stops inside its band', () {
      final archer = mine(
        UnitType.archer,
        yard.centerRight - const Offset(20, 0),
      );
      final battle = assaultOn(1, <BattleUnit>[
        archer,
        theirs(UnitType.infantry, const Offset(812, 176)),
      ]);
      breachOpen(battle, frontGatePart);
      final gap = spotOf(battle, frontGatePart);
      final startedAway = (archer.position - gap).distance;

      run(battle, 60);

      final away = (archer.position - gap).distance;
      expect(away, lessThan(startedAway), reason: 'it closed up');
      expect(
        away,
        greaterThanOrEqualTo(breachArcherNearest - BattleField.unitRadius),
      );
      expect(
        away,
        lessThanOrEqualTo(breachArcherFurthest),
        reason: 'inside its own reach',
      );
      expect(ringUnderFoot(battle, archer), isNull, reason: 'never climbed');
      expect(rectHoldsPoint(yard, archer.position), isTrue);
    });

    test('it steps back when an enemy gets closer than 56', () {
      final archer = mine(UnitType.archer, const Offset(860, 176));
      final rusher = theirs(
        UnitType.infantry,
        const Offset(828, 176),
        health: unkillable,
      );
      final battle = assaultOn(1, <BattleUnit>[archer, rusher]);
      breachOpen(battle, frontGatePart);
      final startedAway = (archer.position - rusher.position).distance;
      expect(startedAway, lessThan(breachArcherNearest));

      run(battle, 30);

      expect(battle.garrisonAi!.stance, GarrisonStance.defendingBreach);
      expect(
        (archer.position - rusher.position).distance,
        greaterThanOrEqualTo(breachArcherNearest),
        reason: 'it restored its shooting distance',
      );
      expect(
        archer.position.dx,
        greaterThan(860),
        reason: 'further into the courtyard, away from the breach',
      );
      expect(rectHoldsPoint(yard, archer.position), isTrue);
      expect(
        rusher.health,
        lessThan(unkillable),
        reason: 'and it went back to firing once it stopped',
      );
    });
  });

  group('6. they go back to formation when the player leaves', () {
    test('after the stand-down wait, everybody walks home', () {
      final foot = mine(UnitType.infantry, yard.center);
      final rusher = theirs(UnitType.infantry, const Offset(812, 176));
      final battle = assaultOn(1, <BattleUnit>[foot, rusher]);
      breachOpen(battle, frontGatePart);
      final home = foot.position;

      run(battle, 3);
      expect(battle.garrisonAi!.stance, GarrisonStance.defendingBreach);
      expect(
        (foot.position - home).distance,
        greaterThan(BattleField.unitRadius),
      );

      rusher.position = Offset(castle.footprint.left - 400, 176);

      run(battle, garrisonStandDownSeconds - 1);
      expect(
        battle.garrisonAi!.stance,
        GarrisonStance.defendingBreach,
        reason: 'it does not turn round at the first step back',
      );

      run(battle, 60);

      expect(battle.garrisonAi!.stance, GarrisonStance.holdingFormation);
      expect(battle.garrisonAi!.breachDefended, isNull);
      expect(
        (foot.position - home).distance,
        lessThanOrEqualTo(BattleField.unitRadius),
        reason: 'back on its formation spot',
      );
    });

    test('the wait is 4 seconds, and it is in the config', () {
      expect(garrisonStandDownSeconds, 4);
    });
  });

  group('7. the capture countdown turns everybody on the capturers', () {
    test('melee and Archers both go for the unit in the base', () {
      final foot = mine(
        UnitType.infantry,
        yard.centerRight - const Offset(20, 0),
      );
      final wall = castle.rings.first.wallOn(CastleSide.south);
      final archer = mine(
        UnitType.archer,
        Offset(wall.right - 30, wall.center.dy),
      );
      final capturer = theirs(
        UnitType.infantry,
        yard.centerLeft + const Offset(30, 0),
      );
      final battle = assaultOn(1, <BattleUnit>[foot, archer, capturer]);
      final startedAway = <int, double>{
        for (final unit in <BattleUnit>[foot, archer])
          unit.id: (unit.position - capturer.position).distance,
      };

      battle.tick(0.1);
      expect(battle.secondsHoldingBase, greaterThan(0), reason: 'countdown on');

      run(battle, 60);

      expect(battle.garrisonAi!.stance, GarrisonStance.defendingBase);
      for (final unit in <BattleUnit>[foot, archer]) {
        expect(
          (unit.position - capturer.position).distance,
          lessThan(startedAway[unit.id]!),
          reason: '${unit.type.displayName} closed on the capturer',
        );
      }
      expect(capturer.health, lessThan(fullHealth), reason: 'it was attacked');
    });

    test('an Archer that already has a shot stays where it is', () {
      final archer = mine(UnitType.archer, const Offset(1000, 176));
      final capturer = theirs(UnitType.infantry, const Offset(900, 176));
      final battle = assaultOn(1, <BattleUnit>[archer, capturer]);
      final stoodAt = archer.position;

      run(battle, 30);

      expect(battle.garrisonAi!.stance, GarrisonStance.defendingBase);
      expect(archer.position, stoodAt, reason: 'it had its shot already');
      expect(capturer.health, lessThan(fullHealth));
    });

    test('the base outranks a breach', () {
      final foot = mine(UnitType.infantry, yard.center);
      final battle = assaultOn(1, <BattleUnit>[
        foot,
        theirs(UnitType.infantry, const Offset(812, 176)),
        theirs(UnitType.cavalry, yard.centerRight - const Offset(30, 0)),
      ]);
      breachOpen(battle, frontGatePart);

      run(battle, 10);

      expect(battle.garrisonAi!.stance, GarrisonStance.defendingBase);
    });
  });

  group('8. the reaction delay is the existing one, 75% and 90%', () {
    test('campaign 1 takes longer to answer a breach than campaign 2', () {
      final ticks = <int, int>{};
      for (final campaign in <int>[1, 2]) {
        currentCampaign = campaign;
        final battle = assaultOn(campaign, <BattleUnit>[
          mine(UnitType.infantry, yard.center),
          theirs(
            UnitType.infantry,
            castle.rings.first.wallOn(attackerComesFrom).centerLeft -
                const Offset(10, 0),
          ),
        ]);
        breachOpen(battle, frontGatePart);
        ticks[campaign] = ticksUntilMobilised(battle);
      }

      expect(ticks[1], greaterThan(ticks[2]!));
      expect(ticks[1], 14);
      expect(ticks[2], 12);
    });

    test(
      'it is the campaign\'s own ReactionDelayMultiplier, not a new one',
      () {
        expect(reactionDelaySecondsFor(1), closeTo(4 / 3, 0.0001));
        expect(reactionDelaySecondsFor(2), closeTo(10 / 9, 0.0001));
        expect(passiveAiReactionSpeed, 0.75);
        expect(campaignTwoAiReactionSpeed, 0.9);
      },
    );

    test('the delay is spent again on the next trigger', () {
      final battle = assaultOn(1, <BattleUnit>[
        mine(UnitType.infantry, yard.center),
        theirs(UnitType.infantry, const Offset(812, 176)),
      ]);
      breachOpen(battle, frontGatePart);

      expect(
        battle.garrisonAi!.secondsUntilMobilised,
        0,
        reason: 'nothing has been noticed yet',
      );
      run(battle, 5);
      expect(
        battle.garrisonAi!.secondsUntilMobilised,
        closeTo(reactionDelaySecondsFor(1), 0.0001),
        reason: 'wound back up for the next trigger',
      );
    });
  });

  group('9. it never leaves the castle', () {
    test('a whole wall down and an army outside, and nobody steps out', () {
      final garrison = <BattleUnit>[
        mine(UnitType.infantry, yard.center),
        mine(UnitType.cavalry, yard.center + const Offset(0, 30)),
        mine(UnitType.archer, yard.center + const Offset(40, 0)),
        mine(
          UnitType.archer,
          Offset(
            castle.rings.first.wallOn(CastleSide.south).center.dx,
            castle.rings.first.wallOn(CastleSide.south).center.dy,
          ),
        ),
      ];
      final outside = <BattleUnit>[
        theirs(UnitType.infantry, const Offset(812, 120)),
        theirs(UnitType.archer, Offset(castle.footprint.left - 120, 200)),
        theirs(UnitType.cavalry, Offset(castle.footprint.left - 160, 120)),
      ];
      final battle = assaultOn(1, <BattleUnit>[...garrison, ...outside]);
      breachOpen(battle, frontWallPart);

      run(battle, 90);

      for (final unit in garrison) {
        if (!unit.isAlive) {
          continue;
        }
        expect(
          isInsideTheCastle(unit),
          isTrue,
          reason: '${unit.type.displayName} at ${unit.position} left home',
        );
        final target = unit.target;
        if (target != null) {
          expect(
            rectHoldsPoint(castle.footprint, target),
            isTrue,
            reason: '${unit.type.displayName} was aimed outside',
          );
        }
      }
    });

    test('it has no sortie, no flank and no Onager walk-out', () {
      final onager = mine(UnitType.onager, yard.center);
      final battle = assaultOn(1, <BattleUnit>[
        onager,
        theirs(UnitType.infantry, const Offset(812, 176)),
        theirs(UnitType.onager, Offset(castle.footprint.left - 200, 176)),
      ]);
      breachOpen(battle, frontGatePart);
      final stoodAt = onager.position;

      run(battle, 60);

      expect(onager.position, stoodAt);
      expect(onager.hasOrder, isFalse);
      expect(onager.orderedUnitId, isNull);
    });
  });

  group('10. campaign 3\'s defensive AI is unchanged', () {
    test('campaign 3 keeps its own brain and gets none of this one', () {
      currentCampaign = 3;
      final battle = assaultOn(3, <BattleUnit>[
        mine(UnitType.archer, BattleField.defenderCastle.courtyard.center),
      ]);

      expect(battle.garrisonAi, isNull);
      expect(battle.defenderAi, isNotNull);
      expect(hasDefensiveTactics(3), isTrue);
      expect(hasThinkingGarrison(3), isFalse);
    });

    test('the two brains can never both be in one battle', () {
      for (final campaign in <int>[1, 2, 3]) {
        expect(
          hasThinkingGarrison(campaign) && hasDefensiveTactics(campaign),
          isFalse,
          reason: 'campaign $campaign',
        );
      }
    });
  });

  group('11. the numbers are all in the config file', () {
    test('the trigger distance is 20 px', () {
      expect(breachApproachReach, 20);
    });

    test('the shooting band is the settled 56 to 140', () {
      expect(breachArcherBandFloorFraction, 0.40);
      expect(breachArcherFurthest, 140);
      expect(breachArcherNearest, closeTo(56, 0.0001));
      expect(
        breachArcherNearest,
        greaterThan(archerCloseQuartersRange),
        reason: 'so a breach Archer is always drawn shooting',
      );
    });

    test(
      'the standoffs are campaign 3\'s own, reused rather than re-picked',
      () {
        expect(garrisonArcherStandoff, breachArcherStandoff);
        expect(garrisonBreachStandoff, breachLineStandoff);
        expect(garrisonArcherStandoff, greaterThan(breachArcherNearest));
        expect(garrisonArcherStandoff, lessThan(breachArcherFurthest));
      },
    );
  });
}
