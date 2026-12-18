import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/battle_game.dart';
import 'package:nha_hau_le/game/deployment_game.dart';
import 'package:nha_hau_le/game/battle_unit_token.dart';
import 'package:nha_hau_le/game/field_camera.dart';
import 'package:nha_hau_le/game/unit_token.dart';

import 'test_helpers.dart';

const Offset openGround = Offset(200, 150);

const CastlePart westWallPart = CastlePart.wall(ring: 0, side: CastleSide.west);

BattleUnit soldier(
  UnitType type,
  Offset at, {
  BattleRole side = BattleRole.offense,
  int ladders = 0,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  laddersCarried: ladders,
  isFixedInPlace: type == UnitType.ladder,
);

BattleState battleWith(List<BattleUnit> units) => BattleState(
  units: units,
  startingSeconds: 600,
  playerSide: BattleRole.offense,
  random: const FixedRandom(doubleValue: 1),
);

int laddersOnTheGround(BattleState battle) =>
    battle.units.where((unit) => unit.type == UnitType.ladder).length;

int laddersCarried(BattleState battle) =>
    battle.units.fold<int>(0, (total, unit) => total + unit.laddersCarried);

List<BattleUnitToken> ladderTokens(BattleGame game) => game.world.children
    .whereType<BattleUnitToken>()
    .where((token) => token.unit.type == UnitType.ladder)
    .toList();

Future<BattleGame> pumpBattleGame(
  WidgetTester tester,
  BattleState battle,
) async {
  await useLandscapeScreen(tester);
  final game = BattleGame(
    battle: battle,
    fieldCamera: FieldCamera.forTheField(),
  );
  await tester.pumpWidget(
    MaterialApp(home: GameWidget<BattleGame>(game: game)),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return game;
}

void main() {
  group('the rules: a picked-up Ladder is off the field', () {
    test('there is exactly one Ladder after a drop and a pick up', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);

      battle.useLadderAction(infantry);
      expect(laddersOnTheGround(battle), 1);
      expect(laddersCarried(battle), 0);

      battle.useLadderAction(infantry);
      expect(laddersOnTheGround(battle), 0, reason: 'none left lying');
      expect(laddersCarried(battle), 1);
    });

    test('and it cannot be offered to anybody else once it is carried', () {
      final carrier = soldier(UnitType.infantry, openGround, ladders: 1);
      final other = soldier(UnitType.archer, openGround + const Offset(10, 0));
      final battle = battleWith(<BattleUnit>[carrier, other]);

      battle.useLadderAction(carrier);
      expect(battle.ladderWithinReachOf(other), isNotNull);

      battle.useLadderAction(carrier);
      expect(
        battle.ladderWithinReachOf(other),
        isNull,
        reason: 'it is not on the ground to be taken',
      );
      expect(battle.ladderActionFor(other), LadderAction.none);
    });

    test('ten drop-and-pick-up cycles leave one Ladder, never two', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);

      for (var cycle = 0; cycle < 10; cycle++) {
        expect(battle.useLadderAction(infantry), isTrue, reason: 'drop $cycle');
        expect(laddersOnTheGround(battle), 1, reason: 'dropped $cycle');
        expect(laddersCarried(battle), 0, reason: 'dropped $cycle');

        expect(battle.useLadderAction(infantry), isTrue, reason: 'take $cycle');
        expect(laddersOnTheGround(battle), 0, reason: 'taken $cycle');
        expect(laddersCarried(battle), 1, reason: 'taken $cycle');
      }
      expect(laddersOnTheGround(battle) + laddersCarried(battle), 1);
    });

    test('passing one from hand to hand, over and over, keeps it one', () {
      final one = soldier(UnitType.infantry, openGround, ladders: 1);
      final two = soldier(UnitType.archer, openGround + const Offset(14, 0));
      final battle = battleWith(<BattleUnit>[one, two]);

      for (var cycle = 0; cycle < 6; cycle++) {
        final from = cycle.isEven ? one : two;
        final to = cycle.isEven ? two : one;
        battle.useLadderAction(from);
        expect(battle.useLadderAction(to), isTrue);
        expect(laddersOnTheGround(battle), 0, reason: 'cycle $cycle');
        expect(laddersCarried(battle), 1, reason: 'cycle $cycle');
        expect(to.laddersCarried, 1);
        expect(from.laddersCarried, 0);
      }
    });

    test('a Ladder taken off the field leaves nothing pointing at it', () {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);
      battle.useLadderAction(infantry);
      final ladder = battle.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );

      battle.useLadderAction(infantry);

      expect(battle.isOnTheField(ladder), isFalse);
      expect(battle.unitById(ladder.id), isNull);
      expect(battle.selectedUnit, isNull);
      for (final unit in battle.units) {
        expect(unit.attackTargetId, isNot(ladder.id));
        expect(unit.orderedUnitId, isNot(ladder.id));
      }
    });

    test(
      'a carrier that dies takes its Ladder with it: no phantom is left',
      () {
        final carrier = soldier(UnitType.infantry, openGround, ladders: 1);
        final other = soldier(UnitType.archer, const Offset(600, 300));
        final battle = battleWith(<BattleUnit>[carrier, other]);

        carrier.takeAttackDamage(fullHealth * 2);
        battle.tick(0.1);
        expect(carrier.isAlive, isFalse, reason: 'it was killed');

        expect(battle.isOnTheField(carrier), isFalse);
        expect(laddersOnTheGround(battle), 0, reason: 'no Ladder appears');
        expect(laddersCarried(battle), 0, reason: 'and none is carried');
      },
    );

    test('a Ladder dropped and then left behind when its carrier dies stays '
        'exactly one', () {
      final carrier = soldier(UnitType.infantry, openGround, ladders: 1);
      final other = soldier(
        UnitType.cavalry,
        const Offset(600, 300),
        side: BattleRole.defense,
      );
      final battle = battleWith(<BattleUnit>[carrier, other]);
      battle.useLadderAction(carrier);
      expect(laddersOnTheGround(battle), 1);

      carrier.takeAttackDamage(fullHealth * 2);
      battle.tick(0.1);
      expect(carrier.isAlive, isFalse);
      expect(battle.isOnTheField(carrier), isFalse);

      expect(laddersOnTheGround(battle), 1);
      expect(laddersCarried(battle), 0);
    });
  });

  group('the drawing: the token goes with it', () {
    testWidgets('one Ladder token while it lies there, none once it is '
        'carried', (tester) async {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);
      final game = await pumpBattleGame(tester, battle);

      battle.useLadderAction(infantry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(ladderTokens(game), hasLength(1), reason: 'drawn on the ground');

      battle.useLadderAction(infantry);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        ladderTokens(game),
        isEmpty,
        reason: 'the ground Ladder is no longer drawn',
      );
      expect(infantry.laddersCarried, 1, reason: 'the carrier has it');
    });

    testWidgets('and five cycles never leave a second one drawn', (
      tester,
    ) async {
      final infantry = soldier(UnitType.infantry, openGround, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);
      final game = await pumpBattleGame(tester, battle);

      for (var cycle = 0; cycle < 5; cycle++) {
        battle.useLadderAction(infantry);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(ladderTokens(game), hasLength(1), reason: 'down $cycle');

        battle.useLadderAction(infantry);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(ladderTokens(game), isEmpty, reason: 'up $cycle');
      }
    });

    testWidgets('a raised Ladder is NOT removed: it is part of the wall now', (
      tester,
    ) async {
      final atTheWall = Offset(
        frontWallStone.left - BattleField.unitRadius / 2,
        frontWallSpot.dy,
      );
      final infantry = soldier(UnitType.infantry, atTheWall, ladders: 1);
      final battle = battleWith(<BattleUnit>[infantry]);
      final game = await pumpBattleGame(tester, battle);

      battle.orderRaiseLadder(infantry, westWallPart);
      for (var i = 0; i < 16; i++) {
        battle.tick(0.25);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final raised = battle.units.where(
        (unit) => unit.type == UnitType.ladder && unit.isRaisedLadder,
      );
      expect(raised, hasLength(1), reason: 'it went up');
      expect(ladderTokens(game), hasLength(1), reason: 'and it is drawn');
    });
  });

  group('deployment: a Ladder is never on the ground at all', () {
    test('it is only ever carried or in the tray', () {
      final side = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 1, UnitType.ladder: 1},
        role: BattleRole.offense,
      );
      final ladder = side.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      final carrier = side.units.firstWhere(
        (unit) => unit.type == UnitType.infantry,
      );

      side.sendToReserve(ladder);
      expect(side.isCarryingLadder(carrier), isFalse);

      expect(side.place(ladder, const Offset(120, 150)), isFalse);
      expect(ladder.position, isNull);
      expect(ladder.isDeployed, isFalse);

      expect(side.attachLadder(ladder, carrier), isTrue);
      expect(side.isCarryingLadder(carrier), isTrue);
      expect(side.laddersCarriedBy(carrier), hasLength(1));
    });

    test('ten hand-overs leave one Ladder with one carrier', () {
      final side = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1},
        role: BattleRole.offense,
      );
      final ladder = side.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      final carriers = side.units
          .where((unit) => unit.type == UnitType.infantry)
          .toList();

      for (var cycle = 0; cycle < 10; cycle++) {
        final to = carriers[cycle % 2];
        final other = carriers[(cycle + 1) % 2];
        side.sendToReserve(ladder);
        expect(side.isCarryingLadder(to), isFalse, reason: 'cycle $cycle');
        expect(side.attachLadder(ladder, to), isTrue);

        expect(
          side.units.where((unit) => unit.type == UnitType.ladder),
          hasLength(1),
          reason: 'still one Ladder, cycle $cycle',
        );
        expect(side.laddersCarriedBy(to), hasLength(1));
        expect(side.laddersCarriedBy(other), isEmpty);
      }
    });

    testWidgets('and no Ladder is ever given a token of its own', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final side = DeploymentState(
        roster: <UnitType, int>{UnitType.infantry: 1, UnitType.ladder: 1},
        role: BattleRole.offense,
      );
      final ladder = side.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      final carrier = side.units.firstWhere(
        (unit) => unit.type == UnitType.infantry,
      );
      side.place(carrier, const Offset(150, 150));
      side.attachLadder(ladder, carrier);

      final game = DeploymentGame(
        player: side,
        enemy: DeploymentState(
          roster: const <UnitType, int>{},
          role: BattleRole.defense,
        ),
        fieldCamera: FieldCamera.forTheField(),
      );
      await tester.pumpWidget(
        MaterialApp(home: GameWidget<DeploymentGame>(game: game)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final tokens = game.world.children.whereType<UnitToken>().toList();
      expect(
        tokens.where((token) => token.unit.type == UnitType.ladder),
        isEmpty,
        reason: 'a Ladder shows on its carrier, never on its own',
      );
      final carrierToken = tokens.firstWhere(
        (token) => token.unit.type == UnitType.infantry,
      );
      expect(carrierToken.isCarryingLadder, isTrue);

      side.sendToReserve(ladder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        game.world.children.whereType<UnitToken>().where(
          (token) => token.unit.type == UnitType.ladder,
        ),
        isEmpty,
      );
    });
  });
}
