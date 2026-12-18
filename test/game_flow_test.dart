import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/attack_result.dart';
import 'package:flutter/services.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/battle/default_formation.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/credit_roll_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/screens/earn_gold_screen.dart';
import 'package:nha_hau_le/screens/game_over_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/raise_army_screen.dart';
import 'package:nha_hau_le/screens/victory_screen.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/state/campaign_two_ai.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/ai_attack_warning_dialog.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/retreat_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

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

Future<void> pressRetreatButton(WidgetTester tester, IconData icon) async {
  await tester.tap(find.byIcon(icon));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

BattleUnit playerUnit(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
  health: health,
);

BattleUnit enemyUnit(UnitType type, Offset at, {double? health}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
  health: health,
);

Future<({GameState gameState, CampaignProgress progress})> pumpIntoOwnAttack(
  WidgetTester tester, {
  required BattleState battle,
  required AttackResult result,
  int campaign = 1,
}) async {
  await useLandscapeScreen(tester);
  currentCampaign = campaign;
  final progress = CampaignProgress();
  await progress.load();
  final gameState = GameState.newCampaign(campaign: campaign);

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
          BaseScreen(gameState: gameState, progress: progress),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(BaseScreen), findsOneWidget);

  navigator.push(
    BattleScreen.route(
      battle: battle,
      progress: progress,
      gameState: gameState,
      attackResult: result,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(BattleScreen), findsOneWidget);

  return (gameState: gameState, progress: progress);
}

BattleState almostWon({int campaign = 1}) => BattleState(
  units: <BattleUnit>[
    playerUnit(UnitType.infantry, const Offset(100, 150)),
    enemyUnit(UnitType.infantry, const Offset(120, 150), health: 1),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

BattleState almostLost({int campaign = 1}) => BattleState(
  units: <BattleUnit>[
    playerUnit(UnitType.infantry, const Offset(100, 150)),
    enemyUnit(UnitType.archer, const Offset(900, 150)),
  ],
  startingSeconds: 2,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

BattleState stillBeingFought({int campaign = 1}) => BattleState(
  units: <BattleUnit>[
    for (var i = 0; i < 8; i++)
      playerUnit(UnitType.infantry, Offset(100, 100 + i * 8)),
    enemyUnit(UnitType.archer, const Offset(900, 150)),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

GameState gameStateOnScreen(WidgetTester tester) =>
    tester.widget<BaseScreen>(find.byType(BaseScreen)).gameState;

Future<void> rollTheCreditsOut(WidgetTester tester) async {
  await tester.pump(CreditRollScreen.rollSeconds);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> waitOutTheDayCard(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(DayTransitionScreen.visibleFor);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 400));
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

  group('1. a DEFEAT in an attack of the player\'s own ends the day', () {
    testWidgets('the day moves on and the card is shown on the way home', (
      tester,
    ) async {
      final result = AttackResult();
      final battle = almostLost();
      final game = await pumpIntoOwnAttack(
        tester,
        battle: battle,
        result: result,
      );
      expect(game.gameState.day, 1);

      await tester.pump(const Duration(seconds: 3));
      expect(battle.playerWon, isFalse);
      expect(battle.isOver, isTrue);
      expect(result.ending, AttackEnding.defeat);
      expect(result.endsTheDay, isTrue);
      expect(game.gameState.day, 2, reason: 'the attack spent the day');

      await tester.tap(find.text(BattleResultPanel.defeatButtonLabel));
      await waitOutTheDayCard(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[2])),
        findsOneWidget,
      );
    });

    testWidgets('and the Earn Gold attempts are refilled with the new day', (
      tester,
    ) async {
      final result = AttackResult();
      final battle = almostLost();
      final game = await pumpIntoOwnAttack(
        tester,
        battle: battle,
        result: result,
      );
      game.gameState.useEarnGoldAttempt();
      game.gameState.useEarnGoldAttempt();
      expect(game.gameState.canEarnGold, isFalse);

      await tester.pump(const Duration(seconds: 3));

      expect(
        game.gameState.earnGoldAttemptsLeft,
        GameState.earnGoldAttemptsPerDay,
      );
    });
  });

  group('2. a RETREAT does not end the day', () {
    testWidgets('the day stays, and the flag is written down', (tester) async {
      final result = AttackResult();
      final game = await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );

      await pressDeviceBack(tester);
      expect(find.byType(RetreatDialog), findsOneWidget);
      await pressRetreatButton(tester, Icons.check);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(result.ending, AttackEnding.retreat);
      expect(result.endsTheDay, isFalse);
      expect(game.gameState.day, 1, reason: 'the day is still the player\'s');
      expect(gameStateOnScreen(tester).hasRetreatedToday, isTrue);
      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[1])),
        findsOneWidget,
      );
    });

    testWidgets('Earn Gold still opens while an attempt is left', (
      tester,
    ) async {
      final result = AttackResult();
      final game = await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );
      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);
      expect(game.gameState.canEarnGold, isTrue);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.earnGold.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(EarnGoldScreen), findsOneWidget);
    });

    testWidgets('and says no once the attempts are gone, as it always did', (
      tester,
    ) async {
      final result = AttackResult();
      final game = await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );
      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);
      game.gameState.useEarnGoldAttempt();
      game.gameState.useEarnGoldAttempt();
      await tester.pump();

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.earnGold.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(EarnGoldScreen), findsNothing);
      expect(
        find.text(GameStrings.noEarnGoldAttemptsLeft.text),
        findsOneWidget,
      );
    });

    testWidgets('Raise Army still opens', (tester) async {
      final result = AttackResult();
      await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );
      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.raiseArmy.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RaiseArmyScreen), findsOneWidget);
    });

    testWidgets('and End Turn still ends the turn', (tester) async {
      final result = AttackResult();
      final game = await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );
      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.endTurn.text),
      );
      await waitOutTheDayCard(tester);

      expect(game.gameState.day, 2);
      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[2])),
        findsOneWidget,
      );
    });
  });

  group('3. Launch Attack after a retreat is refused with a message', () {
    testWidgets('the message is shown and no battle starts', (tester) async {
      final result = AttackResult();
      await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );
      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(GameStrings.armyExhausted.text), findsOneWidget);
      expect(find.byType(DeploymentScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });

    testWidgets('the button is still there to tap, it is not hidden', (
      tester,
    ) async {
      final result = AttackResult();
      await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );
      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);

      expect(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
        findsOneWidget,
        reason: 'visible, and it answers when tapped',
      );
    });

    testWidgets('the message is the black box, and it goes away by itself', (
      tester,
    ) async {
      final result = AttackResult();
      await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );
      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final bar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(bar.backgroundColor, const Color(0xFF000000));
      expect(bar.duration, const Duration(seconds: 2));

      await tester.pump(const Duration(seconds: 3));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(GameStrings.armyExhausted.text), findsNothing);
    });

    testWidgets('the flag resets on the next day, so the button works again', (
      tester,
    ) async {
      final result = AttackResult();
      final game = await pumpIntoOwnAttack(
        tester,
        battle: stillBeingFought(),
        result: result,
      );
      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);
      expect(game.gameState.hasRetreatedToday, isTrue);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.endTurn.text),
      );
      await waitOutTheDayCard(tester);
      expect(game.gameState.hasRetreatedToday, isFalse);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text(GameStrings.armyExhausted.text), findsNothing);
      expect(find.text(GameStrings.confirm.text), findsOneWidget);
    });

    test('and the flag is cleared by the day, in the state itself', () {
      final game = GameState();
      expect(game.hasRetreatedToday, isFalse);
      game.noteRetreat();
      expect(game.hasRetreatedToday, isTrue);
      game.advanceToNextDay();
      expect(game.hasRetreatedToday, isFalse);
    });
  });

  group('4. an offensive VICTORY ends the day and goes to Campaign Select', () {
    testWidgets('the day moves on and the player lands on the circles', (
      tester,
    ) async {
      final result = AttackResult();
      final battle = almostWon();
      final game = await pumpIntoOwnAttack(
        tester,
        battle: battle,
        result: result,
      );

      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);
      expect(result.ending, AttackEnding.victory);
      expect(game.gameState.day, 2, reason: 'a win spends the day too');

      await tapVictoryScreen(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(BattleScreen), findsNothing);
      expect(find.byType(BaseScreen), findsNothing);
      expect(game.progress.isUnlocked(2), isTrue);
    });
  });

  group('5. a defensive VICTORY goes back to the base', () {
    testWidgets('the siege is beaten off and the base is still there', (
      tester,
    ) async {
      playerBattleRole = BattleRole.defense;
      final battle = BattleState(
        units: <BattleUnit>[
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.infantry,
            side: BattleRole.defense,
            position: const Offset(300, 176),
          ),
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.infantry,
            side: BattleRole.offense,
            position: const Offset(320, 176),
            health: 1,
          ),
        ],
        startingSeconds: 300,
        playerSide: BattleRole.defense,
        campaign: 1,
        random: const FixedRandom(doubleValue: 1),
      );
      final game = await pumpIntoOwnAttack(
        tester,
        battle: battle,
        result: AttackResult(),
      );

      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);

      await tapVictoryScreen(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(find.byType(CampaignSelectScreen), findsNothing);
      expect(
        game.gameState.day,
        1,
        reason: 'the AI spent its turn, not the player',
      );
      expect(
        game.progress.isUnlocked(2),
        isFalse,
        reason: 'beating a siege off finishes no campaign',
      );
    });
  });

  group('6. the victory screen itself', () {
    testWidgets('it says the two lines and nothing else', (tester) async {
      var continued = 0;
      await tester.pumpWidget(
        MaterialApp(home: VictoryScreen(onContinue: () => continued++)),
      );

      expect(find.text(GameStrings.victoryHeadline.text), findsOneWidget);
      expect(
        find.text(GameStrings.pressAnywhereToContinue.text),
        findsOneWidget,
      );
      expect(find.byType(ElevatedButton), findsNothing);
      expect(find.byType(TextButton), findsNothing);
      expect(find.byType(Image), findsNothing, reason: 'no extra art');
    });

    testWidgets('a tap anywhere continues, including the empty corner', (
      tester,
    ) async {
      var continued = 0;
      await tester.pumpWidget(
        MaterialApp(home: VictoryScreen(onContinue: () => continued++)),
      );

      await tester.tapAt(const Offset(30, 30));
      await tester.pump();

      expect(continued, 1);
    });

    test('both languages are written down for it', () {
      expect(GameStrings.victoryHeadline.en, 'Victory!');
      expect(
        GameStrings.pressAnywhereToContinue.en,
        'Press anywhere to continue',
      );
      expect(GameStrings.victoryHeadline.vi, isNotEmpty);
      expect(GameStrings.pressAnywhereToContinue.vi, isNotEmpty);
    });
  });

  group('7. the warning popup before an AI attack', () {
    Future<({GameState gameState, CampaignTwoAi ai})> pumpCampaignTwo(
      WidgetTester tester,
    ) async {
      await useLandscapeScreen(tester);
      currentCampaign = 2;
      final gameState = GameState.newCampaign(campaign: 2);
      final ai = CampaignTwoAi();
      await tester.pumpWidget(
        MaterialApp(
          home: BaseScreen(gameState: gameState, ai: ai),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return (gameState: gameState, ai: ai);
    }

    Future<void> endTurn(WidgetTester tester) async {
      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.endTurn.text),
      );
      await waitOutTheDayCard(tester);
    }

    testWidgets('it comes up on the attack day, before the deployment screen', (
      tester,
    ) async {
      final game = await pumpCampaignTwo(tester);
      expect(find.byType(AiAttackWarningDialog), findsNothing);

      await endTurn(tester);
      expect(find.byType(AiAttackWarningDialog), findsNothing);
      await endTurn(tester);

      expect(game.gameState.day, campaignTwoFirstAttackDay);
      expect(find.byType(AiAttackWarningDialog), findsOneWidget);
      expect(find.text(GameStrings.enemyIsAttacking.text), findsOneWidget);
      expect(
        find.byType(DeploymentScreen),
        findsNothing,
        reason: 'the warning comes FIRST',
      );
    });

    testWidgets('it has a picture placeholder and one OK button', (
      tester,
    ) async {
      await pumpCampaignTwo(tester);
      await endTurn(tester);
      await endTurn(tester);

      expect(find.byType(AiAttackWarningDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AiAttackWarningDialog),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(ElevatedButton, GameStrings.ok.text),
        findsOneWidget,
      );
    });

    testWidgets('OK starts the battle', (tester) async {
      await pumpCampaignTwo(tester);
      await endTurn(tester);
      await endTurn(tester);

      await dismissAiAttackWarning(tester);

      expect(find.byType(AiAttackWarningDialog), findsNothing);
      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(playerIsDefending, isTrue);
    });

    Future<void> beatOffTheSiege(WidgetTester tester) async {
      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final battle = tester
          .widget<BattleScreen>(find.byType(BattleScreen))
          .battle;
      for (final attacker
          in battle.units
              .where((unit) => unit.side == BattleRole.offense)
              .toList()) {
        attacker.health = 0;
      }
      battle.tick(0.016);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tapVictoryScreen(tester);
    }

    testWidgets('and it comes up before EACH attack, not only the first', (
      tester,
    ) async {
      final game = await pumpCampaignTwo(tester);

      await endTurn(tester);
      await endTurn(tester);
      expect(game.gameState.day, campaignTwoFirstAttackDay);
      expect(find.byType(AiAttackWarningDialog), findsOneWidget);
      await dismissAiAttackWarning(tester);
      await beatOffTheSiege(tester);
      expect(find.byType(BaseScreen), findsOneWidget);

      for (var day = 4; day <= 6; day++) {
        await endTurn(tester);
        expect(
          find.byType(AiAttackWarningDialog),
          findsNothing,
          reason: 'day $day is quiet',
        );
      }

      await endTurn(tester);

      expect(
        game.gameState.day,
        campaignTwoFirstAttackDay + campaignTwoDaysBetweenAttacks,
      );
      expect(find.byType(AiAttackWarningDialog), findsOneWidget);
      expect(find.text(GameStrings.enemyIsAttacking.text), findsOneWidget);
    });

    test('both languages are written down for it', () {
      expect(
        GameStrings.enemyIsAttacking.en,
        'Your Majesty! The enemy is attacking us!',
      );
      expect(GameStrings.enemyIsAttacking.vi, isNotEmpty);
      expect(GameStrings.ok.en, 'OK');
    });
  });

  group('9. a 13th unit and beyond start in reserve', () {
    List<ArmyGroup> armyOf(Map<UnitType, int> counts) => <ArmyGroup>[
      for (final entry in counts.entries)
        ArmyGroup(unit: entry.key, quantity: entry.value),
    ];

    test('the cap is 12, and the rest wait', () {
      final state = DeploymentState.fromArmy(
        army: armyOf(<UnitType, int>{
          UnitType.infantry: 6,
          UnitType.archer: 6,
          UnitType.cavalry: 3,
        }),
        role: BattleRole.offense,
      );

      expect(deploymentUnitCap, 12);
      expect(state.deployed, hasLength(deploymentUnitCap));
      expect(state.reserve, hasLength(3));
    });

    test('exactly 12 leaves nobody in reserve', () {
      final state = DeploymentState.fromArmy(
        army: armyOf(<UnitType, int>{
          UnitType.infantry: 4,
          UnitType.archer: 4,
          UnitType.cavalry: 4,
        }),
        role: BattleRole.offense,
      );

      expect(state.deployed, hasLength(12));
      expect(state.reserve, isEmpty);
    });

    test('the 13th unit onward waits, one at a time', () {
      for (var extra = 1; extra <= 4; extra++) {
        final state = DeploymentState.fromArmy(
          army: armyOf(<UnitType, int>{
            UnitType.infantry: deploymentUnitCap + extra,
          }),
          role: BattleRole.offense,
        );
        expect(state.deployed, hasLength(deploymentUnitCap));
        expect(state.reserve, hasLength(extra), reason: '$extra over the cap');
      }
    });

    test('campaign 2 day 23 opens with its 13th unit in reserve', () {
      final ai = CampaignTwoAi();
      for (var day = 1; day <= 23; day++) {
        ai.startDay(day, playerUnits: 1);
      }
      final marching = ai.attackForce;
      final unitsMarching = marching.fold<int>(
        0,
        (total, group) => total + group.quantity,
      );
      expect(
        unitsMarching,
        greaterThan(deploymentUnitCap),
        reason: 'day 23 wants more than 12 slots',
      );

      final state = DeploymentState.fromArmy(
        army: marching,
        role: BattleRole.offense,
      );
      expect(state.slotsUsed, deploymentUnitCap);
      expect(state.isFull, isTrue);
      expect(
        state.reserve,
        isNotEmpty,
        reason: 'everything over the cap waits, and none of it is lost',
      );
      expect(state.hasReserveChoice, isTrue);
      expect(
        state.deployed.length + state.reserve.length,
        marching.fold<int>(0, (total, group) => total + group.quantity),
        reason: 'every unit is either on the field or in the reserve',
      );
    });

    test('the default formation itself never fields more than the cap', () {
      var nextId = 0;
      final units = <FieldUnit>[
        for (var i = 0; i < 5; i++)
          FieldUnit(id: nextId++, type: UnitType.infantry),
        for (var i = 0; i < 5; i++)
          FieldUnit(id: nextId++, type: UnitType.archer),
        for (var i = 0; i < 5; i++)
          FieldUnit(id: nextId++, type: UnitType.cavalry),
      ];

      DefaultFormation.apply(units, BattleRole.offense);

      expect(
        units.where((unit) => unit.isDeployed),
        hasLength(deploymentUnitCap),
      );
      expect(units.where((unit) => !unit.isDeployed), hasLength(3));
    });
  });

  group('10. the credit roll', () {
    testWidgets('it plays after winning the attack in the FINAL campaign', (
      tester,
    ) async {
      final result = AttackResult();
      final battle = almostWon(campaign: CampaignProgress.finalCampaign);
      await pumpIntoOwnAttack(
        tester,
        battle: battle,
        result: result,
        campaign: CampaignProgress.finalCampaign,
      );

      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);

      await tapVictoryScreen(tester);

      expect(find.byType(CreditRollScreen), findsOneWidget);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('and NOT after winning an earlier campaign', (tester) async {
      final result = AttackResult();
      final battle = almostWon();
      await pumpIntoOwnAttack(tester, battle: battle, result: result);

      await tester.pump(const Duration(seconds: 2));
      await tapVictoryScreen(tester);

      expect(find.byType(CreditRollScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsOneWidget);
    });

    testWidgets('every line is there, in the order they are read', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: CreditRollScreen(onFinished: () {})),
      );
      await tester.pump();

      final lines = <String>[
        GameStrings.creditStory.text,
        GameStrings.creditDesigner.text,
        GameStrings.creditDeveloper.text,
        GameStrings.creditThanks.text,
        GameStrings.creditThanksForPlaying.text,
      ];
      for (final line in lines) {
        expect(find.text(line), findsOneWidget, reason: line);
      }

      final tops = <double>[
        for (final line in lines) tester.getTopLeft(find.text(line)).dy,
      ];
      for (var i = 1; i < tops.length; i++) {
        expect(
          tops[i],
          greaterThan(tops[i - 1]),
          reason: '${lines[i]} comes after ${lines[i - 1]}',
        );
      }
    });

    testWidgets('the writing climbs the screen as it rolls', (tester) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: CreditRollScreen(onFinished: () {})),
      );
      await tester.pump();
      final storyAt = tester
          .getTopLeft(find.text(GameStrings.creditStory.text))
          .dy;

      await tester.pump(const Duration(seconds: 8));

      expect(
        tester.getTopLeft(find.text(GameStrings.creditStory.text)).dy,
        lessThan(storyAt),
        reason: 'bottom to top, like movie credits',
      );
    });

    testWidgets('two backgrounds, and the second takes over after the story', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: CreditRollScreen(onFinished: () {})),
      );
      await tester.pump();

      String backgroundNow() =>
          (tester.widget<Image>(find.byType(Image).first).image as AssetImage)
              .assetName;

      expect(backgroundNow(), contains('credits_story_background'));

      await tester.pump(
        CreditRollScreen.rollSeconds * CreditRollScreen.backgroundSwapAt +
            const Duration(seconds: 1),
      );

      expect(backgroundNow(), contains('credits_names_background'));
    });

    testWidgets('when the last line has gone, the Game Over screen is next', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: CreditRollScreen()));
      await tester.pump();
      expect(find.byType(GameOverScreen), findsNothing);

      await rollTheCreditsOut(tester);

      expect(find.byType(GameOverScreen), findsOneWidget);
      expect(find.byType(CreditRollScreen), findsNothing);
      expect(find.text(GameStrings.gameOverHeadline.text), findsOneWidget);
    });

    testWidgets('and that Game Over goes on to the title screen', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: CreditRollScreen()));
      await tester.pump();
      await rollTheCreditsOut(tester);
      expect(find.byType(GameOverScreen), findsOneWidget);

      await tester.tapAt(const Offset(40, 40));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.byType(GameOverScreen), findsNothing);
    });

    test('the story is about 40 words, in both languages', () {
      for (final words in <String>[
        GameStrings.creditStory.vi,
        GameStrings.creditStory.en,
      ]) {
        final count = words.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
        expect(count.length, inInclusiveRange(30, 55), reason: words);
      }
    });

    test('the names and thank-yous say what was asked', () {
      expect(GameStrings.creditDesigner.en, 'Designer - Kao Hớn Tinh');
      expect(GameStrings.creditDeveloper.en, 'Developer - Kao Hớn Tinh');
      expect(
        GameStrings.creditThanks.en,
        'Special thank you to Trần Chí Nguyên, Trịnh An Thành, Nguyễn Quốc '
        'Thái, & '
        'Claude for making this video game possible.',
      );
      expect(
        GameStrings.creditThanksForPlaying.en,
        'And special thank you for playing!',
      );
    });
  });

  group('the strings file', () {
    test('Vietnamese is the default, and every key has both languages', () {
      expect(currentLanguage, GameLanguage.vietnamese);
      expect(GameStrings.byKey, isNotEmpty);
      for (final entry in GameStrings.byKey.entries) {
        expect(entry.value.vi, isNotEmpty, reason: '${entry.key} vi');
        expect(entry.value.en, isNotEmpty, reason: '${entry.key} en');
        expect(
          entry.value.text,
          entry.value.vi,
          reason: '${entry.key} reads Vietnamese by default',
        );
      }
    });

    test('a string can be asked for in either language on purpose', () {
      expect(
        GameStrings.victoryHeadline.inLanguage(GameLanguage.english),
        'Victory!',
      );
      expect(
        GameStrings.victoryHeadline.inLanguage(GameLanguage.vietnamese),
        GameStrings.victoryHeadline.vi,
      );
    });
  });
}
