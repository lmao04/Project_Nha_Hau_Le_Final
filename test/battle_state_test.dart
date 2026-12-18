import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/unit_look.dart';

import 'test_helpers.dart';

BattleUnit unitAt(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
}) => BattleUnit(id: nextFieldUnitId(), type: type, side: side, position: at);

BattleState battleWith(List<BattleUnit> units, {int seconds = 300}) =>
    BattleState(
      units: units,
      startingSeconds: seconds,
      playerSide: BattleRole.offense,
    );

bool insideField(Offset point) {
  final field = BattleField.whole;
  return point.dx >= field.left &&
      point.dx <= field.right &&
      point.dy >= field.top &&
      point.dy <= field.bottom;
}

void main() {
  group('starting from deployment', () {
    test('every deployed unit starts exactly where it was deployed', () {
      final player = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 2, UnitType.onager: 1},
        role: BattleRole.offense,
      );
      player.place(player.deployed.first, const Offset(123, 234));
      final enemy = DeploymentState(
        roster: placeholderEnemyRoster,
        role: BattleRole.defense,
      );

      final battle = BattleState.fromDeployment(
        player: player,
        enemy: enemy,
        startingSeconds: 300,
      );

      for (final deployed in [...player.deployed, ...enemy.deployed]) {
        final inBattle = battle.unitById(deployed.id)!;
        expect(inBattle.position, deployed.position, reason: '$deployed');
        expect(inBattle.type, deployed.type);
      }
      expect(
        battle.unitById(player.deployed.first.id)!.position,
        const Offset(123, 234),
      );
    });

    test('both sides come along, and the player commands the attackers', () {
      final player = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 3},
        role: BattleRole.offense,
      );
      final enemy = DeploymentState(
        roster: placeholderEnemyRoster,
        role: BattleRole.defense,
      );

      final battle = BattleState.fromDeployment(
        player: player,
        enemy: enemy,
        startingSeconds: 300,
      );

      expect(battle.playerSide, BattleRole.offense);
      expect(battle.playerUnits, hasLength(3));
      expect(battle.units.length - 3, enemy.deployed.length);
    });

    test('a Ladder rides on its carrier rather than being a unit', () {
      final player = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1},
        role: BattleRole.offense,
      );
      final ladder = player.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      final enemy = DeploymentState(
        roster: const <UnitType, int>{},
        role: BattleRole.defense,
      );

      final battle = BattleState.fromDeployment(
        player: player,
        enemy: enemy,
        startingSeconds: 300,
      );

      expect(battle.units.any((unit) => unit.type == UnitType.ladder), isFalse);
      expect(battle.unitById(ladder.carrierId!)!.laddersCarried, 1);
    });

    test('units left in reserve are not on the field', () {
      final player = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 13},
        role: BattleRole.offense,
      );
      final enemy = DeploymentState(
        roster: const <UnitType, int>{},
        role: BattleRole.defense,
      );

      final battle = BattleState.fromDeployment(
        player: player,
        enemy: enemy,
        startingSeconds: 300,
      );

      expect(battle.playerUnits, hasLength(12));
    });
  });

  group('the clock', () {
    test('it starts running on 5:00, not paused', () {
      final battle = battleWith(<BattleUnit>[]);

      expect(battle.clockSeconds, 300);
      expect(battle.isPaused, isFalse);
      expect(battle.isOver, isFalse);
    });

    test('it counts down as time passes', () {
      final battle = battleWith(<BattleUnit>[]);

      battle.tick(1);
      expect(battle.clockSeconds, 299);

      battle.tick(10);
      expect(battle.clockSeconds, 289);
    });

    test('it rounds up, so the first second still reads 5:00', () {
      final battle = battleWith(<BattleUnit>[]);

      battle.tick(0.5);
      expect(battle.clockSeconds, 300);

      battle.tick(0.5);
      expect(battle.clockSeconds, 299);
    });
  });

  group('pausing', () {
    test('it freezes the clock exactly where it is', () {
      final battle = battleWith(<BattleUnit>[]);
      battle.tick(12.25);

      battle.pause();
      battle.tick(60);

      expect(battle.isPaused, isTrue);
      expect(battle.secondsLeft, 300 - 12.25);
    });

    test('it freezes every unit exactly where it is', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(300, 150));
      battle.tick(1);
      final frozenAt = infantry.position;

      battle.pause();
      battle.tick(30);

      expect(infantry.position, frozenAt);
      expect(infantry.hasOrder, isTrue, reason: 'it still remembers it');
    });

    test('resuming carries on from exactly where it froze', () {
      final battle = battleWith(<BattleUnit>[]);
      battle.tick(10);
      battle.pause();
      battle.tick(50);

      battle.resume();
      battle.tick(5);

      expect(battle.secondsLeft, 300 - 15);
    });

    test('the pause button flips between the two', () {
      final battle = battleWith(<BattleUnit>[]);

      battle.togglePause();
      expect(battle.isPaused, isTrue);
      battle.togglePause();
      expect(battle.isPaused, isFalse);
    });
  });

  group('orders', () {
    test('an order given while paused waits until resume', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.pause();

      battle.select(infantry);
      battle.orderSelectedTo(const Offset(300, 150));
      battle.tick(20);

      expect(infantry.target, const Offset(300, 150), reason: 'remembered');
      expect(infantry.position, const Offset(100, 150), reason: 'not moved');

      battle.resume();
      battle.tick(1);

      expect(infantry.position, const Offset(100 + unitSpeed, 150));
    });

    test('an order given while running takes effect at once', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);

      battle.select(infantry);
      battle.orderSelectedTo(const Offset(300, 150));
      battle.tick(1);

      expect(infantry.position, const Offset(100 + unitSpeed, 150));
    });

    test('resuming sets every waiting unit off together', () {
      final a = unitAt(UnitType.infantry, const Offset(100, 100));
      final b = unitAt(UnitType.archer, const Offset(100, 200));
      final battle = battleWith(<BattleUnit>[a, b]);
      battle.pause();
      battle.orderMove(a, const Offset(300, 100));
      battle.orderMove(b, const Offset(300, 200));

      battle.resume();
      battle.tick(1);

      expect(a.position.dx, 100 + unitSpeed);
      expect(b.position.dx, 100 + unitSpeed);
    });

    test('a new order replaces the old one', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(300, 150));

      battle.orderMove(infantry, const Offset(100, 250));

      expect(infantry.target, const Offset(100, 250));
    });

    test('enemy units cannot be picked or ordered, and stay still', () {
      final enemy = unitAt(
        UnitType.infantry,
        const Offset(650, 150),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[enemy]);

      expect(battle.select(enemy), isFalse);
      expect(battle.orderMove(enemy, const Offset(600, 100)), isFalse);
      battle.tick(30);

      expect(enemy.position, const Offset(650, 150));
    });

    test('picking the picked unit again lets it go', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final archer = unitAt(UnitType.archer, const Offset(100, 250));
      final battle = battleWith(<BattleUnit>[infantry, archer]);

      battle.select(infantry);
      expect(battle.selectedUnit, infantry);
      battle.select(archer);
      expect(battle.selectedUnit, archer, reason: 'switches to the other');
      battle.select(archer);
      expect(battle.selectedUnit, isNull, reason: 'let go');
      expect(battle.orderSelectedTo(const Offset(200, 200)), isFalse);
    });
  });

  group('movement', () {
    test('a unit with no order stays where it was deployed', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);

      battle.tick(60);

      expect(infantry.position, const Offset(100, 150));
    });

    test('it walks at a steady speed, straight at its target', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 80));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(250, 280));

      battle.tick(1);

      expect(
        (infantry.position - const Offset(100, 80)).distance,
        closeTo(unitSpeed, 0.0001),
      );
      expect(infantry.position.dx, closeTo(100 + unitSpeed * 0.6, 0.0001));
      expect(infantry.position.dy, closeTo(80 + unitSpeed * 0.8, 0.0001));
    });

    test('an Onager walks at 0.6 times the speed of everyone else', () {
      final others = <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
      ];
      final walkers = <BattleUnit>[
        for (var i = 0; i < others.length; i++)
          unitAt(others[i], Offset(30, 80.0 + i * 50)),
        unitAt(UnitType.onager, const Offset(30, 280)),
      ];
      final battle = battleWith(walkers);
      for (final unit in walkers) {
        battle.orderMove(unit, Offset(500, unit.position.dy));
      }

      battle.tick(2);

      final onager = walkers.last;
      for (final unit in walkers.take(3)) {
        expect(unit.position.dx - 30, closeTo(unitSpeed * 2, 0.0001));
      }
      expect(onager.position.dx - 30, closeTo(unitSpeed * 0.6 * 2, 0.0001));
      expect(speedOf(UnitType.onager) / speedOf(UnitType.infantry), 0.6);
    });

    test('a unit that reaches its target stops there and waits', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(120, 150));

      battle.tick(1);

      expect(infantry.position, const Offset(120, 150));
      expect(infantry.hasOrder, isFalse, reason: 'waiting for a new order');

      battle.tick(30);
      expect(infantry.position, const Offset(120, 150));
    });

    test('one huge frame never carries a unit past its target', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(200, 150));

      battle.tick(250);

      expect(infantry.position, const Offset(200, 150));
    });
  });

  group('the battlefield edge', () {
    test('an order off the field is pulled back onto its edge', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);

      battle.orderMove(infantry, const Offset(-500, 9999));

      final field = BattleField.whole;
      expect(infantry.target, Offset(field.left, field.bottom));
    });

    test('the unit walks to the edge and no further', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(100, -800));

      battle.tick(60);

      expect(infantry.position, Offset(100, BattleField.whole.top));
    });

    test('random orders never take any unit outside the field', () {
      final random = Random(7);
      final walkers = <BattleUnit>[
        for (var i = 0; i < 8; i++)
          unitAt(
            UnitType.values[i % 3],
            Offset(40.0 + i * 40, 80.0 + (i % 4) * 50),
          ),
      ];
      final battle = battleWith(walkers, seconds: 100000);

      for (var round = 0; round < 200; round++) {
        for (final unit in walkers) {
          if (random.nextBool()) {
            battle.orderMove(
              unit,
              Offset(
                random.nextDouble() * 2000 - 600,
                random.nextDouble() * 1600 - 600,
              ),
            );
          }
        }
        battle.tick(random.nextDouble() * 3);
        for (final unit in walkers) {
          expect(insideField(unit.position), isTrue, reason: '$unit');
        }
      }
    });
  });

  group('the castle, as movement now sees it', () {
    test('the attacker cannot cross an intact wall: it stops at its face', () {
      final infantry = unitAt(UnitType.infantry, Offset(700, frontWallSpot.dy));
      final battle = battleWith(<BattleUnit>[infantry]);
      infantry.target = Offset(1000, frontWallSpot.dy);

      battle.tick(30);

      expect(infantry.position.dx, stoppedOutsideFrontWall);
      expect(infantry.hasOrder, isFalse, reason: 'it went as far as it could');
    });

    test('a unit coming at the wall at an angle stops where its path hits', () {
      final from = Offset(700, frontWallSpot.dy);
      final infantry = unitAt(UnitType.infantry, from);
      final battle = battleWith(<BattleUnit>[infantry]);
      final to = Offset(900, from.dy + 60);
      infantry.target = to;

      battle.tick(30);

      expect(infantry.position.dx, closeTo(stoppedOutsideFrontWall, 0.0001));
      final along = (infantry.position.dx - from.dx) / (to.dx - from.dx);
      expect(
        infantry.position.dy,
        closeTo(from.dy + (to.dy - from.dy) * along, 0.0001),
      );
    });

    test('an intact gate is shut to the enemy, just like the wall', () {
      final cavalry = unitAt(
        UnitType.cavalry,
        Offset(700, frontGateway.center.dy),
      );
      final battle = battleWith(<BattleUnit>[cavalry]);
      cavalry.target = Offset(1000, cavalry.position.dy);

      battle.tick(30);

      expect(cavalry.position.dx, stoppedOutsideFrontWall);
    });

    test('the ground above and below the castle is open', () {
      final above = unitAt(
        UnitType.infantry,
        Offset(700, frontWallStone.top - 30),
      );
      final below = unitAt(
        UnitType.archer,
        Offset(700, frontWallStone.bottom + 30),
      );
      final battle = battleWith(<BattleUnit>[above, below]);
      above.target = Offset(1100, above.position.dy);
      below.target = Offset(1100, below.position.dy);

      battle.tick(60);

      expect(above.position.dx, 1100);
      expect(below.position.dx, 1100);
    });

    test('one huge frame cannot jump a unit over the wall', () {
      final infantry = unitAt(UnitType.infantry, Offset(100, frontWallSpot.dy));
      final battle = battleWith(<BattleUnit>[infantry], seconds: 100000);
      infantry.target = Offset(1140, frontWallSpot.dy);

      battle.tick(5000);

      expect(infantry.position.dx, stoppedOutsideFrontWall);
    });

    test('a stopped unit touches the stone with its drawn body, no more', () {
      final infantry = unitAt(UnitType.infantry, Offset(700, frontWallSpot.dy));
      final battle = battleWith(<BattleUnit>[infantry]);
      infantry.target = Offset(1000, frontWallSpot.dy);
      battle.tick(30);

      expect(UnitLook.radius, BattleField.unitRadius);
      expect(frontWallStone.left - infantry.position.dx, UnitLook.radius);
    });

    test('a step that does not reach the wall is left alone', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);

      expect(
        battle.stopBeforeCastle(
          infantry,
          const Offset(100, 150),
          const Offset(140, 150),
        ),
        isNull,
      );
    });

    test('the defender walks out through its own gate', () {
      final infantry = unitAt(
        UnitType.infantry,
        Offset(frontGateway.right + 40, frontGateway.center.dy),
        side: BattleRole.defense,
      );
      final battle = BattleState(
        units: <BattleUnit>[infantry],
        startingSeconds: 600,
        playerSide: BattleRole.defense,
      );
      infantry.target = Offset(600, frontGateway.center.dy);

      battle.tick(60);

      expect(infantry.position.dx, 600, reason: 'it walked out of the gate');
    });

    test('the defender cannot walk through its own intact wall', () {
      final archer = unitAt(
        UnitType.archer,
        Offset(frontWallStone.right + 40, frontWallSpot.dy),
        side: BattleRole.defense,
      );
      final battle = BattleState(
        units: <BattleUnit>[archer],
        startingSeconds: 600,
        playerSide: BattleRole.defense,
      );
      archer.target = Offset(600, frontWallSpot.dy);

      battle.tick(60);

      expect(archer.position.dx, stoppedInsideFrontWall);
    });
  });

  group('pausing again and again', () {
    test('twenty pauses later the clock and the walk still add up', () {
      final infantry = unitAt(UnitType.infantry, const Offset(30, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.orderMove(infantry, const Offset(530, 150));

      for (var i = 0; i < 20; i++) {
        battle.tick(0.5);
        battle.pause();
        battle.tick(3);
        battle.resume();
      }

      expect(battle.secondsLeft, closeTo(300 - 10, 0.0001));
      expect(infantry.position.dx, closeTo(30 + unitSpeed * 10, 0.0001));
      expect(battle.isPaused, isFalse);
    });
  });

  group('time running out', () {
    test('the clock stops dead on 0:00, and so does everyone', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry], seconds: 5);
      battle.orderMove(infantry, const Offset(500, 150));

      battle.tick(3);
      battle.tick(10);

      expect(battle.secondsLeft, 0);
      expect(battle.clockSeconds, 0);
      expect(battle.isOver, isTrue);
      expect(infantry.position.dx, closeTo(100 + unitSpeed * 5, 0.0001));

      final finalSpot = infantry.position;
      battle.tick(60);
      expect(infantry.position, finalSpot, reason: 'nothing moves after');
    });

    test('once time is up, nothing more can be done', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry], seconds: 1);
      battle.tick(2);

      battle.pause();
      expect(battle.isPaused, isFalse);
      expect(battle.select(infantry), isFalse);
      expect(battle.orderMove(infantry, const Offset(300, 150)), isFalse);
    });
  });

  group('telling the screen', () {
    test('the clock only asks for a redraw once a second', () {
      final battle = battleWith(<BattleUnit>[]);
      var redraws = 0;
      battle.addListener(() => redraws++);

      for (var i = 0; i < 4; i++) {
        battle.tick(0.25);
      }

      expect(redraws, 1);
    });

    test('pausing, picking and ordering each ask for a redraw', () {
      final infantry = unitAt(UnitType.infantry, const Offset(100, 150));
      final battle = battleWith(<BattleUnit>[infantry]);
      var redraws = 0;
      battle.addListener(() => redraws++);

      battle.pause();
      battle.select(infantry);
      battle.orderSelectedTo(const Offset(200, 150));
      battle.resume();

      expect(redraws, 4);
    });
  });
}
