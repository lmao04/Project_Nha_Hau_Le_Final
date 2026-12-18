import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/screens/earn_gold_screen.dart';
import 'package:nha_hau_le/screens/raise_army_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/base_hud.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/launch_attack_dialog.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

Future<GameState> pumpBaseScreen(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  final gameState = GameState();

  await tester.pumpWidget(MaterialApp(home: BaseScreen(gameState: gameState)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  return gameState;
}

Finder hudText(String text) {
  return find.descendant(of: find.byType(BaseHud), matching: find.text(text));
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
  });

  group('BaseScreen', () {
    testWidgets('starts on day 1 with no gold', (tester) async {
      await pumpBaseScreen(tester);

      expect(hudText(GameStrings.dayNumber.fill(<Object?>[1])), findsOneWidget);
      expect(hudText(GameStrings.goldOwned.fill(<Object?>[0])), findsOneWidget);
    });

    testWidgets('shows the four buttons in the order from the design', (
      tester,
    ) async {
      await pumpBaseScreen(tester);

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
    });

    testWidgets('Raise Army opens the Raise Army screen', (tester) async {
      final gameState = await pumpBaseScreen(tester);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.raiseArmy.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RaiseArmyScreen), findsOneWidget);
      expect(gameState.day, 1);
      expect(gameState.gold, 0);
    });

    testWidgets('Launch Attack confirms, then opens the deployment screen', (
      tester,
    ) async {
      final gameState = await pumpBaseScreen(tester);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(LaunchAttackDialog), findsOneWidget);
      expect(find.byType(DeploymentScreen), findsNothing);

      await pressLaunchAttackButton(tester, Icons.check);

      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(gameState.day, 1);
    });

    testWidgets('End Turn shows the Day 2 card and then returns to the base', (
      tester,
    ) async {
      final gameState = await pumpBaseScreen(tester);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.endTurn.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(DayTransitionScreen), findsOneWidget);
      expect(gameState.day, 2);

      await tester.pump(DayTransitionScreen.visibleFor);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(DayTransitionScreen), findsNothing);
      expect(hudText(GameStrings.dayNumber.fill(<Object?>[2])), findsOneWidget);
      expect(hudText(GameStrings.goldOwned.fill(<Object?>[0])), findsOneWidget);
    });

    testWidgets('End Turn twice reaches day 3', (tester) async {
      await pumpBaseScreen(tester);

      for (var i = 0; i < 2; i++) {
        await tester.tap(
          find.widgetWithText(GameButton, GameStrings.endTurn.text),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(DayTransitionScreen.visibleFor);
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(hudText(GameStrings.dayNumber.fill(<Object?>[3])), findsOneWidget);
    });
  });

  group('BaseScreen Earn Gold attempts', () {
    Future<void> tapEarnGold(WidgetTester tester) async {
      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.earnGold.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> endTurn(WidgetTester tester) async {
      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.endTurn.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(DayTransitionScreen.visibleFor);
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('the base screen shows 2 attempts on day 1', (tester) async {
      await pumpBaseScreen(tester);

      expect(
        hudText(GameStrings.earnGoldLeft.fill(<Object?>[2])),
        findsOneWidget,
      );
    });

    testWidgets('Earn Gold opens the minigame and spends one attempt', (
      tester,
    ) async {
      final gameState = await pumpBaseScreen(tester);

      await tapEarnGold(tester);

      expect(find.byType(EarnGoldScreen), findsOneWidget);
      expect(gameState.earnGoldAttemptsLeft, 1);
    });

    testWidgets('the count on the base screen drops as attempts are used', (
      tester,
    ) async {
      final gameState = await pumpBaseScreen(tester);

      await tapEarnGold(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(gameState.earnGoldAttemptsLeft, 1);
      expect(
        hudText(GameStrings.earnGoldLeft.fill(<Object?>[1])),
        findsOneWidget,
      );
    });

    testWidgets('with 0 attempts left it shows a message and does not open', (
      tester,
    ) async {
      final gameState = await pumpBaseScreen(tester);
      gameState.useEarnGoldAttempt();
      gameState.useEarnGoldAttempt();
      await tester.pump();

      await tapEarnGold(tester);

      expect(find.byType(EarnGoldScreen), findsNothing);
      expect(
        find.text(GameStrings.noEarnGoldAttemptsLeft.text),
        findsOneWidget,
      );
      expect(gameState.earnGoldAttemptsLeft, 0, reason: 'never goes negative');
    });

    testWidgets('End Turn puts the attempts back to 2', (tester) async {
      final gameState = await pumpBaseScreen(tester);
      gameState.useEarnGoldAttempt();
      gameState.useEarnGoldAttempt();
      await tester.pump();
      expect(
        hudText(GameStrings.earnGoldLeft.fill(<Object?>[0])),
        findsOneWidget,
      );

      await endTurn(tester);

      expect(gameState.earnGoldAttemptsLeft, 2);
      expect(hudText(GameStrings.dayNumber.fill(<Object?>[2])), findsOneWidget);
      expect(
        hudText(GameStrings.earnGoldLeft.fill(<Object?>[2])),
        findsOneWidget,
      );
    });

    testWidgets('gold earned shows on the base screen and survives a new day', (
      tester,
    ) async {
      final gameState = await pumpBaseScreen(tester);

      gameState.addGold(1700);
      await tester.pump();
      expect(
        hudText(GameStrings.goldOwned.fill(<Object?>[1700])),
        findsOneWidget,
      );

      await endTurn(tester);

      expect(
        hudText(GameStrings.goldOwned.fill(<Object?>[1700])),
        findsOneWidget,
      );
    });

    testWidgets('opening the minigame leaves the base music playing', (
      tester,
    ) async {
      await pumpBaseScreen(tester);
      expect(AudioManager.instance.currentTrack, MusicTrack.baseAndGold);

      await tapEarnGold(tester);

      expect(
        AudioManager.instance.currentTrack,
        MusicTrack.baseAndGold,
        reason: 'the minigame must not touch the music',
      );
    });
  });
}
