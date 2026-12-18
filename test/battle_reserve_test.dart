import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/battle_reserve.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

import 'test_helpers.dart';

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

BattleState battleWith(
  List<BattleUnit> units, {
  BattleRole playerSide = BattleRole.offense,
  Map<BattleRole, List<ReserveUnit>>? reserves,
  Random? random,
}) => BattleState(
  units: units,
  startingSeconds: 600,
  playerSide: playerSide,
  random: random ?? const FixedRandom(doubleValue: 1),
  reserves: reserves,
);

List<ReserveUnit> waiting(UnitType type, int count) => <ReserveUnit>[
  for (var i = 0; i < count; i++)
    ReserveUnit(id: nextFieldUnitId(), type: type),
];

({BattleState battle, List<BattleUnit> victims}) battleToWhittleDown({
  required int count,
  required List<ReserveUnit> reserve,
  BattleRole side = BattleRole.offense,
  BattleRole playerSide = BattleRole.offense,
  Random? random,
}) {
  final other = side == BattleRole.offense
      ? BattleRole.defense
      : BattleRole.offense;
  final victims = <BattleUnit>[
    for (var i = 0; i < count; i++)
      soldier(UnitType.infantry, Offset(100 + i * 40, 100), side: side),
  ];
  final enemy = soldier(UnitType.archer, const Offset(600, 280), side: other);

  return (
    battle: battleWith(
      <BattleUnit>[...victims, enemy],
      playerSide: playerSide,
      reserves: <BattleRole, List<ReserveUnit>>{side: reserve},
      random: random,
    ),
    victims: victims,
  );
}

void killOff(BattleState battle, BattleUnit unit) {
  unit.health = 0;
  battle.tick(0.25);
}

