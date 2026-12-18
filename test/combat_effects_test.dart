import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/combat_effects.dart';
import 'package:nha_hau_le/game/effect_look.dart';

import 'test_helpers.dart';

const CastlePart westWall = CastlePart.wall(ring: 0, side: CastleSide.west);

const Offset openGround = Offset(200, 150);

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
  double? health,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  health: health,
);

({BattleState battle, CombatEffects effects}) battleWith(
  List<BattleUnit> units, {
  Random? random,
}) {
  final battle = BattleState(
    units: units,
    startingSeconds: 600,
    playerSide: BattleRole.offense,
    campaign: campaignWithoutReactionDelay,
    random: random ?? const FixedRandom(doubleValue: 1),
  );
  return (battle: battle, effects: CombatEffects(battle: battle));
}

void frame(BattleState battle, CombatEffects effects, double dt) {
  battle.tick(dt);
  effects.update(dt);
}

const double giveUpAfterSeconds = 20;

double timeInTheAir(BattleState battle, CombatEffects effects, double step) {
  final mostFrames = (giveUpAfterSeconds / step).ceil();

  var waited = 0;
  while (effects.flying.isEmpty) {
    if (waited++ >= mostFrames) {
      fail(
        'nothing was ever put in the air after $giveUpAfterSeconds s: the '
        'attacker is showing an effect that does not fly',
      );
    }
    frame(battle, effects, step);
  }

  final shot = effects.flying.first;
  var aloft = 0.0;
  while (effects.flying.contains(shot)) {
    if (aloft >= giveUpAfterSeconds) {
      fail(
        'the ${shot.effect.name} never landed within $giveUpAfterSeconds s: '
        'its flight time is not advancing, or nothing clears what has '
        'landed',
      );
    }
    frame(battle, effects, step);
    aloft += step;
  }
  return aloft;
}

class _RenderedBy extends CustomPainter {
  const _RenderedBy(this.effects);

  final CombatEffects effects;

  @override
  void paint(Canvas canvas, Size size) => effects.render(canvas);

  @override
  bool shouldRepaint(_RenderedBy oldDelegate) => true;
}

Future<void> pumpRender(WidgetTester tester, CombatEffects effects) =>
    tester.pumpWidget(
      Center(
        child: CustomPaint(
          size: const Size(400, 400),
          painter: _RenderedBy(effects),
        ),
      ),
    );

