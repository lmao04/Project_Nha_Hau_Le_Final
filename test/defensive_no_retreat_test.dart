import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';
import 'package:nha_hau_le/widgets/campaign_circle.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/no_retreat_message.dart';
import 'package:nha_hau_le/widgets/retreat_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

Future<void> pressDeviceBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

BattleUnit unitOn(
  BattleRole side,
  UnitType type,
  Offset at, {
  double? health,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
  position: at,
  health: health,
);

BattleState quietBattle({required BattleRole playerSide}) => BattleState(
  units: <BattleUnit>[
    unitOn(playerSide, UnitType.infantry, const Offset(200, 100)),
    unitOn(
      playerSide == BattleRole.defense
          ? BattleRole.offense
          : BattleRole.defense,
      UnitType.infantry,
      const Offset(900, 260),
    ),
  ],
  startingSeconds: 300,
  playerSide: playerSide,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

BattleState siegeAlmostLost({int campaign = 1}) => BattleState(
  units: <BattleUnit>[
    unitOn(
      BattleRole.defense,
      UnitType.infantry,
      const Offset(300, 176),
      health: 1,
    ),
    unitOn(BattleRole.offense, UnitType.infantry, const Offset(320, 176)),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.defense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

Future<void> pumpBattle(
  WidgetTester tester,
  BattleState battle, {
  NoRetreatMessage? noRetreat,
}) async {
  await useLandscapeScreen(tester);
  await tester.pumpWidget(
    MaterialApp(
      home: BattleScreen(battle: battle, noRetreat: noRetreat),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> pumpDeploymentOver(WidgetTester tester, BattleRole role) async {
  await useLandscapeScreen(tester);
  playerBattleRole = role;
  final gameState = GameState.newCampaign()..addGold(100000);
  gameState.buyUnits(const <UnitType, int>{UnitType.infantry: 2});

  await tester.pumpWidget(MaterialApp(home: BaseScreen(gameState: gameState)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(DeploymentScreen.route(gameState: gameState));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(DeploymentScreen), findsOneWidget);
}

Future<void> leaveGameOver(WidgetTester tester) async {
  await tester.tap(find.text(BattleResultPanel.gameOverButtonLabel));
  await tester.pump();
  await tester.pump(BattleScreen.gameOverFadeOut);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('1. the back gesture in a defensive battle only pauses', () {
    testWidgets('it pauses, and nothing else at all happens', (tester) async {
      playerBattleRole = BattleRole.defense;
      final battle = quietBattle(playerSide: BattleRole.defense);
      await pumpBattle(tester, battle);
      expect(battle.isPaused, isFalse);

      await pressDeviceBack(tester);

      expect(battle.isPaused, isTrue, reason: 'it paused');
      expect(find.byType(BattleScreen), findsOneWidget, reason: 'still here');
      expect(battle.hasRetreated, isFalse, reason: 'it did not retreat');
      expect(battle.isOver, isFalse);
      expect(find.text(RetreatDialog.title), findsNothing);
    });

    testWidgets('pressing it again resumes, and again pauses', (tester) async {
      playerBattleRole = BattleRole.defense;
      final battle = quietBattle(playerSide: BattleRole.defense);
      await pumpBattle(tester, battle);

      await pressDeviceBack(tester);
      expect(battle.isPaused, isTrue);
      await pressDeviceBack(tester);
      expect(battle.isPaused, isFalse, reason: 'the same as the button');
      await pressDeviceBack(tester);
      expect(battle.isPaused, isTrue);

      expect(find.text(GameStrings.resume.text), findsOneWidget);
    });

    testWidgets('ten presses never leave, retreat or navigate', (tester) async {
      playerBattleRole = BattleRole.defense;
      final battle = quietBattle(playerSide: BattleRole.defense);
      await pumpBattle(tester, battle);

      for (var i = 0; i < 10; i++) {
        await pressDeviceBack(tester);
      }

      expect(find.byType(BattleScreen), findsOneWidget);
      expect(battle.hasRetreated, isFalse);
      expect(battle.isStopped, isFalse);
      expect(find.text(RetreatDialog.title), findsNothing);
    });

    testWidgets('the deployment screen of a siege cannot be popped either', (
      tester,
    ) async {
      await pumpDeploymentOver(tester, BattleRole.defense);

      await pressDeviceBack(tester);

      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(find.text(GameStrings.startBattle.text), findsOneWidget);
    });

    testWidgets('an OFFENSIVE deployment screen can still be left', (
      tester,
    ) async {
      await pumpDeploymentOver(tester, BattleRole.offense);

      await pressDeviceBack(tester);

      expect(find.byType(DeploymentScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });
  });

  group('2. offensive battles are unaffected', () {
    testWidgets('their back gesture still offers the retreat', (tester) async {
      playerBattleRole = BattleRole.offense;
      final battle = quietBattle(playerSide: BattleRole.offense);
      await pumpBattle(tester, battle);

      await pressDeviceBack(tester);

      expect(find.text(RetreatDialog.title), findsOneWidget);
      expect(
        battle.isPaused,
        isFalse,
        reason: 'an attack is not paused by the gesture',
      );
      expect(find.text(NoRetreatMessage.text), findsNothing);
    });
  });

  group('3. the warning is shown exactly once per siege', () {
    testWidgets('on the first press, and never again in that battle', (
      tester,
    ) async {
      playerBattleRole = BattleRole.defense;
      final battle = quietBattle(playerSide: BattleRole.defense);
      await pumpBattle(tester, battle);

      await pressDeviceBack(tester);
      expect(find.text(NoRetreatMessage.text), findsOneWidget);

      await tester.pump(NoRetreatMessage.visibleFor);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(NoRetreatMessage.text), findsNothing);

      for (var i = 0; i < 5; i++) {
        await pressDeviceBack(tester);
        expect(
          find.text(NoRetreatMessage.text),
          findsNothing,
          reason: 'press ${i + 2} must not show it again',
        );
      }
      expect(battle.isPaused, isFalse);
    });

    testWidgets('the message object knows it has been used', (tester) async {
      playerBattleRole = BattleRole.defense;
      final warning = NoRetreatMessage();
      expect(warning.hasBeenShown, isFalse);

      await pumpBattle(
        tester,
        quietBattle(playerSide: BattleRole.defense),
        noRetreat: warning,
      );
      await pressDeviceBack(tester);

      expect(warning.hasBeenShown, isTrue);
    });

    testWidgets(
      'a siege that starts on the deployment screen spends it there',
      (tester) async {
        await pumpDeploymentOver(tester, BattleRole.defense);

        await pressDeviceBack(tester);
        expect(find.text(NoRetreatMessage.text), findsOneWidget);
        await tester.pump(NoRetreatMessage.visibleFor);
        await tester.pump(const Duration(seconds: 1));

        await tester.tap(find.text(GameStrings.startBattle.text));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final battle = tester
            .widget<BattleScreen>(find.byType(BattleScreen))
            .battle;

        await pressDeviceBack(tester);

        expect(battle.isPaused, isTrue);
        expect(
          find.text(NoRetreatMessage.text),
          findsNothing,
          reason: 'the one message was spent on the deployment screen',
        );
      },
    );
  });

  group('4. a later siege gets the message again', () {
    testWidgets('a second siege says it once more', (tester) async {
      await pumpDeploymentOver(tester, BattleRole.defense);
      await pressDeviceBack(tester);
      expect(find.text(NoRetreatMessage.text), findsOneWidget);
      await tester.pump(NoRetreatMessage.visibleFor);
      await tester.pump(const Duration(seconds: 1));

      await pumpDeploymentOver(tester, BattleRole.defense);
      await pressDeviceBack(tester);

      expect(
        find.text(NoRetreatMessage.text),
        findsOneWidget,
        reason: 'each siege gets the line once',
      );
    });

    testWidgets('two battles built one after the other each say it once', (
      tester,
    ) async {
      playerBattleRole = BattleRole.defense;

      await pumpBattle(tester, quietBattle(playerSide: BattleRole.defense));
      await pressDeviceBack(tester);
      expect(find.text(NoRetreatMessage.text), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      await pumpBattle(tester, quietBattle(playerSide: BattleRole.defense));
      await pressDeviceBack(tester);

      expect(find.text(NoRetreatMessage.text), findsOneWidget);
    });
  });

  group('5. a Game Over resets the run and goes to the title screen', () {
    testWidgets('losing a siege in campaign 3 keeps campaigns 1 and 2', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final progress = CampaignProgress();
      await progress.load();
      await progress.recordVictory(1);
      await progress.recordVictory(2);

      await tester.pumpWidget(
        MaterialApp(
          initialRoute: CampaignSelectScreen.routeName,
          onGenerateRoute: (settings) =>
              CampaignSelectScreen.route(progress: progress),
        ),
      );
      await tester.pumpAndSettle();

      currentCampaign = 3;
      final gameState = GameState.newCampaign()..addGold(7000);
      gameState.buyUnits(const <UnitType, int>{UnitType.cavalry: 2});
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (context) =>
              BaseScreen(gameState: gameState, progress: progress),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      playerBattleRole = BattleRole.defense;
      final battle = siegeAlmostLost(campaign: 3);
      navigator.push(BattleScreen.route(battle: battle, progress: progress));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 2));

      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      expect(find.text(BattleResultPanel.gameOverMessage), findsOneWidget);

      await leaveGameOver(tester);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.text(MainMenuScreen.tapPrompt), findsOneWidget);
      expect(find.byType(BattleScreen), findsNothing);
      expect(find.byType(BaseScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsNothing);

      expect(progress.hasWon(3), isFalse);
      expect(progress.hasWon(1), isTrue);
      expect(progress.hasWon(2), isTrue);
      expect(progress.isUnlocked(2), isTrue);
      expect(progress.isUnlocked(3), isTrue);

      final nextRun = CampaignProgress();
      await nextRun.load();
      expect(nextRun.hasWon(1), isTrue);
      expect(nextRun.hasWon(2), isTrue);
      expect(nextRun.hasWon(3), isFalse);
    });

    testWidgets('and the player can walk straight back in to campaign 3', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final progress = CampaignProgress();
      await progress.load();
      await progress.recordVictory(1);
      await progress.recordVictory(2);

      currentCampaign = 3;
      playerBattleRole = BattleRole.defense;
      final battle = siegeAlmostLost(campaign: 3);
      await tester.pumpWidget(
        MaterialApp(
          home: BattleScreen(battle: battle, progress: progress),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await leaveGameOver(tester);
      expect(find.text(MainMenuScreen.tapPrompt), findsOneWidget);

      await tester.tapAt(const Offset(200, 200));
      await tester.pump();
      await tester.pump(MainMenuScreen.titleToMenu);
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(
        find.widgetWithText(GameButton, MainMenuScreen.newGameLabel),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await waitOutTheIntro(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      final circles = tester.widgetList<CampaignCircle>(
        find.byType(CampaignCircle),
      );
      expect(
        circles.map((circle) => circle.isUnlocked),
        <bool>[true, true, true],
        reason: 'campaigns 2 and 3 stay open: the losses took nothing away',
      );
    });

    testWidgets('an OFFENSIVE loss still only goes back to the base', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      playerBattleRole = BattleRole.offense;
      final battle = BattleState(
        units: <BattleUnit>[
          unitOn(BattleRole.defense, UnitType.archer, const Offset(900, 176)),
        ],
        startingSeconds: 1,
        playerSide: BattleRole.offense,
        campaign: 1,
      );
      final gameState = GameState.newCampaign();

      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(BattleScreen.route(battle: battle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 2));

      expect(battle.playerWon, isFalse);
      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);
      expect(find.text(BattleResultPanel.gameOverMessage), findsNothing);

      await tester.tap(find.text(BattleResultPanel.defeatButtonLabel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(find.byType(MainMenuScreen), findsNothing);
    });
  });
}
