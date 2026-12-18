import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/battle_reserve.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/field_unit.dart';

import 'test_helpers.dart';

const Offset openGround = Offset(200, 150);

Offset insideTheBase() => BattleField.defenderCastle.courtyard.center;

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
  double? health,
  int ladders = 0,
  bool raisedLadder = false,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  health: health,
  laddersCarried: ladders,
  isFixedInPlace: type == UnitType.ladder,
  isRaisedLadder: raisedLadder,
);

BattleState battleWith(
  List<BattleUnit> units, {
  BattleRole playerSide = BattleRole.offense,
  int seconds = 600,
  Map<BattleRole, List<ReserveUnit>>? reserves,
  Random? random,
}) => BattleState(
  units: units,
  startingSeconds: seconds,
  playerSide: playerSide,
  campaign: campaignWithoutReactionDelay,
  random: random ?? const FixedRandom(doubleValue: 1),
  reserves: reserves,
);

List<ReserveUnit> waiting(UnitType type, int count) => <ReserveUnit>[
  for (var i = 0; i < count; i++)
    ReserveUnit(id: nextFieldUnitId(), type: type),
];

void runFor(BattleState battle, double seconds) {
  for (var i = 0; i < (seconds / 0.25).round(); i++) {
    battle.tick(0.25);
  }
}