void main() {
  group('1. idle units show nothing, fighting units show something', () {
    test('a unit with nobody in reach shows no effect at all', () {
      final alone = soldier(UnitType.infantry, openGround);
      final faraway = soldier(
        UnitType.infantry,
        openGround + const Offset(400, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[alone, faraway]);

      frame(set.battle, set.effects, 2);

      expect(alone.isAttacking, isFalse);
      expect(set.effects.clashPoints(), isEmpty);
      expect(set.effects.flying, isEmpty);
    });

    test('walking units with no enemy near show nothing either', () {
      final walker = soldier(UnitType.cavalry, openGround);
      final faraway = soldier(
        UnitType.archer,
        openGround + const Offset(500, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[walker, faraway]);
      set.battle.orderMove(walker, openGround + const Offset(100, 0));

      for (var i = 0; i < 8; i++) {
        frame(set.battle, set.effects, 0.25);
      }

      expect(set.effects.clashPoints(), isEmpty);
      expect(set.effects.flying, isEmpty);
    });

    test('an Onager still walking into range shows nothing yet', () {
      final onager = soldier(
        UnitType.onager,
        Offset(frontWallStone.left - 420, frontWallSpot.dy),
      );
      final set = battleWith(<BattleUnit>[onager]);
      set.battle.orderAttackCastle(onager, westWall);

      frame(set.battle, set.effects, 1);

      expect(set.battle.isPartInRange(onager, westWall), isFalse);
      expect(set.effects.clashPoints(), isEmpty);
      expect(set.effects.flying, isEmpty);
    });

    test('nor does a melee unit still walking up to a gate', () {
      const gate = CastlePart.gate(ring: 0, side: CastleSide.west);
      final gateway = CastleParts(BattleField.defenderCastle).rectOf(gate)!;
      final infantry = soldier(
        UnitType.infantry,
        Offset(gateway.left - 300, gateway.center.dy),
      );
      final set = battleWith(<BattleUnit>[infantry]);
      set.battle.orderAttackCastle(infantry, gate);

      frame(set.battle, set.effects, 0.25);

      expect(combatEffectFor(UnitType.infantry, 0), CombatEffect.cloud);
      expect(
        set.battle.isPartInRange(infantry, gate),
        isFalse,
        reason: 'still a long walk away',
      );
      expect(
        set.effects.clashPoints(),
        isEmpty,
        reason: 'walking up to a gate is not fighting it yet',
      );
    });

    test('a Ladder fights nothing, so it shows nothing', () {
      expect(combatEffectFor(UnitType.ladder, 0), CombatEffect.none);
      expect(combatEffectFor(UnitType.ladder, 100), CombatEffect.none);
      expect(effectFlies(CombatEffect.none), isFalse);
    });

    test('everything freezes while the battle is paused', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[archer, target]);

      frame(set.battle, set.effects, 0.1);
      expect(set.effects.flying, hasLength(1));
      final frozenAt = set.effects.flying.single.progress;
      final clock = set.effects.phase;

      set.battle.pause();
      for (var i = 0; i < 8; i++) {
        frame(set.battle, set.effects, 0.25);
      }

      expect(set.effects.flying.single.progress, frozenAt);
      expect(set.effects.phase, clock);
    });

    test('the clock that animates the clouds really does run', () {
      final set = battleWith(<BattleUnit>[
        soldier(UnitType.archer, openGround),
      ]);
      expect(set.effects.phase, 0);

      frame(set.battle, set.effects, 0.25);
      expect(set.effects.phase, closeTo(0.25, 0.0001));

      for (var i = 0; i < 4; i++) {
        frame(set.battle, set.effects, 0.5);
      }
      expect(
        set.effects.phase,
        closeTo(2.25, 0.0001),
        reason: 'it adds up every frame, it does not just move once',
      );
    });

    test('and once the battle is OVER, not just while it is paused', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[archer, target]);

      frame(set.battle, set.effects, 0.1);
      expect(set.effects.flying, hasLength(1));
      final frozenAt = set.effects.flying.single.progress;
      final clock = set.effects.phase;

      set.battle.retreat();
      expect(set.battle.isStopped, isTrue);
      expect(set.battle.isPaused, isFalse, reason: 'stopped, not paused');

      for (var i = 0; i < 8; i++) {
        frame(set.battle, set.effects, 0.25);
      }

      expect(set.effects.flying.single.progress, frozenAt);
      expect(set.effects.phase, clock);
    });
  });

  group('2. Infantry and Cavalry clash', () {
    test('the cloud sits halfway between the two of them', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[infantry, enemy]);

      frame(set.battle, set.effects, 0.25);

      expect(set.effects.clashPoints(), <Offset>[
        openGround + const Offset(10, 0),
      ]);
      expect(set.effects.flying, isEmpty);
    });

    test('two units fighting each other are one scuffle, not two', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final enemy = soldier(
        UnitType.cavalry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[infantry, enemy]);

      frame(set.battle, set.effects, 0.25);

      expect(infantry.isAttacking, isTrue);
      expect(enemy.isAttacking, isTrue);
      expect(set.effects.clashPoints(), hasLength(1));
    });

    test('two separate fights are two clouds', () {
      final set = battleWith(<BattleUnit>[
        soldier(UnitType.infantry, openGround),
        soldier(
          UnitType.infantry,
          openGround + const Offset(20, 0),
          side: BattleRole.defense,
        ),
        soldier(UnitType.cavalry, openGround + const Offset(300, 0)),
        soldier(
          UnitType.cavalry,
          openGround + const Offset(320, 0),
          side: BattleRole.defense,
        ),
      ]);

      frame(set.battle, set.effects, 0.25);

      expect(set.effects.clashPoints(), hasLength(2));
    });

    testWidgets('the cloud it DRAWS moves with the battle clock', (
      tester,
    ) async {
      final infantry = soldier(UnitType.infantry, openGround);
      final enemy = soldier(
        UnitType.cavalry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[infantry, enemy]);

      frame(set.battle, set.effects, 1 / 12);
      expect(set.effects.clashPoints(), hasLength(1));
      expect(set.effects.phase, closeTo(1 / 12, 0.000001));

      await pumpRender(tester, set.effects);

      expect(
        find.byType(CustomPaint),
        isNot(
          paints
            ..circle()
            ..circle()
            ..circle()
            ..circle(radius: EffectLook.cloudRadius),
        ),
        reason: 'the clock reached the drawing, so the cloud has puffed out',
      );
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 4));
    });

    test('two attackers ganging up on one defender are two clouds', () {
      final left = soldier(UnitType.infantry, openGround);
      final right = soldier(
        UnitType.infantry,
        openGround + const Offset(40, 0),
      );
      final hemmedIn = soldier(
        UnitType.cavalry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[left, right, hemmedIn]);

      frame(set.battle, set.effects, 0.25);

      expect(hemmedIn.id, greaterThan(left.id));
      expect(hemmedIn.id, greaterThan(right.id));
      expect(left.isAttacking, isTrue);
      expect(right.isAttacking, isTrue);
      expect(
        set.effects.clashPoints(),
        hasLength(2),
        reason: 'one scuffle each side of it, not one for the pair of them',
      );
    });

    test('both melee types always clash, however far off the target', () {
      for (final type in <UnitType>[UnitType.infantry, UnitType.cavalry]) {
        for (final distance in <double>[0, 10, 31, 200]) {
          expect(
            combatEffectFor(type, distance),
            CombatEffect.cloud,
            reason: '$type at $distance',
          );
        }
      }
    });

    test('the cloud goes the moment the fighting stops', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[infantry, enemy]);
      frame(set.battle, set.effects, 0.25);
      expect(set.effects.clashPoints(), hasLength(1));

      enemy.position = openGround + const Offset(300, 0);
      frame(set.battle, set.effects, 0.25);

      expect(set.effects.clashPoints(), isEmpty);
    });

    test('a melee unit battering a gate clashes with the gate', () {
      const gate = CastlePart.gate(ring: 0, side: CastleSide.west);
      final gateway = CastleParts(BattleField.defenderCastle).rectOf(gate)!;
      final infantry = soldier(
        UnitType.infantry,
        Offset(gateway.left - 20, gateway.center.dy),
      );
      final set = battleWith(<BattleUnit>[infantry]);
      set.battle.orderAttackCastle(infantry, gate);

      frame(set.battle, set.effects, 0.25);

      expect(set.effects.clashPoints(), hasLength(1));
      expect(
        set.effects.clashPoints().single.dx,
        closeTo(gateway.left - 10, 0.0001),
      );
    });
  });

  group('3. Archers fire two arrows at a target 40 to 140 away', () {
    test('one attack puts one pair of arrows in the air', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[archer, target]);

      frame(set.battle, set.effects, 0.1);

      expect(set.effects.flying, hasLength(1));
      final shot = set.effects.flying.single;
      expect(shot.effect, CombatEffect.arrows);
      expect(shot.from, openGround);
      expect(shot.to, openGround + const Offset(100, 0));
      expect(set.effects.clashPoints(), isEmpty);
    });

    test('they take 0.4 seconds to get there, then they are gone', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[archer, target]);

      expect(arrowFlightSeconds, 0.4);
      expect(timeInTheAir(set.battle, set.effects, 0.05), closeTo(0.4, 0.05));
    });

    test('and they really do cross from the Archer to the target', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[archer, target]);

      frame(set.battle, set.effects, 0.1);
      final shot = set.effects.flying.single;
      expect(shot.flightSeconds, 0.4);
      expect(shot.progress, 0);

      var before = shot.progress;
      for (var i = 0; i < 3; i++) {
        frame(set.battle, set.effects, 0.1);
        expect(shot.progress, greaterThan(before));
        expect(shot.progress, lessThanOrEqualTo(1));
        before = shot.progress;
      }
      expect(before, closeTo(0.75, 0.0001));
    });

    test('the arrows do not change the attack rate', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[archer, target]);

      for (var i = 0; i < 12; i++) {
        frame(set.battle, set.effects, 0.25);
      }

      final perShot = damagePerHitArcherOnInfantry;
      expect(
        fullHealth - target.health,
        closeTo(perShot * 3, 0.0001),
        reason: 'three seconds, three attacks',
      );
      expect(arrowFlightSeconds, lessThan(attackRate));
    });

    test('an attack that misses still looses an arrow', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.cavalry,
        openGround + const Offset(100, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[
        archer,
        target,
      ], random: const FixedRandom());

      frame(set.battle, set.effects, 0.1);

      expect(target.health, fullHealth, reason: 'it missed');
      expect(set.effects.flying, hasLength(1), reason: 'but it still flew');
    });

    test('every distance in the band gets arrows', () {
      for (final distance in <double>[40, 60, 100, 139, 140]) {
        expect(
          combatEffectFor(UnitType.archer, distance),
          CombatEffect.arrows,
          reason: 'at $distance',
        );
      }
    });
  });

  group('4. Archers clash instead when the target is under 40 away', () {
    test('a close target gets the cloud, not arrows', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[archer, target]);

      frame(set.battle, set.effects, 0.25);

      expect(set.effects.clashPoints(), <Offset>[
        openGround + const Offset(10, 0),
      ]);
      expect(set.effects.flying, isEmpty, reason: 'nothing was loosed');
    });

    test('the swap happens exactly at 40', () {
      expect(archerCloseQuartersRange, 40);
      expect(combatEffectFor(UnitType.archer, 39.9), CombatEffect.cloud);
      expect(combatEffectFor(UnitType.archer, 40), CombatEffect.arrows);
    });

    test('an Archer backing away swaps from cloud to arrows', () {
      final archer = soldier(UnitType.archer, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[archer, target]);
      frame(set.battle, set.effects, 0.25);
      expect(set.effects.clashPoints(), hasLength(1));

      archer.position = openGround - const Offset(80, 0);
      frame(set.battle, set.effects, 1);

      expect(set.effects.clashPoints(), isEmpty);
      expect(set.effects.flying, hasLength(1));
      expect(set.effects.flying.single.effect, CombatEffect.arrows);
    });
  });

  group('5. an Onager throws one stone, over a whole second', () {
    test('a stone at a unit', () {
      final onager = soldier(UnitType.onager, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(150, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[onager, target]);
      set.battle.orderAttackUnit(onager, target);

      frame(set.battle, set.effects, 0.1);

      expect(set.effects.flying, hasLength(1));
      expect(set.effects.flying.single.effect, CombatEffect.stone);
      expect(set.effects.flying.single.flightSeconds, 1);
      expect(set.effects.clashPoints(), isEmpty, reason: 'never a clash');
    });

    test('it stays up for a full second, and no longer', () {
      final onager = soldier(UnitType.onager, openGround);
      final target = soldier(
        UnitType.infantry,
        openGround + const Offset(150, 0),
        side: BattleRole.defense,
      );
      final set = battleWith(<BattleUnit>[onager, target]);
      set.battle.orderAttackUnit(onager, target);

      expect(stoneFlightSeconds, 1);
      expect(timeInTheAir(set.battle, set.effects, 0.05), closeTo(1, 0.05));
      expect(stoneFlightSeconds / arrowFlightSeconds, closeTo(2.5, 0.0001));
    });

    test('a stone at a wall, aimed at the nearest stone', () {
      final onager = soldier(
        UnitType.onager,
        Offset(frontWallStone.left - 175, frontWallSpot.dy),
      );
      final set = battleWith(<BattleUnit>[onager]);
      set.battle.orderAttackCastle(onager, westWall);

      frame(set.battle, set.effects, 0.1);

      expect(set.effects.flying, hasLength(1));
      final shot = set.effects.flying.single;
      expect(shot.effect, CombatEffect.stone);
      expect(shot.from, onager.position);
      expect(shot.to.dx, frontWallStone.left);
      expect(shot.to.dy, frontWallSpot.dy);
    });

    test('one stone every three seconds against a wall, as before', () {
      final onager = soldier(
        UnitType.onager,
        Offset(frontWallStone.left - 175, frontWallSpot.dy),
      );
      final set = battleWith(<BattleUnit>[onager]);
      set.battle.orderAttackCastle(onager, westWall);

      var seen = 0;
      for (var i = 0; i < 36; i++) {
        frame(set.battle, set.effects, 0.25);
        seen += set.effects.flying.length;
        expect(set.effects.flying.length, lessThanOrEqualTo(1));
      }

      expect(set.battle.castleParts.hitsOn(westWall), 3);
      expect(seen, 12);
    });

    test('an Onager always throws, whatever the distance', () {
      for (final distance in <double>[0, 130, 175, 220]) {
        expect(
          combatEffectFor(UnitType.onager, distance),
          CombatEffect.stone,
          reason: 'at $distance',
        );
      }
    });
  });

  group('the battle records one shot per attack', () {
    test('a shot is kept for the drawing, then taken away', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final battle = BattleState(
        units: <BattleUnit>[infantry, enemy],
        startingSeconds: 600,
        playerSide: BattleRole.offense,
        campaign: campaignWithoutReactionDelay,
        random: const FixedRandom(doubleValue: 1),
      );

      battle.tick(0.25);

      expect(battle.shots, hasLength(2));
      expect(battle.shots.first.by, UnitType.infantry);

      expect(battle.takeShots(), hasLength(2));
      expect(battle.shots, isEmpty, reason: 'taken means gone');
    });

    test('a new tick clears whatever was left behind', () {
      final infantry = soldier(UnitType.infantry, openGround);
      final enemy = soldier(
        UnitType.infantry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final battle = BattleState(
        units: <BattleUnit>[infantry, enemy],
        startingSeconds: 600,
        playerSide: BattleRole.offense,
        campaign: campaignWithoutReactionDelay,
        random: const FixedRandom(doubleValue: 1),
      );

      battle.tick(0.25);
      expect(battle.shots, isNotEmpty);

      battle.tick(0.25);
      expect(battle.shots, isEmpty);
    });

    test('an idle battle records nothing', () {
      final alone = soldier(UnitType.infantry, openGround);
      final battle = BattleState(
        units: <BattleUnit>[alone],
        startingSeconds: 600,
        playerSide: BattleRole.offense,
        campaign: campaignWithoutReactionDelay,
      );

      battle.tick(2);

      expect(battle.shots, isEmpty);
    });
  });
}

const double damagePerHitArcherOnInfantry = 7 * 1.5;