void main() {
  group('5. reserves walk on every other loss', () {
    test('two losses bring two on, four bring two more', () {
      final set = battleToWhittleDown(
        count: 6,
        reserve: waiting(UnitType.cavalry, 6),
      );
      final battle = set.battle;

      expect(battle.troopsOn(BattleRole.offense), 6);
      expect(battle.reserveCountOf(BattleRole.offense), 6);

      killOff(battle, set.victims[0]);
      expect(battle.lossesOf(BattleRole.offense), 1);
      expect(battle.reserveCountOf(BattleRole.offense), 6);
      expect(battle.troopsOn(BattleRole.offense), 5);

      killOff(battle, set.victims[1]);
      expect(battle.lossesOf(BattleRole.offense), 2);
      expect(battle.reserveCountOf(BattleRole.offense), 4);
      expect(battle.troopsOn(BattleRole.offense), 6);

      killOff(battle, set.victims[2]);
      expect(battle.reserveCountOf(BattleRole.offense), 4);

      killOff(battle, set.victims[3]);
      expect(battle.lossesOf(BattleRole.offense), 4);
      expect(battle.reserveCountOf(BattleRole.offense), 2);
    });

    test('two lost in the same frame still bring exactly two on', () {
      final set = battleToWhittleDown(
        count: 4,
        reserve: waiting(UnitType.cavalry, 4),
      );
      final battle = set.battle;

      set.victims[0].health = 0;
      set.victims[1].health = 0;
      battle.tick(0.25);

      expect(battle.lossesOf(BattleRole.offense), 2);
      expect(battle.reserveCountOf(BattleRole.offense), 2);
    });

    test('four lost in one frame bring two batches on', () {
      final set = battleToWhittleDown(
        count: 5,
        reserve: waiting(UnitType.cavalry, 6),
      );
      final battle = set.battle;

      for (var i = 0; i < 4; i++) {
        set.victims[i].health = 0;
      }
      battle.tick(0.25);

      expect(battle.lossesOf(BattleRole.offense), 4);
      expect(battle.reserveCountOf(BattleRole.offense), 2);
      expect(battle.troopsOn(BattleRole.offense), 5);
    });

    test('an odd one left in the reserve still comes on', () {
      final set = battleToWhittleDown(
        count: 3,
        reserve: waiting(UnitType.cavalry, 1),
      );
      final battle = set.battle;

      killOff(battle, set.victims[0]);
      killOff(battle, set.victims[1]);

      expect(battle.reserveCountOf(BattleRole.offense), 0);
      expect(battle.troopsOn(BattleRole.offense), 2);
    });

    test('an empty reserve simply stops helping', () {
      final set = battleToWhittleDown(count: 5, reserve: <ReserveUnit>[]);
      final battle = set.battle;

      killOff(battle, set.victims[0]);
      killOff(battle, set.victims[1]);
      killOff(battle, set.victims[2]);
      killOff(battle, set.victims[3]);

      expect(battle.lossesOf(BattleRole.offense), 4);
      expect(battle.reserveCountOf(BattleRole.offense), 0);
      expect(battle.troopsOn(BattleRole.offense), 1);
      expect(battle.outcome, BattleOutcome.undecided);
    });

    test('a lost Ladder calls nobody in', () {
      final carrier = soldier(UnitType.infantry, openGround);
      final ladder = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.ladder,
        side: BattleRole.offense,
        position: openGround,
        isFixedInPlace: true,
        isRaisedLadder: true,
      );
      final enemy = soldier(
        UnitType.archer,
        const Offset(600, 280),
        side: BattleRole.defense,
      );
      final battle = battleWith(
        <BattleUnit>[carrier, ladder, enemy],
        reserves: <BattleRole, List<ReserveUnit>>{
          BattleRole.offense: waiting(UnitType.cavalry, 2),
        },
      );

      ladder.health = 0;
      battle.tick(0.25);
      carrier.health = 0;
      battle.tick(0.25);

      expect(battle.lossesOf(BattleRole.offense), 1);
      expect(battle.reserveCountOf(BattleRole.offense), 2);
    });

    test('the attacker walks on along its own rear line', () {
      final set = battleToWhittleDown(
        count: 2,
        reserve: waiting(UnitType.cavalry, 2),
      );
      final battle = set.battle;

      set.victims[0].health = 0;
      set.victims[1].health = 0;
      battle.tick(0.25);

      final arrivals = battle.units
          .where((unit) => unit.side == BattleRole.offense)
          .toList();
      expect(arrivals, hasLength(2));
      for (final arrival in arrivals) {
        expect(arrival.position.dx, BattleField.lineThreeX);
        expect(
          rectHoldsPoint(BattleField.attackerZone, arrival.position),
          isTrue,
          reason: 'inside its own zone',
        );
      }
      expect(arrivals.first.position, isNot(arrivals.last.position));
    });

    test('the defender walks on inside its own courtyard', () {
      final set = battleToWhittleDown(
        count: 2,
        reserve: waiting(UnitType.cavalry, 2),
        side: BattleRole.defense,
        playerSide: BattleRole.defense,
      );
      final battle = set.battle;

      set.victims[0].health = 0;
      set.victims[1].health = 0;
      battle.tick(0.25);

      final arrivals = battle.units
          .where((unit) => unit.side == BattleRole.defense)
          .toList();
      final yard = BattleField.defenderCastle.courtyard;
      expect(arrivals, hasLength(2));
      for (final arrival in arrivals) {
        expect(
          rectHoldsPoint(yard, arrival.position),
          isTrue,
          reason: 'inside the base',
        );
        expect(yard.right - arrival.position.dx, greaterThanOrEqualTo(10));
        expect(arrival.position.dy - yard.top, greaterThanOrEqualTo(10));
        expect(yard.bottom - arrival.position.dy, greaterThanOrEqualTo(10));
      }
      expect(arrivals.first.position, isNot(arrivals.last.position));
    });

    test('arrivals are whole, fresh units that can fight', () {
      final set = battleToWhittleDown(
        count: 2,
        reserve: waiting(UnitType.onager, 2),
      );
      final battle = set.battle;

      set.victims[0].health = 0;
      set.victims[1].health = 0;
      battle.tick(0.25);

      final arrivals = battle.units.where(
        (unit) => unit.type == UnitType.onager,
      );
      expect(arrivals, hasLength(2));
      for (final arrival in arrivals) {
        expect(arrival.health, fullHealth);
        expect(arrival.canFight, isTrue);
        expect(arrival.hasOrder, isFalse);
      }
    });

    test('the reserve comes out of what was left in the tray', () {
      final player = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 14, UnitType.ladder: 1},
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

      expect(
        player.reserve.where((u) => u.type != UnitType.ladder),
        hasLength(2),
      );
      expect(battle.reserveCountOf(BattleRole.offense), 2);
      expect(battle.reserveCountOf(BattleRole.defense), 0);
    });

    test('a Ladder left in the tray is not a reserve unit', () {
      final player = DeploymentState(
        roster: <UnitType, int>{UnitType.cavalry: 12, UnitType.ladder: 1},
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

      expect(
        player.reserve.where((u) => u.type == UnitType.ladder),
        hasLength(1),
        reason: 'the Ladder had nobody to ride with',
      );
      expect(battle.reserveCountOf(BattleRole.offense), 0);
    });
  });

  group('6a. the counter rules', () {
    test('the triangle is read from the Stage 3 matchups', () {
      expect(counterTo(UnitType.cavalry), UnitType.infantry);
      expect(counterTo(UnitType.archer), UnitType.cavalry);
      expect(counterTo(UnitType.infantry), UnitType.archer);
      expect(counterTo(UnitType.onager), isNull);
      expect(counterTo(UnitType.ladder), isNull);
    });

    test('one type has to lead by two to stand out', () {
      expect(
        standOutType(<UnitType>[
          UnitType.infantry,
          UnitType.infantry,
          UnitType.infantry,
          UnitType.archer,
          UnitType.cavalry,
        ]),
        UnitType.infantry,
      );
      expect(
        standOutType(<UnitType>[
          UnitType.infantry,
          UnitType.infantry,
          UnitType.archer,
          UnitType.cavalry,
        ]),
        isNull,
      );
      expect(
        standOutType(<UnitType>[
          UnitType.infantry,
          UnitType.archer,
          UnitType.cavalry,
        ]),
        isNull,
      );
    });

    test('an empty field stands out as nothing', () {
      expect(standOutType(<UnitType>[]), isNull);
    });

    test('Onagers are neither a threat nor a reason to call it balanced', () {
      expect(
        standOutType(<UnitType>[
          ...List<UnitType>.filled(6, UnitType.onager),
          UnitType.infantry,
          UnitType.infantry,
        ]),
        UnitType.infantry,
      );
      expect(standOutType(List<UnitType>.filled(6, UnitType.onager)), isNull);
    });

    test('the lead needed is the config value', () {
      expect(counterPickLead, 2);
    });
  });

  group('6b. who the reserve sends next', () {
    test('the enemy answers a lopsided army with its counter', () {
      final reserve = <ReserveUnit>[
        ...waiting(UnitType.onager, 1),
        ...waiting(UnitType.archer, 1),
        ...waiting(UnitType.cavalry, 1),
      ];

      final chosen = pickNextReserve(
        waiting: reserve,
        enemyOnField: <UnitType>[
          UnitType.infantry,
          UnitType.infantry,
          UnitType.infantry,
          UnitType.cavalry,
        ],
        pickCounters: true,
        random: Random(1),
      );

      expect(chosen!.type, UnitType.archer);
    });

    test('a balanced army gets a random pick instead', () {
      final reserve = <ReserveUnit>[...waiting(UnitType.archer, 1)];

      final chosen = pickNextReserve(
        waiting: reserve,
        enemyOnField: <UnitType>[
          UnitType.infantry,
          UnitType.archer,
          UnitType.cavalry,
        ],
        pickCounters: true,
        random: Random(1),
      );

      expect(chosen!.type, UnitType.archer);
      expect(
        standOutType(<UnitType>[
          UnitType.infantry,
          UnitType.archer,
          UnitType.cavalry,
        ]),
        isNull,
      );
    });

    test('nothing useful in the reserve falls back to random too', () {
      final reserve = <ReserveUnit>[...waiting(UnitType.onager, 2)];

      final chosen = pickNextReserve(
        waiting: reserve,
        enemyOnField: <UnitType>[
          UnitType.infantry,
          UnitType.infantry,
          UnitType.infantry,
        ],
        pickCounters: true,
        random: Random(1),
      );

      expect(chosen!.type, UnitType.onager);
    });

    test('an empty reserve sends nobody', () {
      expect(
        pickNextReserve(
          waiting: <ReserveUnit>[],
          enemyOnField: <UnitType>[UnitType.infantry],
          pickCounters: true,
          random: Random(1),
        ),
        isNull,
      );
    });

    test('the player never counter-picks, however lopsided the enemy', () {
      final seen = <UnitType>{};
      for (var seed = 0; seed < 40; seed++) {
        final chosen = pickNextReserve(
          waiting: <ReserveUnit>[
            ...waiting(UnitType.onager, 1),
            ...waiting(UnitType.archer, 1),
          ],
          enemyOnField: <UnitType>[
            UnitType.infantry,
            UnitType.infantry,
            UnitType.infantry,
          ],
          pickCounters: false,
          random: Random(seed),
        );
        seen.add(chosen!.type);
      }

      expect(seen, <UnitType>{UnitType.onager, UnitType.archer});
    });

    test('a counter-picker in the same spot always takes the Archer', () {
      for (var seed = 0; seed < 20; seed++) {
        final chosen = pickNextReserve(
          waiting: <ReserveUnit>[
            ...waiting(UnitType.onager, 1),
            ...waiting(UnitType.archer, 1),
          ],
          enemyOnField: <UnitType>[
            UnitType.infantry,
            UnitType.infantry,
            UnitType.infantry,
          ],
          pickCounters: true,
          random: Random(seed),
        );
        expect(chosen!.type, UnitType.archer, reason: 'seed $seed');
      }
    });

    test('in a battle, the player picks at random and the enemy counters', () {
      final playerSet = battleToWhittleDown(
        count: 2,
        reserve: <ReserveUnit>[
          ...waiting(UnitType.onager, 1),
          ...waiting(UnitType.archer, 1),
        ],
        random: Random(3),
      );
      playerSet.victims[0].health = 0;
      playerSet.victims[1].health = 0;
      playerSet.battle.tick(0.25);
      expect(playerSet.battle.reserveCountOf(BattleRole.offense), 0);

      for (var seed = 0; seed < 10; seed++) {
        final attackers = <BattleUnit>[
          for (var i = 0; i < 4; i++)
            soldier(UnitType.infantry, Offset(100 + i * 40, 100)),
        ];
        final defenders = <BattleUnit>[
          for (var i = 0; i < 2; i++)
            soldier(
              UnitType.infantry,
              Offset(600, 240 + i * 30),
              side: BattleRole.defense,
            ),
        ];
        final battle = battleWith(
          <BattleUnit>[...attackers, ...defenders],
          reserves: <BattleRole, List<ReserveUnit>>{
            BattleRole.defense: <ReserveUnit>[
              ...waiting(UnitType.onager, 8),
              ...waiting(UnitType.archer, 1),
            ],
          },
          random: Random(seed),
        );

        defenders[0].health = 0;
        defenders[1].health = 0;
        battle.tick(0.25);

        final arrived = battle.units
            .where((unit) => unit.side == BattleRole.defense)
            .map((unit) => unit.type)
            .toList();
        expect(
          arrived,
          contains(UnitType.archer),
          reason: 'the Archer answers an Infantry-heavy attack, seed $seed',
        );
      }
    });
  });
}
