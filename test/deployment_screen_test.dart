import 'package:flame/components.dart' show Vector2;
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_phase.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/battle_game.dart';
import 'package:nha_hau_le/game/battle_unit_token.dart';
import 'package:nha_hau_le/game/deployment_game.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/unit_token.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/battle_clock.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

class Deployment {
  Deployment(this.gameState, this.player, this.enemy);

  final GameState gameState;
  final DeploymentState player;
  final DeploymentState enemy;
}

Future<Deployment> pumpDeployment(
  WidgetTester tester, {
  Map<UnitType, int> army = const <UnitType, int>{},
}) async {
  await useLandscapeScreen(tester);
  final gameState = GameState()..addGold(100000);
  if (army.isNotEmpty) {
    gameState.buyUnits(army);
  }

  final player = DeploymentState(roster: army, role: BattleRole.offense);
  final enemy = DeploymentState(
    roster: placeholderEnemyRoster,
    role: BattleRole.defense,
  );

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
  return Deployment(gameState, player, enemy);
}

double clockOpacity(WidgetTester tester, {Type screen = DeploymentScreen}) {
  final clock = find.descendant(
    of: find.byType(screen, skipOffstage: false),
    matching: find.byType(BattleClock, skipOffstage: false),
    skipOffstage: false,
  );
  final text = tester.widget<Text>(
    find.descendant(
      of: clock,
      matching: find.byType(Text, skipOffstage: false),
      skipOffstage: false,
    ),
  );
  return text.style!.color!.a;
}

Future<void> openBattle(WidgetTester tester) async {
  await tester.tap(find.text(GameStrings.startBattle.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

DeploymentGame gameOf(WidgetTester tester) => tester
    .widget<GameWidget<DeploymentGame>>(find.byType(GameWidget<DeploymentGame>))
    .game!;

List<UnitToken> tokensOf(DeploymentGame game) =>
    game.world.children.whereType<UnitToken>().toList();

UnitToken tokenFor(DeploymentGame game, FieldUnit unit) =>
    tokensOf(game).firstWhere((token) => token.unit.id == unit.id);

Offset screenSpotOf(DeploymentGame game, Offset onField) {
  final onCanvas = game.camera.localToGlobal(Vector2(onField.dx, onField.dy));
  return Offset(onCanvas.x, onCanvas.y);
}

Offset screenPointOf(DeploymentGame game, UnitToken token) =>
    screenSpotOf(game, Offset(token.position.x, token.position.y));

Future<void> dragBy(WidgetTester tester, Offset from, Offset by) async {
  final gesture = await tester.startGesture(from);
  await tester.pump();
  const steps = 8;
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(by / steps.toDouble());
    await tester.pump();
  }
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 60));
}

Future<void> tapAt(WidgetTester tester, Offset screenPoint) async {
  await tester.tapAt(screenPoint);
  await tester.pump(const Duration(milliseconds: 60));
}

Future<void> tapUnit(
  WidgetTester tester,
  DeploymentGame game,
  FieldUnit unit,
) => tapAt(tester, screenPointOf(game, tokenFor(game, unit)));

Future<void> sendUnitTo(
  WidgetTester tester,
  DeploymentGame game,
  FieldUnit unit,
  Offset spot,
) async {
  await tapUnit(tester, game, unit);
  await tapAt(tester, screenSpotOf(game, spot));
}

Future<void> dragToken(WidgetTester tester, Offset from, Offset by) =>
    dragBy(tester, from, by);

