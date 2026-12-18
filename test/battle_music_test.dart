import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_music.dart';
import 'package:nha_hau_le/battle/battle_reserve.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

import 'test_helpers.dart';

BattleUnit soldier(
  Offset at, {
  BattleRole side = BattleRole.offense,
  UnitType type = UnitType.infantry,
}) => BattleUnit(id: nextFieldUnitId(), type: type, side: side, position: at);

List<ReserveUnit> waiting(int count) => <ReserveUnit>[
  for (var i = 0; i < count; i++)
    ReserveUnit(id: nextFieldUnitId(), type: UnitType.infantry),
];

({BattleState battle, List<BattleUnit> troops}) battleWith({
  required int count,
  BattleRole side = BattleRole.offense,
  BattleRole playerSide = BattleRole.offense,
  List<ReserveUnit>? reserve,
  int otherSideCount = 40,
}) {
  final other = side == BattleRole.offense
      ? BattleRole.defense
      : BattleRole.offense;
  final troops = <BattleUnit>[
    for (var i = 0; i < count; i++)
      soldier(Offset(60 + i * 30, 100), side: side),
  ];
  final enemies = <BattleUnit>[
    for (var i = 0; i < otherSideCount; i++)
      soldier(Offset(700 + (i % 8) * 30, 260 + (i ~/ 8) * 30), side: other),
  ];
  return (
    battle: BattleState(
      units: <BattleUnit>[...troops, ...enemies],
      startingSeconds: 600,
      playerSide: playerSide,
      random: const FixedRandom(doubleValue: 1),
      reserves: reserve == null
          ? null
          : <BattleRole, List<ReserveUnit>>{side: reserve},
    ),
    troops: troops,
  );
}

void killOff(BattleState battle, BattleUnit unit) {
  unit.health = 0;
  battle.tick(0.25);
}

void main() {
  group('1. the rule on its own', () {
    test('the config value is 40%', () {
      expect(desperateTroopFraction, 0.40);
    });

    test('below 40% of the starting army is desperate', () {
      expect(sideHasTurnedDesperate(troopsLeft: 3, startedWith: 10), isTrue);
      expect(sideHasTurnedDesperate(troopsLeft: 4, startedWith: 10), isFalse);
      expect(sideHasTurnedDesperate(troopsLeft: 5, startedWith: 10), isFalse);
      expect(sideHasTurnedDesperate(troopsLeft: 0, startedWith: 10), isTrue);
    });

    test('exactly 40% is not desperate, at any army size', () {
      expect(sideHasTurnedDesperate(troopsLeft: 2, startedWith: 5), isFalse);
      expect(sideHasTurnedDesperate(troopsLeft: 8, startedWith: 20), isFalse);
      expect(sideHasTurnedDesperate(troopsLeft: 40, startedWith: 100), isFalse);
      expect(sideHasTurnedDesperate(troopsLeft: 1, startedWith: 5), isTrue);
      expect(sideHasTurnedDesperate(troopsLeft: 7, startedWith: 20), isTrue);
      expect(sideHasTurnedDesperate(troopsLeft: 39, startedWith: 100), isTrue);
    });

    test('a side that brought nothing is never desperate', () {
      expect(sideHasTurnedDesperate(troopsLeft: 0, startedWith: 0), isFalse);
    });
  });

  group('2. what "total units" means', () {
    test('the starting total counts the field AND the reserve', () {
      final set = battleWith(count: 4, reserve: waiting(6));

      expect(set.battle.startedWithTroops(BattleRole.offense), 10);
      expect(set.battle.troopsLeftOf(BattleRole.offense), 10);
      expect(set.battle.troopsOn(BattleRole.offense), 4);
      expect(set.battle.reserveCountOf(BattleRole.offense), 6);
    });

    test('what is left counts the field AND the reserve too', () {
      final set = battleWith(count: 4, reserve: waiting(6));

      killOff(set.battle, set.troops[0]);

      expect(set.battle.troopsLeftOf(BattleRole.offense), 9);
      expect(set.battle.hasTurnedDesperate, isFalse);
    });

    test('a reserve unit walking on does not change the count', () {
      final set = battleWith(count: 10, reserve: waiting(10));
      final battle = set.battle;

      killOff(battle, set.troops[0]);
      killOff(battle, set.troops[1]);

      expect(battle.reserveCountOf(BattleRole.offense), lessThan(10));
      expect(battle.troopsLeftOf(BattleRole.offense), 18);
      expect(battle.startedWithTroops(BattleRole.offense), 20);
    });

    test('a battle with a reserve needs the reserve killed too', () {
      final set = battleWith(count: 4, reserve: waiting(6));
      final battle = set.battle;

      for (final troop in set.troops) {
        killOff(battle, troop);
      }

      expect(
        battle.troopsLeftOf(BattleRole.offense),
        greaterThanOrEqualTo(4),
        reason: 'the reserve has walked on to replace them',
      );
      expect(battle.hasTurnedDesperate, isFalse);
    });
  });

  group('3. inside a running battle', () {
    test('a fresh battle has not turned desperate', () {
      expect(battleWith(count: 10).battle.hasTurnedDesperate, isFalse);
    });

    test('the PLAYER dropping below 40% turns it desperate', () {
      final set = battleWith(count: 10);
      final battle = set.battle;

      for (var i = 0; i < 6; i++) {
        killOff(battle, set.troops[i]);
        expect(
          battle.hasTurnedDesperate,
          isFalse,
          reason: '${10 - i - 1} of 10 left is still 40% or more',
        );
      }
      expect(battle.troopsLeftOf(BattleRole.offense), 4);

      killOff(battle, set.troops[6]);

      expect(battle.troopsLeftOf(BattleRole.offense), 3);
      expect(battle.hasTurnedDesperate, isTrue);
    });

    test('the AI dropping below 40% turns it desperate too', () {
      final set = battleWith(
        count: 10,
        side: BattleRole.offense,
        playerSide: BattleRole.defense,
      );
      final battle = set.battle;

      for (var i = 0; i < 6; i++) {
        killOff(battle, set.troops[i]);
      }
      expect(battle.hasTurnedDesperate, isFalse);

      killOff(battle, set.troops[6]);

      expect(battle.hasTurnedDesperate, isTrue);
      expect(
        battle.troopsLeftOf(battle.playerSide),
        battle.startedWithTroops(battle.playerSide),
        reason: "the player's own side has lost nobody",
      );
    });

    test('it never goes back once it has turned', () {
      final set = battleWith(count: 10, reserve: waiting(2));
      final battle = set.battle;

      for (var i = 0; i < 8; i++) {
        killOff(battle, set.troops[i]);
      }
      expect(battle.hasTurnedDesperate, isTrue);

      for (var i = 0; i < 20; i++) {
        battle.tick(0.25);
      }
      expect(battle.hasTurnedDesperate, isTrue);
    });

    test('a Ladder is equipment, so losing one is not losing a troop', () {
      final set = battleWith(count: 4);
      final battle = set.battle;
      final ladder = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.ladder,
        side: BattleRole.offense,
        position: const Offset(80, 200),
      );
      battle.units.add(ladder);

      expect(battle.startedWithTroops(BattleRole.offense), 4);

      killOff(battle, ladder);

      expect(battle.troopsLeftOf(BattleRole.offense), 4);
      expect(battle.hasTurnedDesperate, isFalse);
    });
  });
}
