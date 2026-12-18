import 'dart:math';

import 'package:flame/components.dart' show Vector2;
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/widgets/battle_function_buttons.dart';
import 'package:nha_hau_le/widgets/battle_unit_tray.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/battle_game.dart';
import 'package:nha_hau_le/game/battle_unit_token.dart';
import 'package:nha_hau_le/game/combat_effects.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/field_backdrop.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/screens/victory_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/field_minimap.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/unit_tray.dart';
import 'package:nha_hau_le/widgets/pause_button.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

BattleUnit playerUnit(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
);

BattleUnit enemyUnit(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
);

const Random neverMisses = FixedRandom(doubleValue: 1);

Future<BattleState> pumpBattle(
  WidgetTester tester,
  List<BattleUnit> units, {
  int seconds = 300,
  Random random = neverMisses,
}) async {
  await useLandscapeScreen(tester);
  final battle = BattleState(
    units: units,
    startingSeconds: seconds,
    playerSide: BattleRole.offense,
    campaign: campaignWithoutReactionDelay,
    random: random,
  );
  await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
  await tester.pump();
  await tester.pump();
  return battle;
}

BattleGame gameOf(WidgetTester tester) => tester
    .widget<GameWidget<BattleGame>>(find.byType(GameWidget<BattleGame>))
    .game!;

List<BattleUnitToken> tokensOf(WidgetTester tester) =>
    gameOf(tester).world.children.whereType<BattleUnitToken>().toList();

BattleUnitToken tokenOf(WidgetTester tester, BattleUnit unit) =>
    tokensOf(tester).firstWhere((token) => token.unit.id == unit.id);

Offset screenPointOf(WidgetTester tester, Offset onField) {
  final onCanvas = gameOf(
    tester,
  ).camera.localToGlobal(Vector2(onField.dx, onField.dy));
  return Offset(onCanvas.x, onCanvas.y);
}

Future<void> tapAt(WidgetTester tester, Offset screenPoint) async {
  await tester.tapAt(screenPoint);
  await tester.pump();
}

Future<void> tapUnit(WidgetTester tester, BattleUnit unit) async {
  final token = tokenOf(tester, unit);
  await tapAt(
    tester,
    screenPointOf(tester, Offset(token.position.x, token.position.y)),
  );
}

Future<void> order(WidgetTester tester, BattleUnit unit, Offset spot) async {
  await tapUnit(tester, unit);
  await tapAt(tester, screenPointOf(tester, spot));
}

List<MinimapDot> dotsOf(WidgetTester tester) =>
    tester.widget<FieldMinimap>(find.byType(FieldMinimap)).dots;

double barFractionOf(WidgetTester tester, BattleUnit unit) =>
    tokenOf(tester, unit).unit.health / fullHealth;

Future<void> press(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pump();
}

Future<void> wait(WidgetTester tester, int seconds) async {
  for (var i = 0; i < seconds; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> settleTokens(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 16));
}

void expectNear(Offset? actual, Offset expected, {String? reason}) {
  expect(actual, isNotNull, reason: reason);
  expect(actual!.dx, closeTo(expected.dx, 0.001), reason: reason);
  expect(actual.dy, closeTo(expected.dy, 0.001), reason: reason);
}

