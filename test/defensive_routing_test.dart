import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

BattleUnit defenderUnit(UnitType type, Offset at, {double? health}) =>
    BattleUnit(
      id: nextFieldUnitId(),
      type: type,
      side: BattleRole.defense,
      position: at,
      health: health,
    );

BattleUnit attackerUnit(UnitType type, Offset at, {double? health}) =>
    BattleUnit(
      id: nextFieldUnitId(),
      type: type,
      side: BattleRole.offense,
      position: at,
      health: health,
    );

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

Future<void> pumpStackIntoSiege(
  WidgetTester tester, {
  required BattleState battle,
}) async {
  await useLandscapeScreen(tester);
  final progress = CampaignProgress();
  await progress.load();

  await tester.pumpWidget(
    MaterialApp(
      initialRoute: CampaignSelectScreen.routeName,
      onGenerateRoute: (settings) =>
          CampaignSelectScreen.route(progress: progress),
    ),
  );
  await tester.pumpAndSettle();

  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.push(
    MaterialPageRoute<void>(
      builder: (context) =>
          BaseScreen(gameState: GameState(), progress: progress),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(BaseScreen), findsOneWidget);

  navigator.push(BattleScreen.route(battle: battle, progress: progress));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(BattleScreen), findsOneWidget);
}

