import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/army_roster.dart';
import 'package:nha_hau_le/army/roster_unit.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_aftermath.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_reserve.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/game/unit_look.dart';
import 'package:nha_hau_le/state/campaign_two_ai.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

void report(String check, String what) {
  // ignore: avoid_print
  print('CHECK $check: $what');
}

BattleState battleWith(
  List<BattleUnit> units, {
  Map<BattleRole, List<ReserveUnit>>? reserves,
  Map<BattleRole, Set<int>>? wentIntoBattle,
  BattleRole playerSide = BattleRole.offense,
}) => BattleState(
  units: units,
  startingSeconds: 600,
  playerSide: playerSide,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
  reserves: reserves,
  wentIntoBattle: wentIntoBattle,
);

BattleUnit onTheField(RosterUnit owned, Offset at, {double? health}) =>
    BattleUnit(
      id: owned.id,
      type: owned.type,
      side: BattleRole.offense,
      position: at,
      health: health ?? owned.healthPercent.toDouble(),
    );

void main() {
  setUp(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('the roster keeps one unit per unit', () {
    test('every unit has its own id and its own health', () {
      final roster = ArmyRoster()
        ..add(UnitType.infantry, 2)
        ..add(UnitType.archer, 1, healthPercent: 55);

      expect(roster.units, hasLength(3));
      expect(
        roster.units.map((one) => one.id).toSet(),
        hasLength(3),
        reason: 'three different ids',
      );
      expect(roster.countOf(UnitType.infantry), 2);
      expect(
        roster.units
            .firstWhere((one) => one.type == UnitType.archer)
            .healthPercent,
        55,
      );
    });

    test('the groups the screens show are worked out from them', () {
      final roster = ArmyRoster()
        ..add(UnitType.infantry, 2)
        ..add(UnitType.infantry, 1, healthPercent: 50);

      expect(roster.groups, hasLength(2), reason: 'two healths, two lines');
      expect(roster.groups.first.quantity, 2);
      expect(roster.groups.first.healthPercent, 100);
      expect(roster.groups.last.quantity, 1);
      expect(roster.groups.last.healthPercent, 50);
    });

    test('units move between armies keeping their id and health', () {
      final garrison = ArmyRoster()..add(UnitType.onager, 1, healthPercent: 62);
      final force = ArmyRoster();
      final moving = garrison.takeAllUnits(UnitType.onager);

      force.addUnits(moving);

      expect(garrison.countOf(UnitType.onager), 0);
      expect(force.units.single.id, moving.single.id);
      expect(force.units.single.healthPercent, 62);
    });
  });

  group('a. a survivor keeps the health it ended on', () {
    test('55% on the field is 55% in the roster and the next battle', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 1});
      final owned = game.armyUnits.single;
      final unit = onTheField(owned, const Offset(200, 150));
      final battle = battleWith(
        <BattleUnit>[unit],
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.offense: {unit.id},
        },
      );
      unit.health = 55;

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: game.armyUnits),
      );

      expect(game.armyUnits.single.healthPercent, 55);
      expect(game.army.single.healthPercent, 55, reason: 'and in the groups');

      final next = DeploymentState.fromRoster(
        roster: game.armyUnits,
        role: BattleRole.offense,
      );
      expect(next.units.single.healthPercent, 55);
      report(
        'a',
        'an Infantry that ended a battle on 55 health is 55% in the roster, '
            '55% in the army list, and is laid out for the next battle on 55',
      );
    });

    test('a part-health unit rounds down, and never below 1', () {
      expect(survivorHealthPercent(55.9), 55);
      expect(survivorHealthPercent(0.4), 1, reason: 'alive means at least 1%');
      expect(survivorHealthPercent(100), 100);
    });
  });

  group('b. the dead are gone, the living are not', () {
    test('a destroyed unit leaves the roster and a survivor stays', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 2});
      final owned = game.armyUnits;
      final lives = onTheField(owned.first, const Offset(200, 150));
      final dies = onTheField(owned.last, const Offset(240, 150));
      final battle = battleWith(
        <BattleUnit>[lives, dies],
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.offense: {lives.id, dies.id},
        },
      );
      lives.health = 80;
      battle.units.remove(dies);

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: owned),
      );

      expect(game.countOf(UnitType.infantry), 1);
      expect(game.armyUnits.single.id, owned.first.id);
      expect(game.armyUnits.single.healthPercent, 80);
      report(
        'b',
        'of two Infantry, the one destroyed is gone from the roster for good '
            'and the survivor is still there on 80%',
      );
    });
  });

  group('c. a reserve unit that never spawned is untouched', () {
    test('it keeps its exact health, hurt or whole', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 2});
      final owned = game.armyUnits;
      final fights = onTheField(owned.first, const Offset(200, 150));
      final waits = owned.last..healthPercent = 42;
      final battle = battleWith(
        <BattleUnit>[fights],
        reserves: <BattleRole, List<ReserveUnit>>{
          BattleRole.offense: <ReserveUnit>[
            ReserveUnit(id: waits.id, type: waits.type, healthPercent: 42),
          ],
        },
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.offense: {fights.id},
        },
      );
      fights.health = 10;

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: owned),
      );

      final stillThere = game.armyUnits.firstWhere((one) => one.id == waits.id);
      expect(stillThere.healthPercent, 42, reason: 'untouched, not healed');
      expect(
        game.armyUnits.firstWhere((one) => one.id == fights.id).healthPercent,
        10,
      );
      report(
        'c',
        'the reserve Infantry was never called on and is still on exactly '
            '42%, while the one that fought came home on 10%',
      );
    });

    test('a reserve unit that DID spawn counts as having fought', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 1});
      final owned = game.armyUnits;
      final spawned = onTheField(owned.single, const Offset(200, 150));
      final battle = battleWith(
        <BattleUnit>[spawned],
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.offense: {spawned.id},
        },
      );
      battle.units.remove(spawned);

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: owned),
      );

      expect(game.hasArmy, isFalse, reason: 'it went out and did not return');
    });
  });

  group('d. a retreat writes its penalty back', () {
    test('the units the retreat caught come home hurt or not at all', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 1});
      final owned = game.armyUnits;
      final unit = onTheField(owned.single, const Offset(200, 150));
      final battle = battleWith(
        <BattleUnit>[
          unit,
          BattleUnit(
            id: 9001,
            type: UnitType.infantry,
            side: BattleRole.defense,
            position: const Offset(900, 150),
          ),
        ],
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.offense: {unit.id},
        },
      );

      final losses = battle.retreat();
      expect(battle.isStopped, isTrue, reason: 'a retreat stops the battle');
      expect(losses.caught, greaterThan(0), reason: 'a retreat is never free');

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: owned),
      );

      if (battle.unitById(unit.id) == null) {
        expect(game.hasArmy, isFalse, reason: 'the retreat destroyed it');
        report('d', 'the retreat destroyed the unit and it left the roster');
      } else {
        expect(
          game.armyUnits.single.healthPercent,
          survivorHealthPercent(unit.health),
          reason: 'the retreat damage came home with it',
        );
        report(
          'd',
          'the retreat left the unit on ${unit.health.round()} health and '
              'the roster now says ${game.armyUnits.single.healthPercent}%',
        );
      }
    });
  });

  group('e. a DEFENSIVE battle writes back too', () {
    test("the player's own garrison keeps its damage", () {
      playerBattleRole = BattleRole.defense;
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.archer: 2});
      final owned = game.armyUnits;
      final lives = BattleUnit(
        id: owned.first.id,
        type: UnitType.archer,
        side: BattleRole.defense,
        position: BattleField.defenderCastle.rings.first.interior.center,
      );
      final dies = BattleUnit(
        id: owned.last.id,
        type: UnitType.archer,
        side: BattleRole.defense,
        position:
            BattleField.defenderCastle.rings.first.interior.center +
            const Offset(30, 0),
      );
      final battle = battleWith(
        <BattleUnit>[lives, dies],
        playerSide: BattleRole.defense,
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.defense: {lives.id, dies.id},
        },
      );
      lives.health = 33;
      battle.units.remove(dies);

      game.applyBattleResult(
        aftermathOf(battle, battle.playerSide, owned: owned),
      );

      expect(game.countOf(UnitType.archer), 1);
      expect(game.armyUnits.single.healthPercent, 33);
      report(
        'e',
        'defending their own base, the player lost one Archer for good and '
            'the other came home on 33%',
      );
    });
  });

  group('f. a unit at 40% or lower is drawn wounded', () {
    test('the line is 40 and it is inclusive', () {
      expect(woundedAtPercent, 40);
      expect(UnitLook.isWounded(41), isFalse);
      expect(UnitLook.isWounded(40), isTrue, reason: '40 is already wounded');
      expect(UnitLook.isWounded(1), isTrue);
      expect(UnitLook.isWounded(100), isFalse);
    });

    test('a hurt unit is laid out wounded BEFORE a shot is fired', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 2});
      game.applyBattleResult(
        BattleAftermath(
          healthLeft: <int, int>{game.armyUnits.first.id: 40},
          lost: const <int>{},
        ),
      );

      final next = DeploymentState.fromRoster(
        roster: game.armyUnits,
        role: BattleRole.offense,
      );
      final wounded = next.units.where(
        (one) => UnitLook.isWounded(one.healthPercent.toDouble()),
      );

      expect(wounded, hasLength(1));
      expect(wounded.single.healthPercent, 40);
      report(
        'f',
        'laid out for the next battle, the Infantry on 40% is already drawn '
            'wounded and the one on 100% is not',
      );
    });

    test('a wounded unit is drawn in a different colour', () {
      expect(
        UnitLook.woundedColourOf(UnitType.infantry),
        isNot(UnitLook.colourOf(UnitType.infantry)),
      );
    });
  });

  group('g. a new purchase starts at full health', () {
    test('bought units join at 100%, whatever else is in the army', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 1});
      game.applyBattleResult(
        BattleAftermath(
          healthLeft: <int, int>{game.armyUnits.single.id: 20},
          lost: const <int>{},
        ),
      );

      game.buyUnits(<UnitType, int>{UnitType.infantry: 1});

      final healths = game.armyUnits.map((one) => one.healthPercent).toList()
        ..sort();
      expect(healths, <int>[20, 100]);
      report(
        'g',
        'with a 20% Infantry already in the army, a freshly bought one '
            'joined at 100% and the hurt one stayed hurt',
      );
    });
  });

  group("h. the AI's survivors keep their damage", () {
    test('a garrison written back is hurt, not healed', () {
      final ai = CampaignTwoAi()..startDay(3);
      final before = ai.homeArmyUnits;
      expect(before, isNotEmpty, reason: 'it starts with a garrison');
      final hurt = before.first;
      final killed = before.last;

      ai.recordDefenceResult(
        BattleAftermath(
          healthLeft: <int, int>{hurt.id: 45},
          lost: <int>{killed.id},
        ),
      );

      final after = ai.homeArmyUnits;
      expect(
        after.firstWhere((one) => one.id == hurt.id).healthPercent,
        45,
        reason: 'still hurt the next day',
      );
      expect(
        after.map((one) => one.id),
        isNot(contains(killed.id)),
        reason: 'and the dead one is gone',
      );
      expect(after, hasLength(before.length - 1));
      report(
        'h',
        "campaign 2's garrison kept a unit on 45% into the next day and lost "
            'the dead one for good',
      );
    });

    test('a defence writes each unit back to the army it set off from', () {
      final ai = CampaignTwoAi()..startDay(3);
      ai.recordAttackSurvivors(<ArmyGroup>[
        const ArmyGroup(unit: UnitType.cavalry, quantity: 1, healthPercent: 70),
      ]);
      final home = ai.homeArmyUnits;
      final fromTheForce = home.firstWhere(
        (one) => one.type == UnitType.cavalry && one.healthPercent == 70,
      );

      ai.recordDefenceResult(
        BattleAftermath(
          healthLeft: <int, int>{fromTheForce.id: 25},
          lost: const <int>{},
        ),
      );

      expect(
        ai.attackForce.single.healthPercent,
        25,
        reason: 'it went back into the attack force, not the garrison',
      );
      expect(
        ai.garrison.every((group) => group.healthPercent == 100),
        isTrue,
        reason: 'the garrison was not touched',
      );
    });
  });

  group('the Ladder rule', () {
    test('an unused Ladder comes home and a scaled one is used up', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 3});
      final owned = game.armyUnits;
      final carriers = owned
          .where((one) => one.type == UnitType.infantry)
          .toList();
      final ladders = owned
          .where((one) => one.type == UnitType.ladder)
          .toList();

      final keeping = BattleUnit(
        id: carriers.first.id,
        type: UnitType.infantry,
        side: BattleRole.offense,
        position: const Offset(200, 150),
        laddersCarried: 1,
      );
      final used = BattleUnit(
        id: carriers.last.id,
        type: UnitType.infantry,
        side: BattleRole.offense,
        position: const Offset(240, 150),
      );
      final raised = BattleUnit(
        id: 9100,
        type: UnitType.ladder,
        side: BattleRole.offense,
        position: const Offset(260, 150),
        isFixedInPlace: true,
        isRaisedLadder: true,
      );
      final battle = battleWith(
        <BattleUnit>[keeping, used, raised],
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.offense: {
            keeping.id,
            used.id,
            ladders.first.id,
            ladders[1].id,
          },
        },
      );

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: owned),
      );

      expect(
        game.countOf(UnitType.ladder),
        2,
        reason: 'the carried one and the one that never left, not the raised',
      );
      expect(
        game.armyUnits
            .where((one) => one.type == UnitType.ladder)
            .every((one) => one.healthPercent == 100),
        isTrue,
        reason: 'a Ladder is never hurt, only used up',
      );
      report(
        'Ladders',
        'of three Ladders, the carried one and the one left in the tray came '
            'home and the scaled one was used up',
      );
    });

    test('a put-down Ladder on the field is unused, so it comes home', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 1, UnitType.ladder: 1});
      final owned = game.armyUnits;
      final carrier = owned.firstWhere((one) => one.type == UnitType.infantry);
      final ladder = owned.firstWhere((one) => one.type == UnitType.ladder);
      final putDown = BattleUnit(
        id: 9200,
        type: UnitType.ladder,
        side: BattleRole.offense,
        position: const Offset(260, 150),
      );
      final battle = battleWith(
        <BattleUnit>[
          BattleUnit(
            id: carrier.id,
            type: UnitType.infantry,
            side: BattleRole.offense,
            position: const Offset(200, 150),
          ),
          putDown,
        ],
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.offense: {carrier.id, ladder.id},
        },
      );

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: owned),
      );

      expect(game.countOf(UnitType.ladder), 1);
    });

    test('a Ladder lost with its carrier is gone', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 1, UnitType.ladder: 1});
      final owned = game.armyUnits;
      final carrier = owned.firstWhere((one) => one.type == UnitType.infantry);
      final ladder = owned.firstWhere((one) => one.type == UnitType.ladder);
      final battle = battleWith(
        <BattleUnit>[],
        wentIntoBattle: <BattleRole, Set<int>>{
          BattleRole.offense: {carrier.id, ladder.id},
        },
      );

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: owned),
      );

      expect(game.hasArmy, isFalse, reason: 'carrier and Ladder both gone');
    });
  });

  group('what did NOT change', () {
    test('the Launch Attack popup and the army list still read counts', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1});
      game.applyBattleResult(
        BattleAftermath(
          healthLeft: <int, int>{game.armyUnits.first.id: 30},
          lost: const <int>{},
        ),
      );

      expect(game.roster, <UnitType, int>{
        UnitType.infantry: 2,
        UnitType.ladder: 1,
      }, reason: 'health does not change what the popup counts');
      expect(game.totalUnits, 3);
      expect(game.totalTroops, 2, reason: 'a Ladder is not a troop');
    });

    test('a unit never deployed at all is left where it was', () {
      final game = GameState()
        ..addGold(99999)
        ..buyUnits(<UnitType, int>{UnitType.infantry: 1});
      final owned = game.armyUnits;
      final battle = battleWith(<BattleUnit>[]);

      game.applyBattleResult(
        aftermathOf(battle, BattleRole.offense, owned: owned),
      );

      expect(game.countOf(UnitType.infantry), 1);
      expect(game.armyUnits.single.healthPercent, 100);
    });
  });
}