void main() {
  group('1. the attacker wins by destroying every defender', () {
    test('the last defender falling ends it', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final defender = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      expect(battle.outcome, BattleOutcome.undecided);
      expect(battle.isOver, isFalse);

      battle.tick(1);

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.endReason, BattleEndReason.armyDestroyed);
      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isTrue);
    });

    test('reserves still waiting keep the defender alive', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final defender = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final battle = battleWith(
        <BattleUnit>[attacker, defender],
        reserves: <BattleRole, List<ReserveUnit>>{
          BattleRole.defense: waiting(UnitType.infantry, 1),
        },
      );

      battle.tick(1);

      expect(battle.troopsOn(BattleRole.defense), 0);
      expect(battle.reserveCountOf(BattleRole.defense), 1);
      expect(battle.isWipedOut(BattleRole.defense), isFalse);
      expect(battle.outcome, BattleOutcome.undecided);
    });

    test('once the reserve has come on and fallen too, it is over', () {
      final attacker = soldier(UnitType.cavalry, insideTheBase());
      final defenders = <BattleUnit>[
        for (var i = 0; i < 2; i++)
          soldier(
            UnitType.archer,
            insideTheBase() + Offset(18 + i * 4, 0),
            side: BattleRole.defense,
            health: 5,
          ),
      ];
      final battle = battleWith(
        <BattleUnit>[attacker, ...defenders],
        reserves: <BattleRole, List<ReserveUnit>>{
          BattleRole.defense: waiting(UnitType.archer, 2),
        },
      );

      battle.tick(1);
      battle.tick(1);
      expect(battle.reserveCountOf(BattleRole.defense), 0);
      expect(battle.troopsOn(BattleRole.defense), 2);
      expect(battle.outcome, BattleOutcome.undecided);

      for (final arrival in battle.units.where(
        (unit) => unit.side == BattleRole.defense,
      )) {
        arrival.position = attacker.position + const Offset(18, 0);
        arrival.health = 5;
      }
      runFor(battle, 3);

      expect(battle.isWipedOut(BattleRole.defense), isTrue);
      expect(battle.outcome, BattleOutcome.attackerWon);
    });

    test('the defender wins by destroying every attacker', () {
      final attacker = soldier(UnitType.archer, openGround, health: 5);
      final defender = soldier(
        UnitType.cavalry,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      battle.tick(1);

      expect(battle.outcome, BattleOutcome.defenderWon);
      expect(battle.endReason, BattleEndReason.armyDestroyed);
      expect(battle.playerWon, isFalse, reason: 'the player was attacking');
    });

    test('a side that never had troops is never wiped out', () {
      final lonely = soldier(UnitType.infantry, openGround);
      final battle = battleWith(<BattleUnit>[lonely]);

      runFor(battle, 5);

      expect(battle.isWipedOut(BattleRole.defense), isFalse);
      expect(battle.outcome, BattleOutcome.undecided);
    });

    test('a Ladder is not a troop: it keeps nobody alive', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final defender = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final theirLadder = soldier(
        UnitType.ladder,
        openGround + const Offset(60, 0),
        side: BattleRole.defense,
        raisedLadder: true,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender, theirLadder]);

      battle.tick(1);

      expect(battle.units, contains(theirLadder));
      expect(battle.outcome, BattleOutcome.attackerWon);
    });
  });

  group('2 and 3. the attacker wins by holding the base', () {
    test('the player needs 45 seconds of it', () {
      final attacker = soldier(UnitType.infantry, insideTheBase());
      final defender = soldier(
        UnitType.archer,
        openGround,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      expect(battle.captureSeconds, 45);
      expect(playerCaptureSeconds, 45);

      runFor(battle, 44);
      expect(battle.outcome, BattleOutcome.undecided);
      expect(battle.secondsHoldingBase, closeTo(44, 0.0001));
      expect(battle.captureProgress, closeTo(44 / 45, 0.0001));

      runFor(battle, 1);

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.endReason, BattleEndReason.baseCaptured);
      expect(battle.playerWon, isTrue);
    });

    test('the enemy needs 50 seconds of it', () {
      final attacker = soldier(UnitType.infantry, insideTheBase());
      final defender = soldier(
        UnitType.archer,
        openGround,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[
        attacker,
        defender,
      ], playerSide: BattleRole.defense);

      expect(battle.captureSeconds, 50);
      expect(enemyCaptureSeconds, 50);

      runFor(battle, 49);
      expect(battle.outcome, BattleOutcome.undecided);

      runFor(battle, 1);

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.playerWon, isFalse, reason: 'the player was defending');
    });

    test('the count resets the moment nobody is in there', () {
      final attacker = soldier(UnitType.infantry, insideTheBase());
      final defender = soldier(
        UnitType.archer,
        openGround,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      runFor(battle, 30);
      expect(battle.secondsHoldingBase, closeTo(30, 0.0001));

      attacker.position = openGround;
      battle.tick(0.25);
      expect(battle.secondsHoldingBase, 0);
      expect(battle.captureProgress, 0);

      attacker.position = insideTheBase();
      runFor(battle, 30);
      expect(battle.outcome, BattleOutcome.undecided);
      expect(battle.secondsHoldingBase, closeTo(30, 0.0001));

      runFor(battle, 15);
      expect(battle.outcome, BattleOutcome.attackerWon);
    });

    test('the base is the inner yard, not the whole castle', () {
      final castle = BattleField.defenderCastle;
      final battle = battleWith(<BattleUnit>[
        soldier(UnitType.infantry, openGround),
      ]);

      expect(battle.baseArea, castle.courtyard);
      expect(battle.baseArea.width, lessThan(castle.footprint.width));
      expect(battle.baseArea.height, lessThan(castle.footprint.height));
      expect(castle.footprint.contains(battle.baseArea.topLeft), isTrue);
    });

    test('being inside the outer walls is not enough', () {
      final castle = BattleField.defenderCastle;
      final yard = castle.courtyard;
      final onTheWall = Offset(yard.left - 7, yard.center.dy);
      expect(rectHoldsPoint(castle.footprint, onTheWall), isTrue);
      expect(rectHoldsPoint(yard, onTheWall), isFalse);

      final attacker = soldier(UnitType.infantry, onTheWall);
      final defender = soldier(
        UnitType.archer,
        openGround,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      runFor(battle, 60);

      expect(battle.secondsHoldingBase, 0);
      expect(battle.outcome, BattleOutcome.undecided);
    });

    test('a Ladder left in the yard captures nothing', () {
      final ladder = soldier(UnitType.ladder, insideTheBase());
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.archer,
        BattleField.defenderCastle.courtyard.topLeft,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[ladder, attacker, defender]);

      runFor(battle, 60);

      expect(battle.secondsHoldingBase, 0);
      expect(battle.outcome, BattleOutcome.undecided);
    });

    test('only the attacker can capture: a defender at home does not', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.archer,
        insideTheBase(),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender]);

      runFor(battle, 60);

      expect(battle.secondsHoldingBase, 0);
    });
  });

  group('4. the defender wins when the clock runs out', () {
    test('time up with the base still held', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.archer,
        insideTheBase(),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender], seconds: 10);

      runFor(battle, 9);
      expect(battle.outcome, BattleOutcome.undecided);

      runFor(battle, 1);

      expect(battle.isTimeUp, isTrue);
      expect(battle.outcome, BattleOutcome.defenderWon);
      expect(battle.endReason, BattleEndReason.timeRanOut);
      expect(battle.playerWon, isFalse);
    });

    test('and it is a victory for a defending player', () {
      final attacker = soldier(UnitType.infantry, openGround);
      final defender = soldier(
        UnitType.archer,
        insideTheBase(),
        side: BattleRole.defense,
      );
      final battle = battleWith(
        <BattleUnit>[attacker, defender],
        playerSide: BattleRole.defense,
        seconds: 5,
      );

      runFor(battle, 5);

      expect(battle.outcome, BattleOutcome.defenderWon);
      expect(battle.playerWon, isTrue);
    });

    test('a capture finished on the last tick still beats the clock', () {
      final attacker = soldier(UnitType.infantry, insideTheBase());
      final defender = soldier(
        UnitType.archer,
        openGround,
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[attacker, defender], seconds: 45);

      runFor(battle, 45);

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.endReason, BattleEndReason.baseCaptured);
    });
  });

  group('7. everything stops once it is decided', () {
    test('no movement, no fighting, no clock', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final doomed = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[attacker, doomed]);
      battle.orderMove(attacker, const Offset(600, 150));

      battle.tick(1);
      expect(battle.isOver, isTrue);
      final stoppedAt = attacker.position;
      final clock = battle.clockSeconds;

      runFor(battle, 20);

      expect(attacker.position, stoppedAt);
      expect(battle.clockSeconds, clock);
      expect(battle.secondsLeft, battle.secondsLeft);
    });

    test('no orders are taken either', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final doomed = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[attacker, doomed]);
      battle.tick(1);

      expect(battle.select(attacker), isFalse);
      expect(battle.orderMove(attacker, const Offset(600, 150)), isFalse);
      expect(battle.stopUnit(attacker), isFalse);
      battle.pause();
      expect(
        battle.isPaused,
        isFalse,
        reason: 'cannot pause a finished battle',
      );
    });

    test('the outcome never changes once it is set', () {
      final attacker = soldier(UnitType.cavalry, openGround);
      final doomed = soldier(
        UnitType.archer,
        openGround + const Offset(20, 0),
        side: BattleRole.defense,
        health: 5,
      );
      final battle = battleWith(<BattleUnit>[attacker, doomed], seconds: 2);
      battle.tick(1);
      expect(battle.outcome, BattleOutcome.attackerWon);

      runFor(battle, 10);

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.endReason, BattleEndReason.armyDestroyed);
    });

    test('the outcome reads the right way round for each side', () {
      expect(BattleOutcome.undecided.isDecided, isFalse);
      expect(BattleOutcome.undecided.winner, isNull);
      expect(BattleOutcome.attackerWon.winner, BattleRole.offense);
      expect(BattleOutcome.defenderWon.winner, BattleRole.defense);
      expect(BattleOutcome.attackerWon.isWonBy(BattleRole.offense), isTrue);
      expect(BattleOutcome.attackerWon.isWonBy(BattleRole.defense), isFalse);
    });
  });
}
