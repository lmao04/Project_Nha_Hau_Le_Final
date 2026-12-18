import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/melee_lock.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

const Offset meetingPoint = Offset(300, 176);

const double toeToToe = 20;

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
}) => BattleUnit(id: nextFieldUnitId(), type: type, side: side, position: at);

BattleState battleWith(List<BattleUnit> units) => BattleState(
  units: units,
  startingSeconds: 600,
  playerSide: BattleRole.offense,
  random: const FixedRandom(doubleValue: 1),
);

Offset westOf(Offset from, {required double degrees, double away = 200}) {
  final radians = pi + degrees * pi / 180;
  return from + Offset(cos(radians) * away, sin(radians) * away);
}

BattleState aFight({
  required BattleUnit player,
  required BattleUnit enemy,
  List<BattleUnit> others = const <BattleUnit>[],
}) {
  final battle = battleWith(<BattleUnit>[player, enemy, ...others]);
  battle.tick(0.1);
  return battle;
}

void main() {
  setUp(() => currentCampaign = 1);
  tearDown(() => currentCampaign = 1);

  group('1. the cone, as plain sums', () {
    test('the cone is 40 degrees, 20 either side', () {
      expect(meleeBreakOffConeDegrees, 40);
      expect(meleeBreakOffHalfAngleDegrees, 20);
    });

    test('the cloud sits halfway between the two of them', () {
      expect(
        cloudBetween(const Offset(100, 100), const Offset(140, 100)),
        const Offset(120, 100),
      );
    });

    test('one cloud gives straight back, as a direction of length 1', () {
      final away = breakOffDirection(const Offset(100, 100), <Offset>[
        const Offset(120, 100),
      ]);
      expect(away, isNotNull);
      expect(away!.dx, closeTo(-1, 0.000001));
      expect(away.dy, closeTo(0, 0.000001));
    });

    test('no clouds at all means nothing is holding it', () {
      expect(breakOffDirection(const Offset(100, 100), <Offset>[]), isNull);
    });

    test('dead on, and anything under 20 degrees off, breaks off', () {
      const away = Offset(-1, 0);
      for (final degrees in <double>[0, 1, 5, 10, 19, 19.999]) {
        final heading = westOf(Offset.zero, degrees: degrees);
        expect(
          breaksOffTheMelee(away, heading),
          isTrue,
          reason: '$degrees degrees off',
        );
      }
    });

    test('exactly 20 degrees off — the very edge — still breaks off', () {
      const away = Offset(-1, 0);
      for (final degrees in <double>[20, -20]) {
        expect(
          breaksOffTheMelee(away, westOf(Offset.zero, degrees: degrees)),
          isTrue,
          reason: 'the edge counts as inside: $degrees',
        );
      }
    });

    test('anything over 20 degrees off does not', () {
      const away = Offset(-1, 0);
      for (final degrees in <double>[20.5, 25, 45, 90, 135, 180, -25, -90]) {
        expect(
          breaksOffTheMelee(away, westOf(Offset.zero, degrees: degrees)),
          isFalse,
          reason: '$degrees degrees off',
        );
      }
    });

    test('the length of the heading makes no difference, only its way', () {
      const away = Offset(-1, 0);
      for (final away2 in <double>[0.5, 1, 40, 5000]) {
        expect(
          breaksOffTheMelee(away, westOf(Offset.zero, degrees: 5, away: away2)),
          isTrue,
        );
      }
    });

    test('two enemies on the same side push the unit the same way as one', () {
      final one = breakOffDirection(const Offset(100, 100), <Offset>[
        const Offset(120, 100),
      ])!;
      final two = breakOffDirection(const Offset(100, 100), <Offset>[
        const Offset(120, 95),
        const Offset(120, 105),
      ])!;
      expect(two.dx, closeTo(one.dx, 0.01));
      expect(two.dy, closeTo(one.dy, 0.01));
    });

    test('two enemies either side average out to the way between them', () {
      final away = breakOffDirection(const Offset(100, 100), <Offset>[
        const Offset(120, 80),
        const Offset(120, 120),
      ])!;
      expect(away.dx, closeTo(-1, 0.000001));
      expect(away.dy, closeTo(0, 0.000001));
    });

    test('two enemies on exactly opposite sides pin it: no way out', () {
      final away = breakOffDirection(const Offset(100, 100), <Offset>[
        const Offset(120, 100),
        const Offset(80, 100),
      ]);
      expect(away, Offset.zero, reason: 'in a melee with nowhere to go');
      expect(breaksOffTheMelee(away!, const Offset(-1, 0)), isFalse);
      expect(breaksOffTheMelee(away, const Offset(0, 1)), isFalse);
    });
  });

  group('2. who counts as being in a melee', () {
    test('two Infantry toe to toe are, and the cloud is between them', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);

      expect(battle.isInMelee(mine), isTrue);
      expect(battle.isInMelee(theirs), isTrue);
      expect(battle.meleeCloudsAround(mine), <Offset>[
        meetingPoint + const Offset(toeToToe / 2, 0),
      ]);
      expect(battle.breakOffDirectionFor(mine)!.dx, closeTo(-1, 0.000001));
      expect(battle.breakOffDirectionFor(theirs)!.dx, closeTo(1, 0.000001));
    });

    test('two units far apart are not', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(400, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);

      expect(battle.isInMelee(mine), isFalse);
      expect(battle.breakOffDirectionFor(mine), isNull);
    });

    test('an Archer shooting from a distance is not in a melee', () {
      final archer = soldier(UnitType.archer, meetingPoint);
      final theirs = soldier(
        UnitType.archer,
        meetingPoint + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: archer, enemy: theirs);

      expect(archer.isAttacking, isTrue, reason: 'it is shooting');
      expect(
        battle.isInMelee(archer),
        isFalse,
        reason: 'arrows, not a scuffle',
      );
    });

    test('but an Archer with an enemy in its face is', () {
      final archer = soldier(UnitType.archer, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: archer, enemy: theirs);

      expect(battle.isInMelee(archer), isTrue);
    });

    test('an Onager an Infantry is hacking at is in the melee too', () {
      final onager = soldier(UnitType.onager, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: onager, enemy: theirs);

      expect(onager.isAttacking, isFalse, reason: 'it shoots at no unit');
      expect(theirs.attackTargetId, onager.id);
      expect(battle.isInMelee(onager), isTrue);
    });

    test('battering a wall is not a melee: nothing is fighting back', () {
      final onager = soldier(
        UnitType.onager,
        Offset(frontWallStone.left - 160, frontWallSpot.dy),
      );
      final battle = battleWith(<BattleUnit>[onager]);
      battle.orderAttackCastle(onager, westWall);
      battle.tick(0.5);

      expect(onager.isAttackingCastle, isTrue);
      expect(battle.isInMelee(onager), isFalse);
      expect(battle.isHeldByMelee(onager), isFalse);
    });
  });

  group('3. a unit in melee does not move', () {
    double howFarItGot(
      BattleState battle,
      BattleUnit unit, {
      required double degrees,
    }) {
      final startedAt = unit.position;
      unit.target = westOf(startedAt, degrees: degrees);
      unit.waypoints.clear();
      battle.tick(1);
      battle.tick(1);
      return (unit.position - startedAt).distance;
    }

    test('ordered straight at the enemy it stays put', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);

      expect(battle.isHeldByMelee(mine), isFalse, reason: 'no order yet');
      expect(howFarItGot(battle, mine, degrees: 180), 0);
    });

    test('ordered sideways round the enemy it stays put', () {
      for (final degrees in <double>[90, -90]) {
        final mine = soldier(UnitType.infantry, meetingPoint);
        final theirs = soldier(
          UnitType.infantry,
          meetingPoint + const Offset(toeToToe, 0),
          side: BattleRole.defense,
        );
        final battle = aFight(player: mine, enemy: theirs);

        expect(
          howFarItGot(battle, mine, degrees: degrees),
          0,
          reason: 'no sliding round it: $degrees',
        );
      }
    });

    test('ordered just outside the cone it stays put', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);

      expect(howFarItGot(battle, mine, degrees: 25), 0);
    });

    test('ordered inside the cone it breaks off and walks', () {
      for (final degrees in <double>[0, 10, -10, 19]) {
        final mine = soldier(UnitType.infantry, meetingPoint);
        final theirs = soldier(
          UnitType.infantry,
          meetingPoint + const Offset(toeToToe, 0),
          side: BattleRole.defense,
        );
        final battle = aFight(player: mine, enemy: theirs);

        expect(
          howFarItGot(battle, mine, degrees: degrees),
          greaterThan(0),
          reason: '$degrees degrees off',
        );
      }
    });

    test('ordered at exactly the edge of the cone it walks', () {
      for (final degrees in <double>[20, -20]) {
        final mine = soldier(UnitType.infantry, meetingPoint);
        final theirs = soldier(
          UnitType.infantry,
          meetingPoint + const Offset(toeToToe, 0),
          side: BattleRole.defense,
        );
        final battle = aFight(player: mine, enemy: theirs);

        expect(
          howFarItGot(battle, mine, degrees: degrees),
          greaterThan(0),
          reason: 'the edge is inside: $degrees',
        );
      }
    });

    test('it keeps its order while it is held, so nothing is lost', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);
      final goal = westOf(meetingPoint, degrees: 180);
      mine.target = goal;

      battle.tick(1);

      expect(mine.position, meetingPoint, reason: 'it did not move');
      expect(mine.target, goal, reason: 'and it still has its order');
    });

    test('and standing in a fight is never mistaken for being stuck', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);
      mine.target = westOf(meetingPoint, degrees: 180);

      for (var i = 0; i < 40; i++) {
        mine.health = fullHealth;
        theirs.health = fullHealth;
        battle.tick(0.25);
      }

      expect(mine.secondsWithoutProgress, 0);
      expect(mine.hasOrder, isTrue, reason: 'it never gave up on its walk');
      expect(pathStuckSeconds, lessThan(10), reason: 'it had every chance');
    });
  });

  group('4. the same rule for the AI\'s units', () {
    test('an AI unit in melee stays put too', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);

      theirs.target = westOf(theirs.position, degrees: 0);
      final startedAt = theirs.position;
      battle.tick(1);

      expect(theirs.position, startedAt);
    });

    test('and it breaks off eastwards, away from the fight', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);

      theirs.target = theirs.position + const Offset(200, 0);
      final startedAt = theirs.position;
      battle.tick(1);

      expect(theirs.position.dx, greaterThan(startedAt.dx));
    });

    test('an order given through the battle is held the same way', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);

      expect(
        battle.orderMove(theirs, const Offset(150, 176), byAi: true),
        isTrue,
      );
      final startedAt = theirs.position;
      battle.tick(1);

      expect(theirs.position, startedAt, reason: 'west is through my unit');
    });
  });

  group('5. nothing gets stuck', () {
    test('the enemy falls and it walks off that very frame', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);
      mine.target = westOf(meetingPoint, degrees: 180);
      battle.tick(0.5);
      expect(mine.position, meetingPoint, reason: 'held while fighting');

      theirs.takeAttackDamage(fullHealth * 2);
      battle.tick(0.5);

      expect(battle.isInMelee(mine), isFalse);
      expect(mine.position.dx, greaterThan(meetingPoint.dx));
    });

    test('the enemy walks away and it is free again at once', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);
      mine.target = westOf(meetingPoint, degrees: 180);
      battle.tick(0.5);
      expect(mine.position, meetingPoint);

      theirs.position = meetingPoint + const Offset(400, 0);
      battle.tick(0.5);

      expect(battle.isInMelee(mine), isFalse);
      expect(mine.position.dx, greaterThan(meetingPoint.dx));
    });

    test('a fight always ends, so a lock never lasts for ever', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(
        player: mine,
        enemy: theirs,
        others: <BattleUnit>[
          soldier(UnitType.infantry, const Offset(100, 290)),
          soldier(
            UnitType.infantry,
            const Offset(1000, 290),
            side: BattleRole.defense,
          ),
        ],
      );
      mine.target = westOf(meetingPoint, degrees: 180);

      for (var i = 0; i < 2000 && battle.isInMelee(mine); i++) {
        battle.tick(0.1);
      }
      expect(battle.isInMelee(mine), isFalse, reason: 'somebody fell');
      if (mine.isAlive) {
        final wasAt = mine.position;
        battle.tick(1);
        expect(
          mine.position.dx,
          greaterThan(wasAt.dx),
          reason: 'free to walk at last',
        );
      }
    });

    test('surrounded on both sides it is pinned, and freed by one death', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final east = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final west = soldier(
        UnitType.infantry,
        meetingPoint - const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(
        player: mine,
        enemy: east,
        others: <BattleUnit>[west],
      );
      expect(battle.meleeCloudsAround(mine), hasLength(2));
      expect(battle.breakOffDirectionFor(mine), Offset.zero);

      mine.target = westOf(meetingPoint, degrees: 0);
      battle.tick(0.5);
      expect(mine.position, meetingPoint, reason: 'nowhere to go');

      west.takeAttackDamage(fullHealth * 2);
      expect(battle.meleeCloudsAround(mine), hasLength(1));
      final away = battle.breakOffDirectionFor(mine)!;
      expect(away, isNot(Offset.zero), reason: 'pinned no longer');
      expect(away.dx, closeTo(-1, 0.000001), reason: 'away from the east one');

      battle.tick(0.5);

      expect(
        mine.position.dx,
        lessThan(meetingPoint.dx),
        reason: 'it walks out the way the cone now allows',
      );
    });

    test('a unit with no order is not held by anything', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);

      expect(mine.hasOrder, isFalse);
      expect(battle.isHeldByMelee(mine), isFalse);
    });
  });

  group('6. it does not get in the way of the rest of the battle', () {
    test('a unit walking to a gateway is not held by a wall', () {
      final mine = soldier(
        UnitType.infantry,
        Offset(frontWallStone.left - 120, frontGateway.center.dy),
      );
      final battle = battleWith(<BattleUnit>[mine]);
      battle.orderMove(mine, frontGateway.center);
      final startedAt = mine.position;

      battle.tick(1);

      expect(mine.position.dx, greaterThan(startedAt.dx));
      expect(battle.isHeldByMelee(mine), isFalse);
    });

    test('a carrier raising a Ladder is not stopped from raising it', () {
      final atTheWall = Offset(
        frontWallStone.left - BattleField.unitRadius / 2,
        frontWallSpot.dy,
      );
      final carrier = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.infantry,
        side: BattleRole.offense,
        position: atTheWall,
        laddersCarried: 1,
      );
      final theirs = soldier(
        UnitType.infantry,
        atTheWall - const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[carrier, theirs]);
      battle.orderRaiseLadder(carrier, westWall);

      for (var i = 0; i < 40; i++) {
        carrier.health = fullHealth;
        battle.tick(0.25);
      }

      expect(battle.isInMelee(carrier), isTrue, reason: 'it is being hit');
      expect(
        battle.units.where(
          (unit) => unit.type == UnitType.ladder && unit.isRaisedLadder,
        ),
        hasLength(1),
        reason: 'the Ladder still went up',
      );
    });

    test('a reinforcement caught on its way on stops and fights', () {
      final mine = soldier(UnitType.infantry, meetingPoint);
      final theirs = soldier(
        UnitType.infantry,
        meetingPoint + const Offset(toeToToe, 0),
        side: BattleRole.defense,
      );
      final battle = aFight(player: mine, enemy: theirs);
      battle.orderMove(mine, const Offset(900, 176));
      final startedAt = mine.position;

      battle.tick(1);

      expect(mine.position, startedAt);
      expect(mine.hasOrder, isTrue, reason: 'the order waits for the fight');
    });
  });
}

const CastlePart westWall = CastlePart.wall(ring: 0, side: CastleSide.west);