Future<void> leaveGameOver(
  WidgetTester tester, {
  bool byTapAnywhere = false,
}) async {
  if (byTapAnywhere) {
    await tester.tapAt(const Offset(80, 60));
  } else {
    await tester.tap(find.text(BattleResultPanel.gameOverButtonLabel));
  }
  await tester.pump();
  await tester.pump(BattleScreen.gameOverFadeOut);
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

BattleState siegeAlmostBeaten() => BattleState(
  units: <BattleUnit>[
    defenderUnit(UnitType.infantry, const Offset(300, 176)),
    attackerUnit(UnitType.infantry, const Offset(320, 176), health: 1),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.defense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

BattleState siegeAlmostLost() => BattleState(
  units: <BattleUnit>[
    defenderUnit(UnitType.infantry, const Offset(300, 176), health: 1),
    attackerUnit(UnitType.infantry, const Offset(320, 176)),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.defense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentCampaign = 1;
    playerBattleRole = BattleRole.defense;
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('5a. a defensive win goes back to the base', () {
    testWidgets('the panel button leaves the player at their base', (
      tester,
    ) async {
      final battle = siegeAlmostBeaten();
      await pumpStackIntoSiege(tester, battle: battle);

      await tester.pump(const Duration(seconds: 2));
      expect(battle.outcome, BattleOutcome.defenderWon);
      expect(battle.playerWon, isTrue);
      await waitForVictoryScreen(tester);
      expect(find.text(victoryHeadline), findsOneWidget);

      await tapVictoryScreen(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(find.byType(BattleScreen), findsNothing);
      expect(
        find.byType(CampaignSelectScreen),
        findsNothing,
        reason: 'beating off a siege does not finish a campaign',
      );
      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[1])),
        findsOneWidget,
      );
    });

    testWidgets('the back gesture does the same', (tester) async {
      final battle = siegeAlmostBeaten();
      await pumpStackIntoSiege(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);
      await waitForVictoryScreen(tester);

      await pressDeviceBack(tester);
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('an OFFENSIVE win still goes to Campaign Selection', (
      tester,
    ) async {
      playerBattleRole = BattleRole.offense;
      final battle = BattleState(
        units: <BattleUnit>[
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.infantry,
            side: BattleRole.offense,
            position: const Offset(300, 176),
          ),
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.infantry,
            side: BattleRole.defense,
            position: const Offset(320, 176),
            health: 1,
          ),
        ],
        startingSeconds: 300,
        playerSide: BattleRole.offense,
        campaign: 1,
        random: const FixedRandom(doubleValue: 1),
      );
      await pumpStackIntoSiege(tester, battle: battle);

      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);

      await tapVictoryScreen(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(BaseScreen), findsNothing);
    });
  });

  group('5b. a defensive loss is a Game Over', () {
    testWidgets('the panel says Game Over, not Defeat', (tester) async {
      final battle = siegeAlmostLost();
      await pumpStackIntoSiege(tester, battle: battle);

      await tester.pump(const Duration(seconds: 2));
      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.playerWon, isFalse);

      expect(find.text(BattleResultPanel.gameOverMessage), findsOneWidget);
      expect(find.text(BattleResultPanel.gameOverReason), findsOneWidget);
      expect(find.text(BattleResultPanel.defeatMessage), findsNothing);
    });

    testWidgets('and its way out is the TITLE screen, not the base', (
      tester,
    ) async {
      final battle = siegeAlmostLost();
      await pumpStackIntoSiege(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));

      expect(find.text(BattleResultPanel.gameOverButtonLabel), findsOneWidget);
      expect(find.text(BattleResultPanel.defeatButtonLabel), findsNothing);

      await leaveGameOver(tester);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.text(MainMenuScreen.tapPrompt), findsOneWidget);
      expect(find.byType(BattleScreen), findsNothing);
      expect(find.byType(BaseScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('a tap anywhere on the Game Over screen leaves it too', (
      tester,
    ) async {
      final battle = siegeAlmostLost();
      await pumpStackIntoSiege(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));

      await leaveGameOver(tester, byTapAnywhere: true);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.text(MainMenuScreen.tapPrompt), findsOneWidget);
    });

    testWidgets('an OFFENSIVE loss is an ordinary Defeat, not a Game Over', (
      tester,
    ) async {
      playerBattleRole = BattleRole.offense;
      final battle = BattleState(
        units: <BattleUnit>[
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.infantry,
            side: BattleRole.offense,
            position: const Offset(300, 176),
          ),
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.archer,
            side: BattleRole.defense,
            position: const Offset(1000, 176),
          ),
        ],
        startingSeconds: 2,
        playerSide: BattleRole.offense,
        campaign: 1,
      );
      await pumpStackIntoSiege(tester, battle: battle);

      await tester.pump(const Duration(seconds: 3));
      expect(battle.playerWon, isFalse);

      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);
      expect(find.text(BattleResultPanel.gameOverMessage), findsNothing);
    });
  });

  group('starting a siege of the player\'s own base', () {
    testWidgets('the base screen has no Defend Base (debug) button', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: GameState())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final labels = tester
          .widgetList<GameButton>(find.byType(GameButton))
          .map((button) => button.label)
          .toList();
      expect(labels, <String>[
        GameStrings.earnGold.text,
        GameStrings.raiseArmy.text,
        GameStrings.endTurn.text,
        GameStrings.launchAttack.text,
      ]);
      expect(
        GameStrings.byKey.keys,
        isNot(contains('defendBaseDebug')),
        reason: 'the string went with the button',
      );
    });

    testWidgets('the defensive flow opens deployment with the player '
        'defending', (tester) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(<UnitType, int>{
        UnitType.archer: 4,
        UnitType.infantry: 2,
      });
      playerBattleRole = BattleRole.offense;

      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      playerBattleRole = BattleRole.defense;
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.push(DeploymentScreen.route(gameState: gameState)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(playerIsDefending, isTrue);
      expect(
        BattleField.defenderCastle.footprint.right,
        lessThan(BattleField.whole.center.dx),
      );
      expect(
        BattleField.attackerZone.left,
        greaterThan(BattleField.whole.center.dx),
      );
      expect(find.text(GameStrings.startBattle.text), findsOneWidget);
    });

    testWidgets('Launch Attack puts the player back on offence', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 2});
      expect(playerIsDefending, isTrue, reason: 'set up defending');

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

      expect(playerIsDefending, isFalse);
      expect(playerBattleRole, BattleRole.offense);
      expect(
        BattleField.attackerZone.left,
        BattleField.whole.left,
        reason: 'back to the ordinary layout',
      );
    });
  });
}
