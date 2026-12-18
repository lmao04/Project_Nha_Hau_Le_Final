import 'dart:ui' show Rect;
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
import 'package:nha_hau_le/game/earn_gold_config.dart';

import 'test_helpers.dart';

void report(String what) {
  // ignore: avoid_print
  print('PART 2: $what');
}

BattleUnit attacker(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
);

BattleUnit defender(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
);

BattleState siege(List<BattleUnit> units, {int campaign = 2}) => BattleState(
  units: <BattleUnit>[...units],
  startingSeconds: 900,
  playerSide: BattleRole.defense,
  campaign: campaign,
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
Rect get yard => castle.rings.first.interior;
CastlePart get frontWall => CastlePart.wall(ring: 0, side: attackerComesFrom);
CastlePart get frontGate => CastlePart.gate(ring: 0, side: attackerComesFrom);
Offset get muster => Offset(BattleField.attackerZone.center.dx, 180);

CastlePart? standingOn(BattleState battle, BattleUnit unit) =>
    battle.castleParts.partUnder(unit.position);

void main() {
  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  void aiAttacks(int campaign) {
    currentCampaign = campaign;
    playerBattleRole = BattleRole.defense;
  }

  group('the number', () {
    test('a unit is aimed a clear width past the middle of the gateway', () {
      expect(gatewayPushThrough, 40);
      expect(
        gatewayPushThrough - 7,
        greaterThan(BattleField.unitRadius * 2),
        reason: 'a whole unit fits between it and the stone',
      );
    });
  });

  group('1. campaign 2 branch C: through the gate, not into it', () {
    test('once the gate falls they all walk through and keep going', () {
      aiAttacks(2);
      final party = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          attacker(UnitType.infantry, muster + Offset(0, i * 30)),
        attacker(UnitType.cavalry, muster + const Offset(0, 100)),
      ];
      final battle = siege(party);
      expect(battle.attackerAi!.plan, AttackPlan.gateRush);

      battle.destroyCastlePart(frontGate);
      run(battle, 300);

      for (final unit in party) {
        expect(
          standingOn(battle, unit),
          isNull,
          reason: '${unit.type.name} stopped in the gateway',
        );
        expect(
          rectHoldsPoint(yard, unit.position),
          isTrue,
          reason: '${unit.type.name} did not get inside',
        );
      }
      expect(
        battle.attackerAi!.step,
        AttackStep.done,
        reason: 'the branch finished, because somebody really got inside',
      );
      expect(
        battle.attackerAi!.stance,
        isNot(AttackStance.followingThePlan),
        reason: 'and the unit-count decision took over',
      );
      report(
        'branch C: all ${party.length} went through the gateway into the '
        'yard, none left on the stone, and the plan handed over to '
        '${battle.attackerAi!.stance.name}',
      );
    });

    test('and they carry on to whatever the decision gives them', () {
      aiAttacks(2);
      final party = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          attacker(UnitType.infantry, muster + Offset(0, i * 30)),
      ];
      final mark = defender(UnitType.archer, yard.center);
      final battle = siege(<BattleUnit>[...party, mark]);

      battle.destroyCastlePart(frontGate);
      run(battle, 300);

      expect(
        battle.attackerAi!.stance,
        AttackStance.searchAndDestroy,
        reason: 'it had the numbers, so it hunts',
      );
      expect(
        mark.isAlive && mark.health == fullHealth,
        isFalse,
        reason: 'they went in after it rather than standing in the doorway',
      );
      report(
        'branch C: with a defender in the yard they went in after it — it is '
        '${mark.isAlive ? '${mark.health.round()} health' : 'dead'}',
      );
    });
  });

  group('2. the other campaign 2 branches', () {
    test('branch B pushes through its breach instead of parking in it', () {
      aiAttacks(2);
      final onager = attacker(UnitType.onager, muster);
      final party = <BattleUnit>[
        for (var i = 0; i < 2; i++)
          attacker(UnitType.infantry, muster + Offset(0, i * 30)),
        attacker(UnitType.cavalry, muster + const Offset(0, 90)),
      ];
      final battle = siege(<BattleUnit>[onager, ...party]);
      expect(battle.attackerAi!.plan, AttackPlan.onagerBombardment);

      battle.destroyCastlePart(frontWall);
      battle.destroyCastlePart(frontGate);
      run(battle, 300);

      for (final unit in party) {
        expect(
          standingOn(battle, unit),
          isNull,
          reason: '${unit.type.name} stopped on the rubble',
        );
        expect(rectHoldsPoint(yard, unit.position), isTrue);
      }
      report(
        'branch B: all ${party.length} pushed through into the yard, none '
        'left standing in the breach',
      );
    });

    test('branch A sends its Infantry in through the gate the same way', () {
      aiAttacks(2);
      final carrier = attacker(UnitType.infantry, muster);
      carrier.laddersCarried = 1;
      final party = <BattleUnit>[
        carrier,
        for (var i = 0; i < 2; i++)
          attacker(UnitType.infantry, muster + Offset(0, 40.0 + i * 30)),
      ];
      final battle = siege(party);
      expect(battle.attackerAi!.plan, AttackPlan.ladderEscalade);

      battle.destroyCastlePart(frontGate);
      run(battle, 300);

      final inside = party
          .where((unit) => unit.isAlive && rectHoldsPoint(yard, unit.position))
          .length;
      final onStone = party
          .where((unit) => unit.isAlive && standingOn(battle, unit) != null)
          .length;
      expect(onStone, 0, reason: 'nobody is standing on the masonry');
      expect(inside, greaterThan(0), reason: 'and they got in');
      report(
        'branch A: $inside of ${party.length} ended up in the yard and '
        '$onStone on the stone',
      );
    });
  });

  group('3. the other campaigns are not affected', () {
    test('campaign 1 has no attacking AI at all', () {
      currentCampaign = 1;
      playerBattleRole = BattleRole.offense;
      final garrison = <BattleUnit>[
        defender(UnitType.archer, yard.center),
        defender(UnitType.infantry, yard.center + const Offset(0, 40)),
      ];
      final stoodAt = <int, Offset>{
        for (final unit in garrison) unit.id: unit.position,
      };
      final battle = BattleState(
        units: <BattleUnit>[
          ...garrison,
          attacker(UnitType.infantry, Offset(castle.footprint.left - 180, 150)),
        ],
        startingSeconds: 900,
        playerSide: BattleRole.offense,
        campaign: 1,
        random: const FixedRandom(doubleValue: 1),
      );
      expect(battle.attackerAi, isNull, reason: 'the player attacks');
      expect(battle.defenderAi, isNull, reason: 'campaign 1 stands still');

      battle.destroyCastlePart(
        CastlePart.gate(ring: 0, side: attackerComesFrom),
      );
      run(battle, 120);

      for (final unit in garrison) {
        expect(unit.position, stoodAt[unit.id], reason: 'it never moved');
      }
      report(
        'campaign 1: no brain on either side, so breaching its gate moved '
        'nobody',
      );
    });

    test('campaign 3 besieging the player goes through the gate too', () {
      aiAttacks(3);
      final party = <BattleUnit>[
        for (var i = 0; i < 3; i++)
          attacker(UnitType.infantry, muster + Offset(0, i * 30)),
      ];
      final battle = siege(party, campaign: 3);

      battle.destroyCastlePart(frontGate);
      run(battle, 300);

      for (final unit in party.where((unit) => unit.isAlive)) {
        expect(
          standingOn(battle, unit),
          isNull,
          reason: '${unit.type.name} stopped in the gateway',
        );
      }
      report(
        'campaign 3: its besieging army went through the gateway as well — '
        'the same code, so the same fix',
      );
    });

    test("campaign 3's own garrison is untouched by this", () {
      expect(gatewayPushThrough, 40);
      currentCampaign = 3;
      playerBattleRole = BattleRole.offense;
      final battle = BattleState(
        units: <BattleUnit>[
          defender(UnitType.archer, yard.center),
          attacker(UnitType.infantry, Offset(castle.footprint.left - 180, 238)),
        ],
        startingSeconds: 900,
        playerSide: BattleRole.offense,
        campaign: 3,
        random: const FixedRandom(doubleValue: 1),
      );
      expect(battle.defenderAi, isNotNull);
      expect(battle.attackerAi, isNull);
      expect(() => run(battle, 60), returnsNormally);
    });
  });
}