Future<void> dragCard(WidgetTester tester, Finder card, Offset to) {
  final from = tester.getCenter(card);
  return dragBy(tester, from, to - from);
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('the tray shows the Stage 3 roster', () {
    testWidgets('a card for every unit the player owns', (tester) async {
      await pumpDeployment(
        tester,
        army: <UnitType, int>{
          UnitType.infantry: 3,
          UnitType.archer: 2,
          UnitType.onager: 1,
        },
      );

      expect(find.text(UnitType.infantry.displayName), findsNWidgets(3));
      expect(find.text(UnitType.archer.displayName), findsNWidgets(2));
      expect(find.text(UnitType.onager.displayName), findsOneWidget);
      expect(find.text(UnitType.cavalry.displayName), findsNothing);
    });

    testWidgets('the roster really comes from the Stage 3 army', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(<UnitType, int>{
        UnitType.archer: 2,
        UnitType.cavalry: 1,
      });

      await tester.pumpWidget(
        MaterialApp(home: DeploymentScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(UnitType.archer.displayName), findsNWidgets(2));
      expect(find.text(UnitType.cavalry.displayName), findsOneWidget);
      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[3, 12])),
        findsOneWidget,
      );
    });

    testWidgets('it counts the slots used out of 12', (tester) async {
      await pumpDeployment(tester, army: <UnitType, int>{UnitType.infantry: 4});

      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[4, 12])),
        findsOneWidget,
      );
    });

    testWidgets('an army over 12 lists the rest as reserve', (tester) async {
      await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 15},
      );

      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[12, 12])),
        findsOneWidget,
      );
      expect(
        find.text(GameStrings.reserveArriveDuringBattle.fill(<Object?>[3])),
        findsOneWidget,
      );
      expect(find.text(GameStrings.inReserve.text), findsNWidgets(3));
      expect(find.text(GameStrings.deployed.text), findsNWidgets(12));
    });

    testWidgets('an army of 12 or fewer has no reserve wording', (
      tester,
    ) async {
      await pumpDeployment(tester, army: <UnitType, int>{UnitType.infantry: 5});

      expect(find.textContaining('Reserve:'), findsNothing);
      expect(find.text(GameStrings.inReserve.text), findsNothing);
    });

    testWidgets('an empty roster still opens the screen', (tester) async {
      await pumpDeployment(tester);

      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[0, 12])),
        findsOneWidget,
      );
      expect(find.byType(DeploymentScreen), findsOneWidget);
    });
  });

  group('the battle clock', () {
    testWidgets('it reads 5:00 in campaign 1 and is dimmed to 60%', (
      tester,
    ) async {
      await pumpDeployment(tester, army: <UnitType, int>{UnitType.infantry: 2});

      expect(find.text('5:00'), findsOneWidget);
      final clock = tester.widget<Text>(find.text('5:00'));
      expect(clock.style!.color!.a, closeTo(0.6, 0.01));
    });

    testWidgets('campaign 3 attacks read 8:00', (tester) async {
      currentCampaign = 3;

      await pumpDeployment(tester, army: <UnitType, int>{UnitType.infantry: 2});

      expect(find.text('8:00'), findsOneWidget);
    });

    testWidgets('it never counts down during deployment', (tester) async {
      await pumpDeployment(tester, army: <UnitType, int>{UnitType.infantry: 2});
      expect(find.text('5:00'), findsOneWidget);

      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(seconds: 1));
      }

      expect(find.text('5:00'), findsOneWidget, reason: 'frozen, as asked');
      expect(find.text('4:59'), findsNothing);
      expect(find.text('4:48'), findsNothing);
    });

    test('deployment is 60% and battle is 100%', () {
      expect(BattleClock.deploymentTextOpacity, 0.6);
      expect(BattleClock.battleTextOpacity, 1.0);
      expect(BattleClock.opacityFor(BattlePhase.deployment), 0.6);
      expect(BattleClock.opacityFor(BattlePhase.battle), 1.0);
    });

    testWidgets(
      'the clock draws each phase at its opacity, whatever it reads',
      (tester) async {
        for (final phase in BattlePhase.values) {
          for (final seconds in <int>[480, 300, 61, 0]) {
            await tester.pumpWidget(
              MaterialApp(
                home: BattleClock(seconds: seconds, phase: phase),
              ),
            );
            final text = tester.widget<Text>(find.byType(Text));
            expect(
              text.style!.color!.a,
              closeTo(BattleClock.opacityFor(phase), 0.001),
              reason: '${phase.name} at ${formatBattleClock(seconds)}',
            );
          }
        }
      },
    );
  });

  group('the clock opacity on Start Battle', () {
    testWidgets('it stays at 60% through everything done while deploying', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{
          UnitType.infantry: 3,
          UnitType.archer: 1,
          UnitType.ladder: 1,
        },
      );
      expect(clockOpacity(tester), closeTo(0.6, 0.001));

      run.player.place(run.player.deployed.first, const Offset(90, 90));
      await tester.pump();
      expect(clockOpacity(tester), closeTo(0.6, 0.001), reason: 'a move');

      run.player.sendToReserve(run.player.deployed.last);
      await tester.pump();
      expect(clockOpacity(tester), closeTo(0.6, 0.001), reason: 'a removal');

      await tester.tap(find.text(GameStrings.defaultFormation.text));
      await tester.pump();
      expect(clockOpacity(tester), closeTo(0.6, 0.001), reason: 'Default');

      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(clockOpacity(tester), closeTo(0.6, 0.001), reason: 'time');
    });

    testWidgets('it goes to 100% the moment Start Battle is pressed', (
      tester,
    ) async {
      await pumpDeployment(tester, army: <UnitType, int>{UnitType.infantry: 2});
      expect(clockOpacity(tester), closeTo(0.6, 0.001));

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();

      expect(clockOpacity(tester), closeTo(1.0, 0.001));

      await tester.pump();
      expect(find.byType(BattleScreen), findsOneWidget);
    });

    testWidgets('a refused Start Battle leaves it at 60%', (tester) async {
      await pumpDeployment(tester);

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BattleScreen), findsNothing);
      expect(clockOpacity(tester), closeTo(0.6, 0.001));
    });

    testWidgets('it stays at 100% for the rest of the battle', (tester) async {
      await pumpDeployment(tester, army: <UnitType, int>{UnitType.infantry: 3});
      await openBattle(tester);

      expect(find.byType(DeploymentScreen), findsNothing);
      expect(
        clockOpacity(tester, screen: BattleScreen),
        closeTo(1.0, 0.001),
        reason: 'running',
      );

      await tester.pump(const Duration(seconds: 2));
      expect(
        clockOpacity(tester, screen: BattleScreen),
        closeTo(1.0, 0.001),
        reason: 'counting down',
      );

      await tester.tap(find.text(GameStrings.pause.text));
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      expect(
        clockOpacity(tester, screen: BattleScreen),
        closeTo(1.0, 0.001),
        reason: 'paused is still the battle phase',
      );

      await tester.tap(find.text(GameStrings.resume.text));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(
        clockOpacity(tester, screen: BattleScreen),
        closeTo(1.0, 0.001),
        reason: 'resumed',
      );
    });
  });

  group('the Default button', () {
    testWidgets('it is hidden when the screen opens', (tester) async {
      await pumpDeployment(tester, army: <UnitType, int>{UnitType.infantry: 3});

      expect(find.text(GameStrings.defaultFormation.text), findsNothing);
    });

    testWidgets('it appears once a unit is taken off the field', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 3},
      );

      run.player.sendToReserve(run.player.deployed.first);
      await tester.pump();

      expect(find.text(GameStrings.defaultFormation.text), findsOneWidget);
      expect(find.byIcon(Icons.restart_alt), findsOneWidget);
    });

    testWidgets('it appears once a unit is moved', (tester) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 3},
      );

      run.player.place(run.player.deployed.first, const Offset(80, 80));
      await tester.pump();

      expect(find.text(GameStrings.defaultFormation.text), findsOneWidget);
    });

    testWidgets('tapping it reverts everything and hides it again', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 3},
      );
      run.player.sendToReserve(run.player.deployed.first);
      await tester.pump();
      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[2, 12])),
        findsOneWidget,
      );

      await tester.tap(find.text(GameStrings.defaultFormation.text));
      await tester.pump();

      expect(find.text(GameStrings.defaultFormation.text), findsNothing);
      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[3, 12])),
        findsOneWidget,
      );
      expect(run.player.hasMovedFromDefault, isFalse);
    });
  });

  group('Start Battle', () {
    testWidgets('it is blocked with nothing on the field, and says why', (
      tester,
    ) async {
      await pumpDeployment(tester);

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BattleScreen), findsNothing);
      expect(find.text(GameStrings.deployAtLeastOne.text), findsOneWidget);
    });

    testWidgets('it opens the real battle with units on the field', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2},
      );

      await openBattle(tester);

      expect(find.byType(BattleScreen), findsOneWidget);
      expect(
        find.byType(DeploymentScreen),
        findsNothing,
        reason: 'the battle takes its place',
      );
      final game = tester
          .widget<GameWidget<BattleGame>>(find.byType(GameWidget<BattleGame>))
          .game!;
      final tokens = game.world.children.whereType<BattleUnitToken>();
      expect(tokens.whereType<PlayerUnitToken>(), hasLength(2));
      expect(tokens, hasLength(2 + run.enemy.deployed.length));
    });

    testWidgets('clearing the field blocks it again', (tester) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 1},
      );
      run.player.sendToReserve(run.player.deployed.first);
      await tester.pump();

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BattleScreen), findsNothing);
    });
  });

  group('dragging a token on the field', () {
    testWidgets('a unit sent at the enemy stops at the edge of its zone', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 1},
      );
      final game = gameOf(tester);
      final unit = run.player.deployed.first;

      await sendUnitTo(tester, game, unit, const Offset(900, 200));

      expect(
        unit.position!.dx,
        BattleField.attackerZone.right,
        reason: 'pulled back to the edge of its own zone',
      );
      expect(BattleField.isNeutral(unit.position!), isFalse);
    });

    testWidgets('a unit can be sent to a new spot with two taps', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.onager: 1},
      );
      final game = gameOf(tester);
      final onager = run.player.deployed.first;
      final before = onager.position!;

      await sendUnitTo(tester, game, onager, const Offset(120, 120));

      expect(onager.position, isNot(before));
      expect(onager.position!.dx, closeTo(120, 0.01));
      expect(onager.position!.dy, closeTo(120, 0.01));
      expect(onager.isDeployed, isTrue, reason: 'an Onager stands alone');
      expect(
        onager.position!.dx,
        inInclusiveRange(
          BattleField.attackerZone.left,
          BattleField.attackerZone.right,
        ),
      );
    });

    testWidgets('dragging a unit down off the field sends it to the tray', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2},
      );
      final game = gameOf(tester);
      final unit = run.player.deployed.first;

      await dragToken(
        tester,
        screenPointOf(game, tokenFor(game, unit)),
        const Offset(0, 600),
      );

      expect(unit.isDeployed, isFalse);
      expect(run.player.reserve, contains(unit));
      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[1, 12])),
        findsOneWidget,
      );
    });

    testWidgets('the enemy tokens cannot be picked or dragged', (tester) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 1},
      );
      final game = gameOf(tester);
      final enemyUnit = run.enemy.deployed.first;
      final before = enemyUnit.position!;

      await tapUnit(tester, game, enemyUnit);
      expect(run.enemy.selectedUnit, isNull, reason: 'not the player\'s unit');
      expect(run.player.selectedUnit, isNull);

      await dragToken(
        tester,
        screenPointOf(game, tokenFor(game, enemyUnit)),
        const Offset(-120, 0),
      );

      expect(enemyUnit.position, before, reason: 'drawn only, not movable');
    });

    testWidgets('a unit carrying a Ladder is drawn differently', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1},
      );
      final game = gameOf(tester);
      final ladder = run.player.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      final carrier = run.player.unitById(ladder.carrierId!)!;
      final other = run.player.deployed.firstWhere(
        (unit) => unit.type == UnitType.infantry && unit.id != carrier.id,
      );

      expect(tokenFor(game, carrier).isCarryingLadder, isTrue);
      expect(tokenFor(game, other).isCarryingLadder, isFalse);
    });
  });

  group('picking units up and putting them down', () {
    testWidgets('tapping a unit picks it, and says so along the bottom', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2},
      );
      final game = gameOf(tester);
      final unit = run.player.deployed.first;
      expect(find.text(GameStrings.deploymentHelpIdle.text), findsOneWidget);

      await tapUnit(tester, game, unit);

      expect(run.player.selectedUnit, unit);
      expect(
        find.text(
          GameStrings.deploymentHelpPicked.fill(<Object?>[
            UnitType.infantry.displayName,
          ]),
        ),
        findsOneWidget,
      );
    });

    testWidgets('tapping it again lets it go', (tester) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 1},
      );
      final game = gameOf(tester);
      final unit = run.player.deployed.first;

      await tapUnit(tester, game, unit);
      await tapUnit(tester, game, unit);

      expect(run.player.selectedUnit, isNull);
    });

    testWidgets('a tap on bare ground with nobody picked moves nothing', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 1},
      );
      final game = gameOf(tester);
      final unit = run.player.deployed.first;
      final before = unit.position;

      await tapAt(tester, screenSpotOf(game, const Offset(120, 250)));

      expect(unit.position, before);
      expect(run.player.selectedUnit, isNull);
    });

    testWidgets('the unit is let go of once it has been put down', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 1},
      );
      final game = gameOf(tester);
      final unit = run.player.deployed.first;

      await sendUnitTo(tester, game, unit, const Offset(140, 240));

      expect(unit.position!.dx, closeTo(140, 0.01));
      expect(run.player.selectedUnit, isNull);
      expect(find.text(GameStrings.deploymentHelpIdle.text), findsOneWidget);
    });

    testWidgets('a drag that stops on the field does not move the unit', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 1},
      );
      final game = gameOf(tester);
      final unit = run.player.deployed.first;
      final before = unit.position;

      await dragToken(
        tester,
        screenPointOf(game, tokenFor(game, unit)),
        const Offset(-40, 30),
      );

      expect(
        unit.position,
        before,
        reason: 'moving a unit is two taps now, not a drag',
      );
      expect(unit.isDeployed, isTrue);
    });
  });

  group('a unit carrying a Ladder', () {
    Future<(Deployment, FieldUnit, FieldUnit)> pumpCarrier(
      WidgetTester tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1},
      );
      final ladder = run.player.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      return (run, ladder, run.player.unitById(ladder.carrierId!)!);
    }

    testWidgets('it is the only token on its spot, so it stays visible', (
      tester,
    ) async {
      final (_, _, carrier) = await pumpCarrier(tester);
      final game = gameOf(tester);

      expect(
        tokensOf(game).where((token) => token.unit.type == UnitType.ladder),
        isEmpty,
      );
      final onItsSpot = tokensOf(game).where(
        (token) =>
            (token.position.x - carrier.position!.dx).abs() < 0.01 &&
            (token.position.y - carrier.position!.dy).abs() < 0.01,
      );
      expect(onItsSpot, hasLength(1));
      expect(onItsSpot.single.unit, carrier);
      expect(onItsSpot.single.isCarryingLadder, isTrue);
    });

    testWidgets('it can be sent somewhere else, and its Ladder goes too', (
      tester,
    ) async {
      final (_, ladder, carrier) = await pumpCarrier(tester);
      final game = gameOf(tester);
      final before = carrier.position!;

      await sendUnitTo(tester, game, carrier, const Offset(100, 250));

      expect(carrier.position, isNot(before), reason: 'the carrier moved');
      expect(ladder.carrierId, carrier.id, reason: 'still carrying it');
      expect(tokenFor(game, carrier).isCarryingLadder, isTrue);
      expect(find.text(GameStrings.defaultFormation.text), findsOneWidget);
    });

    testWidgets('dragged down off the field, its Ladder comes back too', (
      tester,
    ) async {
      final (run, ladder, carrier) = await pumpCarrier(tester);
      final game = gameOf(tester);

      await dragToken(
        tester,
        screenPointOf(game, tokenFor(game, carrier)),
        const Offset(0, 600),
      );

      expect(carrier.isDeployed, isFalse);
      expect(ladder.isDeployed, isFalse);
      expect(run.player.reserve, containsAll(<FieldUnit>[carrier, ladder]));
      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[1, 12])),
        findsOneWidget,
      );
    });
  });

  group('dragging a card out of the tray', () {
    Future<(Deployment, FieldUnit)> pumpWithOneInReserve(
      WidgetTester tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 3},
      );
      final waiting = run.player.deployed.last;
      run.player.sendToReserve(waiting);
      await tester.pump();
      return (run, waiting);
    }

    testWidgets('the unit lands right under the finger', (tester) async {
      final (_, waiting) = await pumpWithOneInReserve(tester);
      final game = gameOf(tester);
      const aim = Offset(200, 150);

      await dragCard(
        tester,
        find.text(GameStrings.inReserve.text),
        screenSpotOf(game, aim),
      );

      expect(waiting.isDeployed, isTrue);
      expect(waiting.position!.dx, closeTo(aim.dx, 0.01));
      expect(waiting.position!.dy, closeTo(aim.dy, 0.01));
    });

    testWidgets('let go back over the tray, it stays in the tray', (
      tester,
    ) async {
      final (run, waiting) = await pumpWithOneInReserve(tester);
      final card = find.text(GameStrings.inReserve.text);

      await dragCard(
        tester,
        card,
        tester.getCenter(card) + const Offset(120, 0),
      );

      expect(waiting.isDeployed, isFalse);
      expect(run.player.reserve, contains(waiting));
      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[2, 12])),
        findsOneWidget,
      );
    });

    testWidgets('a deployed card cannot be dragged, but a Ladder card can', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1},
      );
      expect(run.player.reserve, isEmpty, reason: 'everything is deployed');

      final draggable = find.byType(Draggable<int>);
      expect(draggable, findsOneWidget);
      expect(
        find.descendant(
          of: draggable,
          matching: find.text(UnitType.ladder.displayName),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a Ladder card let go on an Infantry is handed to it', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1},
      );
      final ladder = run.player.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      run.player.sendToReserve(ladder);
      await tester.pump();
      final game = gameOf(tester);
      final infantry = run.player.deployed.last;

      await dragCard(
        tester,
        find.text(UnitType.ladder.displayName),
        screenPointOf(game, tokenFor(game, infantry)),
      );

      expect(ladder.carrierId, infantry.id);
      expect(tokenFor(game, infantry).isCarryingLadder, isTrue);
    });

    testWidgets('a Ladder card let go on bare ground stays in the tray', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 1, UnitType.ladder: 1},
      );
      final ladder = run.player.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      run.player.sendToReserve(ladder);
      await tester.pump();

      await dragCard(
        tester,
        find.text(UnitType.ladder.displayName),
        screenSpotOf(gameOf(tester), const Offset(100, 100)),
      );

      expect(ladder.isDeployed, isFalse);
      expect(run.player.reserve, contains(ladder));
    });

    testWidgets('a deployed Ladder card hands the Ladder to someone else', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2, UnitType.ladder: 1},
      );
      final game = gameOf(tester);
      final ladder = run.player.units.firstWhere(
        (unit) => unit.type == UnitType.ladder,
      );
      final other = run.player.deployed.firstWhere(
        (unit) => unit.type == UnitType.infantry && unit.id != ladder.carrierId,
      );

      await dragCard(
        tester,
        find.text(UnitType.ladder.displayName),
        screenPointOf(game, tokenFor(game, other)),
      );

      expect(ladder.carrierId, other.id);
      expect(tokenFor(game, other).isCarryingLadder, isTrue);
      expect(
        find.text(GameStrings.defaultFormation.text),
        findsOneWidget,
        reason: 're-attached',
      );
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
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 15});

      await tester.pumpWidget(
        MaterialApp(home: DeploymentScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[12, 12])),
        findsOneWidget,
      );
      expect(find.text(GameStrings.startBattle.text), findsOneWidget);
      expect(find.text('5:00'), findsOneWidget);
    });
  });

  group('the enemy side', () {
    testWidgets('the placeholder enemy is laid out as the defender', (
      tester,
    ) async {
      final run = await pumpDeployment(
        tester,
        army: <UnitType, int>{UnitType.infantry: 2},
      );

      expect(run.enemy.role, BattleRole.defense);
      expect(run.enemy.deployed, isNotEmpty);
      expect(
        find.text(GameStrings.onTheField.fill(<Object?>[2, 12])),
        findsOneWidget,
      );
    });
  });
}