ButtonStyleButton pauseButtonOf(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(
      find.descendant(
        of: find.byType(PauseButton),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );

String get holdingTheBaseFragment =>
    GameStrings.youAreHoldingTheBase.text.split('{0}').first;

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('1. the battle opens on the deployed army', () {
    testWidgets('every unit starts exactly where it stood at deployment', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final army = <UnitType, int>{
        UnitType.infantry: 3,
        UnitType.archer: 2,
        UnitType.cavalry: 1,
        UnitType.onager: 1,
        UnitType.ladder: 1,
      };
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(army);
      final player = DeploymentState(roster: army, role: BattleRole.offense);
      final enemy = DeploymentState(
        roster: placeholderEnemyRoster,
        role: BattleRole.defense,
      );
      player.place(player.deployed.first, const Offset(120, 90));

      final deployedAt = <int, Offset>{
        for (final unit in [...player.deployed, ...enemy.deployed])
          if (unit.type != UnitType.ladder) unit.id: unit.position!,
      };

      await tester.pumpWidget(
        MaterialApp(
          home: DeploymentScreen(
            gameState: gameState,
            playerState: player,
            enemyState: enemy,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BattleScreen), findsOneWidget);
      final tokens = tokensOf(tester);
      expect(tokens, hasLength(deployedAt.length), reason: 'nobody missing');
      for (final token in tokens) {
        final spot = deployedAt[token.unit.id]!;
        expect(token.unit.position, spot, reason: '${token.unit}');
        expect(token.position.x, closeTo(spot.dx, 0.001));
        expect(token.position.y, closeTo(spot.dy, 0.001));
      }
      expect(deployedAt.values, contains(const Offset(120, 90)));
      expect(
        tokens.where((token) => token.unit.laddersCarried > 0),
        hasLength(1),
      );
    });

    testWidgets('the same field and castle are drawn', (tester) async {
      await pumpBattle(tester, [
        playerUnit(UnitType.infantry, const Offset(100, 150)),
      ]);

      expect(
        gameOf(tester).world.children.whereType<FieldBackdrop>(),
        hasLength(1),
      );
    });

    testWidgets('units with no order stay where they were deployed', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final archer = enemyUnit(UnitType.archer, const Offset(560, 120));
      await pumpBattle(tester, [infantry, archer]);

      await wait(tester, 30);

      expect(infantry.position, const Offset(100, 150));
      expect(archer.position, const Offset(560, 120));
      expect(tokenOf(tester, infantry).position, Vector2(100, 150));
    });
  });

  group('2. the clock counts down from 5:00', () {
    testWidgets('Start Battle starts the 5:00 countdown at once', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 2});
      await tester.pumpWidget(
        MaterialApp(home: DeploymentScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.text('5:00'),
        findsOneWidget,
        reason: 'frozen while deploying',
      );

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BattleScreen), findsOneWidget);
      expect(find.text('5:00'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('4:59'), findsOneWidget);
    });

    testWidgets('it counts down a second at a time, at full strength', (
      tester,
    ) async {
      await pumpBattle(tester, [
        playerUnit(UnitType.infantry, const Offset(100, 150)),
      ]);
      expect(find.text('5:00'), findsOneWidget);
      expect(tester.widget<Text>(find.text('5:00')).style!.color!.a, 1.0);

      await wait(tester, 1);
      expect(find.text('4:59'), findsOneWidget);

      await wait(tester, 9);
      expect(find.text('4:50'), findsOneWidget);

      await wait(tester, 50);
      expect(find.text('4:00'), findsOneWidget);
      expect(tester.widget<Text>(find.text('4:00')).style!.color!.a, 1.0);
    });
  });

  group('3. Pause freezes the clock and every unit', () {
    testWidgets('nothing moves and the clock stands still while paused', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final archer = playerUnit(UnitType.archer, const Offset(100, 250));
      final battle = await pumpBattle(tester, [infantry, archer]);
      await order(tester, infantry, const Offset(380, 150));
      await order(tester, archer, const Offset(380, 250));
      await wait(tester, 2);
      expect(find.text('4:58'), findsOneWidget);
      expectNear(infantry.position, const Offset(100 + unitSpeed * 2, 150));

      await press(tester, GameStrings.pause.text);

      expect(battle.isPaused, isTrue);
      expect(find.text(GameStrings.paused.text), findsOneWidget);
      expect(find.text(GameStrings.resume.text), findsOneWidget);
      final infantryAt = infantry.position;
      final archerAt = archer.position;

      await wait(tester, 10);

      expect(find.text('4:58'), findsOneWidget, reason: 'the clock froze');
      expect(infantry.position, infantryAt, reason: 'the Infantry froze');
      expect(archer.position, archerAt, reason: 'the Archer froze');
      expect(
        tokenOf(tester, infantry).position,
        Vector2(infantryAt.dx, infantryAt.dy),
        reason: 'and so did its token on screen',
      );
      expect(infantry.hasOrder, isTrue, reason: 'it still has its order');
    });
  });

  group('4. an order given while paused waits for Resume', () {
    testWidgets('the unit only sets off once the battle resumes', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final battle = await pumpBattle(tester, [infantry]);
      await press(tester, GameStrings.pause.text);

      await tapUnit(tester, infantry);
      expect(battle.selectedUnit, infantry, reason: 'units can be picked');
      expect(
        find.text(
          GameStrings.battleHelpPicked.fill(<Object?>[
            UnitType.infantry.displayName,
          ]),
        ),
        findsOneWidget,
      );
      await tapAt(tester, screenPointOf(tester, const Offset(300, 150)));
      expectNear(infantry.target, const Offset(300, 150), reason: 'remembered');

      await wait(tester, 5);
      expect(infantry.position, const Offset(100, 150), reason: 'not moved');
      expect(find.text('5:00'), findsOneWidget);

      await press(tester, GameStrings.resume.text);
      await wait(tester, 1);

      expectNear(infantry.position, const Offset(100 + unitSpeed, 150));
    });

    testWidgets('a new order while paused replaces the old one', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      await pumpBattle(tester, [infantry]);
      await press(tester, GameStrings.pause.text);

      await order(tester, infantry, const Offset(300, 150));
      await tapAt(tester, screenPointOf(tester, const Offset(100, 250)));
      await tester.pump(const Duration(milliseconds: 400));

      expectNear(infantry.target, const Offset(100, 250));
      expect(infantry.position, const Offset(100, 150));
    });

    testWidgets('enemy units cannot be picked, and never move', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(700, 120));
      final archer = enemyUnit(UnitType.archer, const Offset(900, 120));
      final battle = await pumpBattle(tester, [infantry, archer]);

      await tapUnit(tester, archer);
      expect(battle.selectedUnit, isNull, reason: 'not the player\'s unit');

      await order(tester, infantry, archer.position);
      await wait(tester, 30);

      expect(
        rectHoldsPoint(BattleField.defenderCastle.courtyard, infantry.position),
        isFalse,
        reason: 'the shut gate keeps it out',
      );
      expect(archer.position, const Offset(900, 120));
    });
  });

  group('5. Resume carries on the clock and every waiting order', () {
    testWidgets('the clock picks up where it froze and everyone sets off', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 100));
      final cavalry = playerUnit(UnitType.cavalry, const Offset(100, 200));
      final onager = playerUnit(UnitType.onager, const Offset(100, 280));
      await pumpBattle(tester, [infantry, cavalry, onager]);
      await wait(tester, 3);
      await press(tester, GameStrings.pause.text);
      expect(find.text('4:57'), findsOneWidget);

      await order(tester, infantry, const Offset(380, 100));
      await order(tester, cavalry, const Offset(380, 200));
      await order(tester, onager, const Offset(380, 280));
      await wait(tester, 20);
      expect(find.text('4:57'), findsOneWidget, reason: 'still frozen');

      await press(tester, GameStrings.resume.text);
      expect(find.text('4:57'), findsOneWidget, reason: 'not back to 5:00');
      expect(find.text(GameStrings.paused.text), findsNothing);

      await wait(tester, 1);
      expect(find.text('4:56'), findsOneWidget);
      expectNear(infantry.position, const Offset(100 + unitSpeed, 100));
      expectNear(cavalry.position, const Offset(100 + unitSpeed, 200));
      expectNear(onager.position, const Offset(100 + unitSpeed * 0.6, 280));
    });

    testWidgets('a unit that arrives stops there and waits', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      await pumpBattle(tester, [infantry]);
      await order(tester, infantry, const Offset(160, 150));

      await wait(tester, 10);

      expectNear(infantry.position, const Offset(160, 150));
      expect(infantry.hasOrder, isFalse, reason: 'waiting for a new order');
    });
  });

  group('6. an Onager walks at 0.6x the speed of everyone else', () {
    testWidgets('in the same time it covers 0.6 of the ground', (tester) async {
      final walkers = <BattleUnit>[
        playerUnit(UnitType.infantry, const Offset(40, 70)),
        playerUnit(UnitType.archer, const Offset(40, 130)),
        playerUnit(UnitType.cavalry, const Offset(40, 190)),
        playerUnit(UnitType.onager, const Offset(40, 250)),
      ];
      await pumpBattle(tester, walkers);
      for (final unit in walkers) {
        await order(tester, unit, Offset(380, unit.position.dy));
      }

      await wait(tester, 5);

      final onager = walkers.last;
      for (final unit in walkers.take(3)) {
        expect(
          unit.position.dx - 40,
          closeTo(unitSpeed * 5, 0.001),
          reason: unit.type.displayName,
        );
      }
      expect(onager.position.dx - 40, closeTo(unitSpeed * 0.6 * 5, 0.001));
      expect(
        (onager.position.dx - 40) / (walkers.first.position.dx - 40),
        closeTo(0.6, 0.0001),
      );
    });
  });

  group('7. units cannot leave the battlefield rectangle', () {
    testWidgets('an order aimed below the field only reaches its edge', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 200));
      final battle = await pumpBattle(tester, [infantry]);

      battle.orderMove(infantry, const Offset(100, 420));
      expect(infantry.target!.dy, BattleField.bottom);

      await wait(tester, 10);
      expectNear(infantry.position, Offset(100, BattleField.bottom));
    });

    testWidgets('a tap past the left edge only sends it to the edge', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 200));
      await pumpBattle(tester, [infantry]);

      await order(tester, infantry, const Offset(3, 200));
      await wait(tester, 10);

      expectNear(infantry.position, const Offset(BattleField.left, 200));
    });

    testWidgets('the castle wall stops the attacker from walking in', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(700, 170));
      await pumpBattle(tester, [infantry]);

      await order(tester, infantry, const Offset(1000, 170));
      await wait(tester, 20);

      expect(
        rectHoldsPoint(BattleField.defenderCastle.courtyard, infantry.position),
        isFalse,
        reason: 'the shut gate keeps it out',
      );
      expect(rectHoldsPoint(BattleField.whole, infantry.position), isTrue);
    });

    testWidgets('a long walk about never leaves the field', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(200, 150));
      await pumpBattle(tester, [infantry]);
      final field = BattleField.whole;
      const spots = <Offset>[
        Offset(-50, -50),
        Offset(300, 440),
        Offset(5, 330),
        Offset(390, 20),
      ];

      for (final spot in spots) {
        await order(tester, infantry, spot);
        for (var second = 0; second < 15; second++) {
          await wait(tester, 1);
          final at = infantry.position;
          expect(at.dx, inInclusiveRange(field.left, field.right));
          expect(at.dy, inInclusiveRange(field.top, field.bottom));
        }
      }
    });
  });

  group('8. Pause and Resume, as many times as you like', () {
    testWidgets('twenty pauses later the clock and the walk still add up', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(30, 150));
      final battle = await pumpBattle(tester, [infantry]);
      await order(tester, infantry, const Offset(530, 150));

      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
        await press(tester, GameStrings.pause.text);
        expect(battle.isPaused, isTrue);
        await wait(tester, 2);
        await press(tester, GameStrings.resume.text);
        expect(battle.isPaused, isFalse);
      }

      expect(find.text('4:50'), findsOneWidget);
      expectNear(infantry.position, const Offset(30 + unitSpeed * 10, 150));

      await wait(tester, 1);
      expect(find.text('4:49'), findsOneWidget);
      expectNear(infantry.position, const Offset(30 + unitSpeed * 11, 150));
    });
  });

  group('time running out', () {
    testWidgets('at 0:00 everything stops and the placeholder shows', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final battle = await pumpBattle(tester, [infantry], seconds: 5);
      await order(tester, infantry, const Offset(380, 150));

      await wait(tester, 4);
      expect(find.text('0:01'), findsOneWidget);
      expect(find.text(BattleResultPanel.defeatMessage), findsNothing);

      await wait(tester, 1);
      expect(find.text('0:00'), findsOneWidget);
      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);
      expect(battle.isOver, isTrue);
      final stoppedAt = infantry.position;
      expectNear(stoppedAt, const Offset(100 + unitSpeed * 5, 150));

      await wait(tester, 5);
      expect(infantry.position, stoppedAt, reason: 'nothing moves after');
      expect(find.text('0:00'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('0:00')).style!.color!.a,
        1.0,
        reason: 'the clock is still at full strength',
      );
      expect(pauseButtonOf(tester).enabled, isFalse);
    });

    testWidgets('the whole trip: base, deployment, battle, back to base', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 2});
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await pressLaunchAttackButton(tester, Icons.check);
      expect(find.byType(DeploymentScreen), findsOneWidget);

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(BattleScreen), findsOneWidget);

      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(minutes: 1));
      }
      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);

      await tester.tap(find.text(GameStrings.returnToBase.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BattleScreen), findsNothing);
      expect(find.byType(DeploymentScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });
  });

  group('the layout', () {
    testWidgets('it fits a small landscape phone without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 720);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final battle = BattleState(
        units: <BattleUnit>[infantry],
        startingSeconds: 3,
        playerSide: BattleRole.offense,
      );
      await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
      await tester.pump();
      await tester.pump();
      expect(find.text(GameStrings.pause.text), findsOneWidget);
      expect(find.text('0:03'), findsOneWidget);

      await press(tester, GameStrings.pause.text);
      await tapUnit(tester, infantry);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(GameStrings.paused.text), findsOneWidget);
      expect(
        find.text(
          GameStrings.battleHelpPicked.fill(<Object?>[
            UnitType.infantry.displayName,
          ]),
        ),
        findsOneWidget,
      );

      await press(tester, GameStrings.resume.text);
      await wait(tester, 3);
      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);
    });
  });

  group('combat on screen', () {
    testWidgets('a destroyed unit leaves the field and the minimap', (
      tester,
    ) async {
      final cavalry = playerUnit(UnitType.cavalry, const Offset(100, 150));
      final doomed = enemyUnit(UnitType.archer, const Offset(120, 150));
      doomed.health = 5;
      final spare = enemyUnit(UnitType.infantry, const Offset(640, 280));
      await pumpBattle(tester, [cavalry, doomed, spare]);

      expect(tokensOf(tester).length, 3);
      expect(dotsOf(tester).length, 3);

      await wait(tester, 1);
      await settleTokens(tester);

      expect(tokensOf(tester).length, 2);
      expect(
        tokensOf(tester).map((token) => token.unit.id),
        unorderedEquals(<int>[cavalry.id, spare.id]),
      );
      expect(dotsOf(tester).length, 2);
    });

    testWidgets('a unit left alone keeps its token and its dot', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final far = enemyUnit(UnitType.infantry, const Offset(600, 150));
      await pumpBattle(tester, [infantry, far]);

      await wait(tester, 3);

      expect(tokensOf(tester).length, 2);
      expect(dotsOf(tester).length, 2);
      expect(infantry.health, fullHealth);
      expect(far.health, fullHealth);
    });

    testWidgets('a hurt unit gets a health bar, a fresh one does not', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final enemy = enemyUnit(UnitType.infantry, const Offset(120, 150));
      await pumpBattle(tester, [infantry, enemy]);

      expect(barFractionOf(tester, infantry), 1);

      await wait(tester, 1);

      expect(barFractionOf(tester, infantry), lessThan(1));
      expect(barFractionOf(tester, infantry), greaterThan(0));
    });

    testWidgets('a Ladder that scales a wall gets a token of its own', (
      tester,
    ) async {
      final wall = BattleField.defenderCastle.outerRing.wallOn(CastleSide.west);
      final carrier = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.infantry,
        side: BattleRole.offense,
        position: Offset(
          wall.left - BattleField.unitRadius / 2,
          wall.center.dy,
        ),
        laddersCarried: 1,
      );
      final battle = await pumpBattle(tester, [carrier]);
      expect(tokensOf(tester).length, 1);

      expect(
        battle.orderRaiseLadder(
          carrier,
          const CastlePart.wall(ring: 0, side: CastleSide.west),
        ),
        isTrue,
      );
      await wait(tester, 3);
      await tester.pump(const Duration(milliseconds: 16));
      await settleTokens(tester);

      final ladder = tokensOf(
        tester,
      ).firstWhere((token) => token.unit.type == UnitType.ladder);
      expect(tokensOf(tester).length, 2);
      expect(ladder.position.x, closeTo(carrier.position.dx, 0.01));
      expect(ladder.position.y, closeTo(carrier.position.dy, 0.01));
      expect(dotsOf(tester).length, 2);
    });

    testWidgets('nothing is fought out while the battle is paused', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final enemy = enemyUnit(UnitType.archer, const Offset(120, 150));
      enemy.health = 5;
      await pumpBattle(tester, [infantry, enemy]);

      await press(tester, GameStrings.pause.text);
      await wait(tester, 10);

      expect(enemy.health, 5);
      expect(tokensOf(tester).length, 2);

      await press(tester, GameStrings.resume.text);
      await wait(tester, 1);
      await settleTokens(tester);

      expect(tokensOf(tester).length, 1);
    });
  });

  group('besieging the castle on screen', () {
    Offset onTheWestWall() {
      final stone = BattleField.defenderCastle.outerRing.wallOn(
        CastleSide.west,
      );
      return Offset(stone.center.dx, stone.top + 25);
    }

    testWidgets('tapping an Onager then a wall brings the wall down', (
      tester,
    ) async {
      const wall = CastlePart.wall(ring: 0, side: CastleSide.west);
      final stone = BattleField.defenderCastle.outerRing.wallOn(
        CastleSide.west,
      );
      final onager = playerUnit(
        UnitType.onager,
        Offset(stone.left - 175, stone.center.dy),
      );
      final battle = await pumpBattle(tester, [onager]);

      await tapUnit(tester, onager);
      expect(battle.selectedUnit, onager);

      await tapAt(tester, screenPointOf(tester, onTheWestWall()));
      expect(onager.attackTargetPart, wall);

      await wait(tester, 15);

      expect(battle.castleParts.isDestroyed(wall), isTrue);
      expect(onager.attackTargetPart, isNot(wall));
      expect(
        onager.attackTargetPart,
        const CastlePart.gate(ring: 0, side: CastleSide.west),
      );
    });

    testWidgets('tapping an Infantry then a wall only walks it there', (
      tester,
    ) async {
      const wall = CastlePart.wall(ring: 0, side: CastleSide.west);
      final infantry = playerUnit(UnitType.infantry, const Offset(300, 150));
      final battle = await pumpBattle(tester, [infantry]);

      await tapUnit(tester, infantry);
      await tapAt(tester, screenPointOf(tester, onTheWestWall()));

      expect(infantry.isAttackingCastle, isFalse);
      expect(infantry.hasOrder, isTrue);

      await wait(tester, 30);
      expect(battle.castleParts.hitsOn(wall), 0);
      expect(battle.castleParts.isIntact(wall), isTrue);
    });

    testWidgets('the castle on the field is drawn from its own damage', (
      tester,
    ) async {
      final onager = playerUnit(UnitType.onager, const Offset(300, 150));
      final battle = await pumpBattle(tester, [onager]);

      final backdrop = gameOf(
        tester,
      ).world.children.whereType<FieldBackdrop>().single;
      expect(backdrop.castleParts, same(battle.castleParts));
    });

    testWidgets('a Ladder carrier shows its progress while it raises one', (
      tester,
    ) async {
      final stone = BattleField.defenderCastle.outerRing.wallOn(
        CastleSide.west,
      );
      final carrier = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.infantry,
        side: BattleRole.offense,
        position: Offset(
          stone.left - BattleField.unitRadius / 2,
          stone.center.dy,
        ),
        laddersCarried: 1,
      );
      await pumpBattle(tester, [carrier]);

      await tapUnit(tester, carrier);
      await tapAt(tester, screenPointOf(tester, onTheWestWall()));
      expect(carrier.isScaling, isTrue);

      await wait(tester, 1);
      expect(carrier.scalingProgress, greaterThan(0));
      expect(carrier.scalingProgress, lessThan(1));

      await wait(tester, 2);
      await settleTokens(tester);
      expect(carrier.isScaling, isFalse);
      expect(
        tokensOf(tester).where((t) => t.unit.type == UnitType.ladder).length,
        1,
      );
    });
  });

  group('the battle HUD function buttons', () {
    LadderAction ladderButtonAction(WidgetTester tester) =>
        tester.widget<LadderActionIcon>(find.byType(LadderActionIcon)).action;

    double ladderButtonOpacity(WidgetTester tester) {
      final greyed = find.ancestor(
        of: find.byType(LadderActionIcon),
        matching: find.byType(Opacity),
      );
      return greyed.evaluate().isEmpty
          ? 1
          : tester.widget<Opacity>(greyed.first).opacity;
    }

    Future<void> tapButton(WidgetTester tester, String label) async {
      await tester.tap(find.text(label), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 60));
    }

    Future<void> settleTaps(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 60));
    }

    testWidgets('the cards show one per unit, like the deployment tray', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final archer = playerUnit(UnitType.archer, const Offset(140, 150));
      final theirs = enemyUnit(UnitType.cavalry, const Offset(900, 150));
      await pumpBattle(tester, [infantry, archer, theirs]);

      expect(find.byType(BattleUnitTray), findsOneWidget);
      expect(
        find.text(GameStrings.yourUnitsCount.fill(<Object?>[2])),
        findsOneWidget,
      );
      expect(find.byType(TrayCard), findsNWidgets(2));
      expect(find.text(UnitType.infantry.displayName), findsOneWidget);
      expect(find.text(UnitType.archer.displayName), findsOneWidget);
      expect(find.text(UnitType.cavalry.displayName), findsNothing);
    });

    testWidgets('the buttons are hidden until a unit is picked', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      await pumpBattle(tester, [infantry]);

      expect(find.byType(BattleFunctionButtons), findsNothing);

      await tapUnit(tester, infantry);
      expect(find.byType(BattleFunctionButtons), findsOneWidget);
      expect(find.text(GameStrings.stop.text), findsOneWidget);

      await tapUnit(tester, infantry);
      expect(find.byType(BattleFunctionButtons), findsNothing);
      await settleTaps(tester);
    });

    testWidgets('Stop halts the picked unit where it stands', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      await pumpBattle(tester, [infantry]);

      await order(tester, infantry, const Offset(600, 150));
      await wait(tester, 2);
      final stoppedAt = infantry.position;
      expect(stoppedAt.dx, greaterThan(100));

      await tapButton(tester, GameStrings.stop.text);
      expect(infantry.hasOrder, isFalse);

      await wait(tester, 5);
      expect(infantry.position, stoppedAt);
    });

    testWidgets('the Ladder button swaps between pick up and put down', (
      tester,
    ) async {
      final carrier = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.infantry,
        side: BattleRole.offense,
        position: const Offset(100, 150),
        laddersCarried: 1,
      );
      await pumpBattle(tester, [carrier]);
      await tapUnit(tester, carrier);

      expect(ladderButtonAction(tester), LadderAction.putDown);
      expect(find.text(GameStrings.putDownLadder.text), findsOneWidget);
      expect(ladderButtonOpacity(tester), 1);

      await tapButton(tester, GameStrings.putDownLadder.text);

      expect(carrier.laddersCarried, 0);
      expect(ladderButtonAction(tester), LadderAction.pickUp);
      expect(find.text(GameStrings.pickUpLadder.text), findsOneWidget);

      await tapButton(tester, GameStrings.pickUpLadder.text);
      expect(carrier.laddersCarried, 1);
      expect(ladderButtonAction(tester), LadderAction.putDown);
    });

    testWidgets('the Ladder button is greyed out for Cavalry', (tester) async {
      final cavalry = playerUnit(UnitType.cavalry, const Offset(100, 150));
      final battle = await pumpBattle(tester, [cavalry]);
      await tapUnit(tester, cavalry);

      expect(ladderButtonAction(tester), LadderAction.none);
      expect(ladderButtonOpacity(tester), 0.5);

      await tapButton(tester, GameStrings.pickUpLadder.text);

      expect(cavalry.laddersCarried, 0);
      expect(battle.units, hasLength(1));
    });

    testWidgets('and for an Onager', (tester) async {
      final onager = playerUnit(UnitType.onager, const Offset(100, 150));
      await pumpBattle(tester, [onager]);
      await tapUnit(tester, onager);

      expect(ladderButtonAction(tester), LadderAction.none);
      expect(ladderButtonOpacity(tester), 0.5);
      await settleTaps(tester);
    });

    testWidgets('and for an Infantry with no Ladder within reach', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final battle = await pumpBattle(tester, [infantry]);
      await tapUnit(tester, infantry);

      expect(ladderButtonAction(tester), LadderAction.none);
      expect(ladderButtonOpacity(tester), 0.5);

      await tapButton(tester, GameStrings.pickUpLadder.text);
      expect(infantry.laddersCarried, 0);

      battle.units.add(
        BattleUnit(
          id: nextFieldUnitId(),
          type: UnitType.ladder,
          side: BattleRole.offense,
          position: const Offset(100 + ladderPickUpReach + 2, 150),
          isFixedInPlace: true,
        ),
      );
      await tester.pump();
      expect(ladderButtonAction(tester), LadderAction.none);
    });

    testWidgets('a card is marked while its unit is picked', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      await pumpBattle(tester, [infantry]);

      expect(tester.widget<TrayCard>(find.byType(TrayCard)).accent, isNull);

      await tapUnit(tester, infantry);

      expect(
        tester.widget<TrayCard>(find.byType(TrayCard)).accent,
        BattleUnitTray.pickedColour,
      );
      await settleTaps(tester);
    });

    testWidgets('a card says how much health its unit has left', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final enemy = enemyUnit(UnitType.cavalry, const Offset(120, 150));
      await pumpBattle(tester, [infantry, enemy]);

      expect(find.text('100%'), findsOneWidget);

      await wait(tester, 1);

      expect(find.text('100%'), findsNothing);
      expect(find.textContaining('%'), findsOneWidget);
    });
  });

  group('the battle result panel', () {
    testWidgets('beating the last defender shows the victory screen', (
      tester,
    ) async {
      final cavalry = playerUnit(UnitType.cavalry, const Offset(100, 150));
      final doomed = enemyUnit(UnitType.archer, const Offset(120, 150));
      doomed.health = 5;
      final battle = await pumpBattle(tester, [cavalry, doomed]);

      expect(find.byType(VictoryScreen), findsNothing);

      await wait(tester, 1);

      expect(battle.outcome, BattleOutcome.attackerWon);
      await waitForVictoryScreen(tester);
      expect(find.byType(VictoryScreen), findsOneWidget);
      expect(find.text(victoryHeadline), findsOneWidget);
      expect(find.byType(BattleResultPanel), findsNothing);
      expect(find.text(BattleResultPanel.defeatMessage), findsNothing);
    });

    testWidgets('losing your last unit shows Defeat', (tester) async {
      final doomed = playerUnit(UnitType.archer, const Offset(100, 150));
      doomed.health = 5;
      final enemy = enemyUnit(UnitType.cavalry, const Offset(120, 150));
      final battle = await pumpBattle(tester, [doomed, enemy]);

      await wait(tester, 1);

      expect(battle.outcome, BattleOutcome.defenderWon);
      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);
      expect(find.byType(VictoryScreen), findsNothing);
    });

    testWidgets('the HUD controls go away once it is decided', (tester) async {
      final cavalry = playerUnit(UnitType.cavalry, const Offset(100, 150));
      final doomed = enemyUnit(UnitType.archer, const Offset(120, 150));
      doomed.health = 5;
      await pumpBattle(tester, [cavalry, doomed]);

      await tapUnit(tester, cavalry);
      expect(find.byType(BattleFunctionButtons), findsOneWidget);

      await wait(tester, 1);

      expect(find.byType(BattleFunctionButtons), findsNothing);
      expect(find.byType(BattleUnitTray), findsNothing);
      expect(find.textContaining('picked'), findsNothing);
    });

    testWidgets('the panel offers the way back, and it works', (tester) async {
      var pressed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: BattleResultPanel(
            playerWon: true,
            reason: BattleEndReason.baseCaptured,
            onLeaveBattle: () => pressed++,
          ),
        ),
      );

      expect(find.text(BattleResultPanel.victoryMessage), findsOneWidget);
      expect(find.text(BattleEndReason.baseCaptured.message), findsOneWidget);
      expect(find.text(BattleResultPanel.victoryButtonLabel), findsOneWidget);
      expect(find.text(BattleResultPanel.defeatButtonLabel), findsNothing);

      await tester.tap(find.text(BattleResultPanel.victoryButtonLabel));
      await tester.pump();

      expect(pressed, 1);
    });

    testWidgets('and reads Defeat for the losing side', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: BattleResultPanel(
            playerWon: false,
            reason: BattleEndReason.timeRanOut,
            onLeaveBattle: () {},
          ),
        ),
      );

      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);
      expect(find.text(BattleEndReason.timeRanOut.message), findsOneWidget);
      expect(find.text(BattleResultPanel.victoryMessage), findsNothing);
      expect(find.text(BattleResultPanel.defeatButtonLabel), findsOneWidget);
    });

    testWidgets('holding the base is shown while it is happening', (
      tester,
    ) async {
      final inside = playerUnit(
        UnitType.infantry,
        BattleField.defenderCastle.courtyard.center,
      );
      final enemy = enemyUnit(UnitType.archer, const Offset(100, 150));
      final battle = await pumpBattle(tester, [inside, enemy]);

      expect(find.textContaining(holdingTheBaseFragment), findsNothing);

      await wait(tester, 3);

      expect(battle.secondsHoldingBase, greaterThan(0));
      expect(
        find.text(
          GameStrings.youAreHoldingTheBase.fill(<Object?>[
            battle.secondsHoldingBase.floor(),
            battle.captureSeconds.round(),
          ]),
        ),
        findsOneWidget,
      );
    });

    testWidgets('holding it long enough wins, and says so', (tester) async {
      final inside = playerUnit(
        UnitType.infantry,
        BattleField.defenderCastle.courtyard.center,
      );
      final enemy = enemyUnit(UnitType.archer, const Offset(100, 150));
      final battle = await pumpBattle(tester, [inside, enemy], seconds: 300);

      await wait(tester, 45);

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.endReason, BattleEndReason.baseCaptured);
      await waitForVictoryScreen(tester);
      expect(find.byType(VictoryScreen), findsOneWidget);
      expect(find.text(victoryHeadline), findsOneWidget);
    });
  });

  group('combat effects on screen', () {
    CombatEffects effectsOf(WidgetTester tester) =>
        gameOf(tester).world.children.whereType<CombatEffects>().single;

    testWidgets('the effects are drawn over the battlefield', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      await pumpBattle(tester, [infantry]);

      final effects = effectsOf(tester);
      expect(effects.priority, greaterThan(1));
    });

    testWidgets('an idle army shows nothing at all', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final faraway = enemyUnit(UnitType.archer, const Offset(640, 280));
      await pumpBattle(tester, [infantry, faraway]);

      await wait(tester, 3);

      final effects = effectsOf(tester);
      expect(effects.clashPoints(), isEmpty);
      expect(effects.flying, isEmpty);
    });

    testWidgets('two units toe to toe show a cloud between them', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final enemy = enemyUnit(UnitType.cavalry, const Offset(120, 150));
      await pumpBattle(tester, [infantry, enemy]);

      await wait(tester, 1);

      final effects = effectsOf(tester);
      expect(effects.clashPoints(), <Offset>[const Offset(110, 150)]);
      expect(effects.flying, isEmpty);
    });

    testWidgets('an Archer at range puts arrows in the air', (tester) async {
      final archer = playerUnit(UnitType.archer, const Offset(100, 150));
      final enemy = enemyUnit(UnitType.infantry, const Offset(200, 150));
      await pumpBattle(tester, [archer, enemy]);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 100));

      final effects = effectsOf(tester);
      expect(effects.flying, hasLength(1));
      expect(effects.flying.single.effect, CombatEffect.arrows);
      expect(effects.clashPoints(), isEmpty);
    });

    testWidgets('an Onager battering a wall puts a stone in the air', (
      tester,
    ) async {
      final stone = BattleField.defenderCastle.outerRing.wallOn(
        CastleSide.west,
      );
      final onager = playerUnit(
        UnitType.onager,
        Offset(stone.left - 175, stone.top + 40),
      );
      final battle = await pumpBattle(tester, [onager]);
      await tapUnit(tester, onager);
      await tapAt(
        tester,
        screenPointOf(tester, Offset(stone.center.dx, stone.top + 40)),
      );
      expect(onager.isAttackingCastle, isTrue);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 100));

      final effects = effectsOf(tester);
      expect(effects.flying, hasLength(1));
      expect(effects.flying.single.effect, CombatEffect.stone);
      expect(
        battle.castleParts.hitsOn(
          const CastlePart.wall(ring: 0, side: CastleSide.west),
        ),
        1,
      );
    });

    testWidgets('the effects freeze with everything else on Pause', (
      tester,
    ) async {
      final archer = playerUnit(UnitType.archer, const Offset(100, 150));
      final enemy = enemyUnit(UnitType.infantry, const Offset(200, 150));
      await pumpBattle(tester, [archer, enemy]);

      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 100));
      final effects = effectsOf(tester);
      final frozenAt = effects.flying.single.progress;

      await press(tester, GameStrings.pause.text);
      await wait(tester, 2);

      expect(effects.flying.single.progress, frozenAt);
    });
  });
}
