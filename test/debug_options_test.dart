import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/earn_gold_debug.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/credit_roll_screen.dart';
import 'package:nha_hau_le/screens/game_over_screen.dart';
import 'package:nha_hau_le/settings/debug_mode.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/base_hud.dart';
import 'package:nha_hau_le/widgets/debug_options_row.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

Future<void> pumpBase(WidgetTester tester, {GameState? gameState}) async {
  await useLandscapeScreen(tester);
  await tester.pumpWidget(
    MaterialApp(home: BaseScreen(gameState: gameState ?? GameState())),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> tapOption(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Color optionColour(WidgetTester tester, String key) {
  final button = tester.widget<ElevatedButton>(
    find.descendant(
      of: find.byKey(Key(key)),
      matching: find.byType(ElevatedButton),
    ),
  );
  return button.style!.backgroundColor!.resolve(<WidgetState>{})!;
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentLanguage = GameLanguage.vietnamese;
    DebugMode.reset();
    debugShowGoldNumbers = false;
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentLanguage = GameLanguage.vietnamese;
    DebugMode.reset();
    debugShowGoldNumbers = false;
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('the row itself', () {
    testWidgets('exactly four options appear, and nothing else', (
      tester,
    ) async {
      DebugMode.turnOn();
      await pumpBase(tester);

      expect(find.byKey(const Key('debugShowGoldNumbers')), findsOneWidget);
      expect(find.byKey(const Key('debugTestBattle')), findsOneWidget);
      expect(find.byKey(const Key('debugHealAllUnits')), findsOneWidget);
      expect(find.byKey(const Key('debugCredits')), findsOneWidget);
      expect(find.byType(DebugOptionsRow), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DebugOptionsRow),
          matching: find.byType(ElevatedButton),
        ),
        findsNWidgets(4),
      );
    });

    testWidgets('and none of them is there while Debug Mode is off', (
      tester,
    ) async {
      await pumpBase(tester);

      expect(find.byType(DebugOptionsRow), findsNothing);
      expect(find.byKey(const Key('debugShowGoldNumbers')), findsNothing);
      expect(find.byKey(const Key('debugTestBattle')), findsNothing);
      expect(find.byKey(const Key('debugHealAllUnits')), findsNothing);
      expect(find.byKey(const Key('debugCredits')), findsNothing);
    });

    testWidgets('they are nowhere near the Settings screen any more', (
      tester,
    ) async {
      DebugMode.turnOn();
      await pumpBase(tester);
      expect(find.byType(DebugOptionsRow), findsOneWidget);

      await tester.tap(find.byKey(BaseHud.settingsButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(DebugOptionsRow), findsNothing);
      expect(find.byKey(const Key('debugShowGoldNumbers')), findsNothing);
      expect(find.byKey(const Key('debugTestBattle')), findsNothing);
      expect(find.byKey(const Key('debugHealAllUnits')), findsNothing);
      expect(find.byKey(const Key('debugCredits')), findsNothing);
      expect(find.text(GameStrings.debugMode.text), findsOneWidget);
    });

    testWidgets('turning Debug Mode on while the base screen is up makes the '
        'row appear', (tester) async {
      await pumpBase(tester);
      expect(find.byType(DebugOptionsRow), findsNothing);

      DebugMode.turnOn();
      await tester.pump();

      expect(find.byType(DebugOptionsRow), findsOneWidget);
    });
  });

  group('(a) the gold info toggle', () {
    testWidgets('it is already on when Debug Mode is switched on, and looks '
        'it', (tester) async {
      DebugMode.turnOn();
      await pumpBase(tester);

      expect(debugShowGoldNumbers, isTrue, reason: 'on by default');
      expect(
        optionColour(tester, 'debugShowGoldNumbers'),
        DebugOptionsRow.onColour,
      );
    });

    testWidgets('tapping it turns the Earn Gold numbers off, and on again', (
      tester,
    ) async {
      DebugMode.turnOn();
      await pumpBase(tester);
      expect(debugShowGoldNumbers, isTrue);

      await tapOption(tester, 'debugShowGoldNumbers');

      expect(debugShowGoldNumbers, isFalse);
      expect(
        optionColour(tester, 'debugShowGoldNumbers'),
        DebugOptionsRow.offColour,
        reason: 'no longer highlighted',
      );

      await tapOption(tester, 'debugShowGoldNumbers');

      expect(debugShowGoldNumbers, isTrue);
      expect(
        optionColour(tester, 'debugShowGoldNumbers'),
        DebugOptionsRow.onColour,
      );
    });

    testWidgets('the other three are never highlighted', (tester) async {
      DebugMode.turnOn();
      await pumpBase(tester);

      expect(
        optionColour(tester, 'debugTestBattle'),
        DebugOptionsRow.offColour,
      );
      expect(
        optionColour(tester, 'debugHealAllUnits'),
        DebugOptionsRow.offColour,
      );
      expect(optionColour(tester, 'debugCredits'), DebugOptionsRow.offColour);
    });
  });

  group('(b) the test battle', () {
    testWidgets('it opens, and changes nothing', (tester) async {
      final progress = CampaignProgress();
      await progress.load();
      final gameState = GameState.newCampaign();
      final dayBefore = gameState.day;
      final goldBefore = gameState.gold;
      final rosterBefore = Map<UnitType, int>.of(gameState.roster);

      DebugMode.turnOn();
      await pumpBase(tester, gameState: gameState);

      await tapOption(tester, 'debugTestBattle');
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(BattleScreen), findsOneWidget);
      final battle = tester
          .widget<BattleScreen>(find.byType(BattleScreen))
          .battle;
      expect(battle.units, isNotEmpty);
      expect(gameState.day, dayBefore);
      expect(gameState.gold, goldBefore);
      expect(gameState.roster, rosterBefore);
      expect(progress.isUnlocked(2), isFalse);
    });
  });

  group('(c) fully heal all units', () {
    testWidgets('it puts every unit back to full health', (tester) async {
      final gameState = GameState.newCampaign();
      gameState.armyUnits.first.healthPercent = 40;
      expect(gameState.armyUnits.any((unit) => !unit.isFullHealth), isTrue);

      DebugMode.turnOn();
      await pumpBase(tester, gameState: gameState);

      await tapOption(tester, 'debugHealAllUnits');

      expect(gameState.armyUnits.every((unit) => unit.isFullHealth), isTrue);
      expect(
        find.text(GameStrings.unitsHealed.fill(<Object?>[1])),
        findsOneWidget,
      );
    });

    testWidgets('and says there is nothing to heal when nobody is hurt', (
      tester,
    ) async {
      final gameState = GameState.newCampaign();
      expect(gameState.armyUnits.every((unit) => unit.isFullHealth), isTrue);

      DebugMode.turnOn();
      await pumpBase(tester, gameState: gameState);

      await tapOption(tester, 'debugHealAllUnits');

      expect(find.text(GameStrings.nothingToHeal.text), findsOneWidget);
    });
  });

  group('(d) Credits', () {
    testWidgets('it plays the credit roll', (tester) async {
      DebugMode.turnOn();
      await pumpBase(tester);

      await tapOption(tester, 'debugCredits');

      expect(find.byType(CreditRollScreen), findsOneWidget);
    });

    testWidgets('and comes back to the screen it was started from when the '
        'roll ends, not to the Game Over screen', (tester) async {
      DebugMode.turnOn();
      await pumpBase(tester);

      await tapOption(tester, 'debugCredits');
      expect(find.byType(CreditRollScreen), findsOneWidget);

      await tester.pump(CreditRollScreen.rollSeconds);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(CreditRollScreen), findsNothing);
      expect(find.byType(GameOverScreen), findsNothing, reason: 'debug roll');
      expect(find.byType(BaseScreen), findsOneWidget);
    });

    testWidgets('holding a finger down for three seconds skips it, back to '
        'the base', (tester) async {
      DebugMode.turnOn();
      await pumpBase(tester);
      await tapOption(tester, 'debugCredits');
      expect(find.byType(CreditRollScreen), findsOneWidget);

      final hold = await tester.startGesture(const Offset(400, 200));
      await tester.pump(CreditRollScreen.holdToSkip);
      await hold.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(CreditRollScreen), findsNothing);
      expect(find.byType(GameOverScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });

    testWidgets('letting go early does not skip it', (tester) async {
      DebugMode.turnOn();
      await pumpBase(tester);
      await tapOption(tester, 'debugCredits');

      final hold = await tester.startGesture(const Offset(400, 200));
      await tester.pump(CreditRollScreen.holdToSkip - oneSecond);
      await hold.up();
      await tester.pump(oneSecond * 2);

      expect(
        find.byType(CreditRollScreen),
        findsOneWidget,
        reason: 'the roll carries on',
      );

      final again = await tester.startGesture(const Offset(400, 200));
      await tester.pump(CreditRollScreen.holdToSkip);
      await again.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(CreditRollScreen), findsNothing);
    });

    testWidgets('the roll says nothing about the hold', (tester) async {
      DebugMode.turnOn();
      await pumpBase(tester);
      await tapOption(tester, 'debugCredits');

      final texts = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(CreditRollScreen),
              matching: find.byType(Text),
            ),
          )
          .map((text) => text.data)
          .toList();
      expect(texts, <String?>[
        GameStrings.creditStory.text,
        GameStrings.creditDesigner.text,
        GameStrings.creditDeveloper.text,
        GameStrings.creditThanks.text,
        GameStrings.creditThanksForPlaying.text,
      ]);
    });
  });

  group('turning Debug Mode off takes the options with it', () {
    testWidgets('the row goes, and the gold numbers go back off', (
      tester,
    ) async {
      DebugMode.turnOn();
      await pumpBase(tester);
      expect(debugShowGoldNumbers, isTrue);
      expect(find.byType(DebugOptionsRow), findsOneWidget);

      DebugMode.turnOff();
      await tester.pump();

      expect(DebugMode.isOn.value, isFalse);
      expect(debugShowGoldNumbers, isFalse, reason: 'its effect is undone');
      expect(find.byType(DebugOptionsRow), findsNothing);
      expect(find.byKey(const Key('debugShowGoldNumbers')), findsNothing);
      expect(find.byKey(const Key('debugTestBattle')), findsNothing);
      expect(find.byKey(const Key('debugHealAllUnits')), findsNothing);
      expect(find.byKey(const Key('debugCredits')), findsNothing);
    });

    testWidgets('even if the gold numbers had been switched off by hand', (
      tester,
    ) async {
      DebugMode.turnOn();
      await pumpBase(tester);
      await tapOption(tester, 'debugShowGoldNumbers');
      expect(debugShowGoldNumbers, isFalse);

      DebugMode.turnOff();
      await tester.pump();

      expect(debugShowGoldNumbers, isFalse);
    });
  });
}

const Duration oneSecond = Duration(seconds: 1);
