import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/screens/earn_gold_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/raise_army_screen.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/state/campaign_two_ai.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';
import 'package:nha_hau_le/widgets/campaign_circle.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

Future<CampaignProgress> progressWith(List<int> won) async {
  final progress = CampaignProgress();
  await progress.load();
  for (final campaign in won) {
    await progress.recordVictory(campaign);
  }
  return progress;
}

CampaignCircle circleFor(WidgetTester tester, int campaign) => tester
    .widgetList<CampaignCircle>(find.byType(CampaignCircle))
    .firstWhere((circle) => circle.campaign == campaign);

Future<void> tapCircle(WidgetTester tester, int campaign) async {
  await tester.tap(
    find.descendant(
      of: find.byWidget(circleFor(tester, campaign)),
      matching: find.byType(Container),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<CampaignProgress> pumpSelect(
  WidgetTester tester, {
  List<int> won = const <int>[],
}) async {
  await useLandscapeScreen(tester);
  final progress = await progressWith(won);

  await tester.pumpWidget(
    MaterialApp(
      initialRoute: CampaignSelectScreen.routeName,
      onGenerateRoute: (settings) =>
          CampaignSelectScreen.route(progress: progress),
    ),
  );
  await tester.pumpAndSettle();
  return progress;
}

CampaignTwoAi aiOf(BaseScreen base) => base.ai! as CampaignTwoAi;

int aiIncomeSoFar(CampaignTwoAi ai) => ai.gold + totalPriceOf(ai.homeRoster);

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

Future<void> beatOffTheSiege(WidgetTester tester) async {
  await tester.tap(find.text(GameStrings.startBattle.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  final battle = tester.widget<BattleScreen>(find.byType(BattleScreen)).battle;

  for (final attacker
      in battle.units
          .where((unit) => unit.side == BattleRole.offense)
          .toList()) {
    attacker.health = 0;
  }
  battle.tick(0.016);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(battle.playerWon, isTrue, reason: 'the siege was beaten off');

  await tapVictoryScreen(tester);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  expect(find.byType(BaseScreen), findsOneWidget);
}

BaseScreen baseOnScreen(WidgetTester tester) =>
    tester.widget<BaseScreen>(find.byType(BaseScreen));

Future<void> endTurn(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(GameButton, GameStrings.endTurn.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(DayTransitionScreen.visibleFor);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 400));
  await dismissAiAttackWarning(tester);
}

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

BattleState offensiveAlmostWon(int campaign) => BattleState(
  units: <BattleUnit>[
    unitOn(BattleRole.offense, UnitType.infantry, const Offset(300, 176)),
    unitOn(
      BattleRole.defense,
      UnitType.infantry,
      const Offset(320, 176),
      health: 1,
    ),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.offense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

BattleState defensiveAlmostWon(int campaign) => BattleState(
  units: <BattleUnit>[
    unitOn(BattleRole.defense, UnitType.infantry, const Offset(300, 176)),
    unitOn(
      BattleRole.offense,
      UnitType.infantry,
      const Offset(320, 176),
      health: 1,
    ),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.defense,
  campaign: campaign,
  random: const FixedRandom(doubleValue: 1),
);

BattleState defensiveAlmostLost(int campaign) => BattleState(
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

Future<CampaignProgress> pumpStackIntoBattle(
  WidgetTester tester, {
  required BattleState battle,
  required int campaign,
  List<int> won = const <int>[],
  bool defending = false,
}) async {
  final progress = await pumpSelect(tester, won: won);
  await tapCircle(tester, campaign);
  expect(find.byType(BaseScreen), findsOneWidget);
  expect(currentCampaign, campaign);

  playerBattleRole = defending ? BattleRole.defense : BattleRole.offense;

  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.push(BattleScreen.route(battle: battle, progress: progress));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return progress;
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

  group('1. campaign 2 unlocks on a campaign 1 win, and not before', () {
    testWidgets('a fresh install has it locked, with a reason shown', (
      tester,
    ) async {
      final progress = await pumpSelect(tester);

      expect(progress.isUnlocked(1), isTrue);
      expect(progress.isUnlocked(2), isFalse);
      expect(circleFor(tester, 2).isUnlocked, isFalse);
      expect(find.text(CampaignSelectScreen.lockedHintFor(2)), findsOneWidget);
    });

    testWidgets('a locked circle cannot be tapped into a campaign', (
      tester,
    ) async {
      await pumpSelect(tester);

      await tapCircle(tester, 2);

      expect(find.byType(BaseScreen), findsNothing);
      expect(currentCampaign, 1, reason: 'the campaign was never switched');
    });

    testWidgets('an OFFENSIVE campaign 1 victory unlocks it', (tester) async {
      final battle = offensiveAlmostWon(1);
      final progress = await pumpStackIntoBattle(
        tester,
        battle: battle,
        campaign: 1,
      );

      await tester.pump(const Duration(seconds: 2));

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.playerWon, isTrue);
      expect(progress.hasWon(1), isTrue);
      expect(progress.isUnlocked(2), isTrue);
    });

    testWidgets('a DEFENSIVE campaign 1 victory does NOT unlock it', (
      tester,
    ) async {
      final battle = defensiveAlmostWon(1);
      final progress = await pumpStackIntoBattle(
        tester,
        battle: battle,
        campaign: 1,
        defending: true,
      );

      await tester.pump(const Duration(seconds: 2));

      expect(battle.playerWon, isTrue, reason: 'the siege was beaten off');
      expect(progress.hasWon(1), isFalse);
      expect(progress.isUnlocked(2), isFalse);
    });

    testWidgets('a campaign 1 defeat unlocks nothing', (tester) async {
      final battle = BattleState(
        units: <BattleUnit>[
          unitOn(BattleRole.defense, UnitType.infantry, const Offset(320, 176)),
        ],
        startingSeconds: 1,
        playerSide: BattleRole.offense,
        campaign: 1,
      );
      final progress = await pumpStackIntoBattle(
        tester,
        battle: battle,
        campaign: 1,
      );

      await tester.pump(const Duration(seconds: 2));

      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      expect(progress.isUnlocked(2), isFalse);
    });
  });

  group('2. picking campaign 2 starts a fresh, independent day 1', () {
    testWidgets('its circle opens a base screen on campaign 2', (tester) async {
      await pumpSelect(tester, won: <int>[1]);
      expect(circleFor(tester, 2).isUnlocked, isTrue);

      await tapCircle(tester, 2);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(
        currentCampaign,
        2,
        reason: 'the one line the map, castle, clock and timers all read',
      );
    });

    testWidgets('day 1, 200 gold and 1 Archer, with an AI behind it', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);

      await tapCircle(tester, 2);
      final base = baseOnScreen(tester);

      expect(base.gameState.day, 1);
      expect(base.gameState.gold, GameState.startingGold);
      expect(base.gameState.countOf(UnitType.archer), 1);
      expect(base.gameState.totalUnits, 1);
      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[1])),
        findsOneWidget,
      );
      expect(
        find.text(GameStrings.goldOwned.fill(<Object?>[200])),
        findsOneWidget,
      );

      expect(base.ai, isNotNull);
      expect(base.ai!.dayLastTaken, 1);
      expect(aiIncomeSoFar(aiOf(base)), campaignTwoDailyGold);
    });

    testWidgets('campaign 1 gets no AI, so nothing besieges the player', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);

      await tapCircle(tester, 1);

      expect(baseOnScreen(tester).ai, isNull);
      expect(campaignWithScheduledAttacks, 2);
    });

    test("campaign 2's own numbers are what the game reads on campaign 2", () {
      currentCampaign = 2;

      expect(mapStretchFor(2).width, 2.0);
      expect(mapStretchFor(2).height, 1.2);
      expect(BattleField.size.width, originalMapSize.width * 2);
      expect(BattleField.size.height, originalMapSize.height * 1.2);
      expect(BattleField.size.width, isNot(mapSizeFor(1).width));

      expect(enemyCastleFor(2), campaignTwoCastle);
      expect(campaignTwoCastle.rings, hasLength(1));
      expect(campaignTwoCastle.rings.single.gates, hasLength(1));
      expect(campaignTwoCastle.rings.single.stairways, hasLength(2));
      final share = campaignTwoCastle.areaFractionOf(mapSizeFor(2));
      expect(share, greaterThanOrEqualTo(0.27));
      expect(share, lessThanOrEqualTo(0.33));

      expect(campaignTimerMultiplier(2), defaultCampaignTimerMultiplier);
      expect(tapTargetLifeSeconds(2), baseTargetLifeSeconds);
      expect(tapTargetLifeSeconds(2), lessThan(tapTargetLifeSeconds(1)));

      expect(reactionDelaySecondsFor(2), closeTo(1.1111, 0.0001));
      expect(reactionDelaySecondsFor(2), lessThan(reactionDelaySecondsFor(1)));
    });

    testWidgets('nothing campaign 1 ended with is carried into campaign 2', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);

      await tapCircle(tester, 1);
      final campaignOne = baseOnScreen(tester).gameState;
      campaignOne.addGold(50000);
      campaignOne.buyUnits(const <UnitType, int>{UnitType.cavalry: 3});
      await endTurn(tester);
      await endTurn(tester);
      expect(campaignOne.day, 3);

      await pressDeviceBack(tester);
      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      await tapCircle(tester, 2);

      final campaignTwo = baseOnScreen(tester).gameState;
      expect(
        campaignTwo,
        isNot(same(campaignOne)),
        reason: 'a campaign is a brand new state, not the old one reused',
      );
      expect(campaignTwo.day, 1);
      expect(campaignTwo.gold, GameState.startingGold);
      expect(campaignTwo.countOf(UnitType.cavalry), 0);
      expect(campaignTwo.totalUnits, 1, reason: 'the starting Archer alone');
      expect(
        campaignTwo.earnGoldAttemptsLeft,
        GameState.earnGoldAttemptsPerDay,
      );
      expect(campaignOne.day, 3);
    });

    testWidgets("campaign 1's cleared status survives playing campaign 2", (
      tester,
    ) async {
      final progress = await pumpSelect(tester, won: <int>[1]);

      await tapCircle(tester, 2);
      await endTurn(tester);
      await pressDeviceBack(tester);

      expect(progress.hasWon(1), isTrue);
      expect(progress.isUnlocked(2), isTrue);
      final nextRun = CampaignProgress();
      await nextRun.load();
      expect(nextRun.hasWon(1), isTrue);
      expect(nextRun.hasWon(2), isFalse);
    });

    testWidgets('a campaign always begins on offence', (tester) async {
      playerBattleRole = BattleRole.defense;
      await pumpSelect(tester, won: <int>[1]);

      await tapCircle(tester, 2);

      expect(playerBattleRole, BattleRole.offense);
      expect(playerIsDefending, isFalse);
    });
  });

  group('3. a full day cycle under campaign 2 rules', () {
    Future<BaseScreen> pumpIntoCampaignTwo(WidgetTester tester) async {
      await pumpSelect(tester, won: <int>[1]);
      await tapCircle(tester, 2);
      return baseOnScreen(tester);
    }

    testWidgets(
      'Earn Gold opens, spends an attempt and uses the default speed',
      (tester) async {
        final base = await pumpIntoCampaignTwo(tester);
        expect(base.gameState.earnGoldAttemptsLeft, 2);

        await tester.tap(
          find.widgetWithText(GameButton, GameStrings.earnGold.text),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byType(EarnGoldScreen), findsOneWidget);
        expect(base.gameState.earnGoldAttemptsLeft, 1);
        expect(tapTargetLifeSeconds(currentCampaign), baseTargetLifeSeconds);
      },
    );

    testWidgets('Raise Army opens on the campaign 2 purse', (tester) async {
      final base = await pumpIntoCampaignTwo(tester);
      base.gameState.addGold(2000);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.raiseArmy.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RaiseArmyScreen), findsOneWidget);
      expect(
        find.text(GameStrings.goldOwned.fill(<Object?>[2200])),
        findsOneWidget,
      );

      base.gameState.buyUnits(const <UnitType, int>{UnitType.infantry: 2});
      expect(base.gameState.countOf(UnitType.infantry), 2);
      expect(base.gameState.gold, 200);
    });

    testWidgets('End Turn moves the day on, refills attempts and pays the AI', (
      tester,
    ) async {
      final base = await pumpIntoCampaignTwo(tester);
      base.gameState.useEarnGoldAttempt();
      base.gameState.useEarnGoldAttempt();
      expect(base.gameState.canEarnGold, isFalse);
      expect(aiIncomeSoFar(aiOf(base)), campaignTwoDailyGold);

      await endTurn(tester);

      expect(base.gameState.day, 2);
      expect(base.gameState.earnGoldAttemptsLeft, 2);
      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[2])),
        findsOneWidget,
      );
      expect(find.byType(BaseScreen), findsOneWidget);
      expect(base.ai!.dayLastTaken, 2);
      expect(aiIncomeSoFar(aiOf(base)), campaignTwoDailyGold * 2);
      expect(find.byType(DeploymentScreen), findsNothing);
    });
  });

  group('3b. Launch Attack under campaign 2 rules', () {
    testWidgets("the popup lists the AI's real army, not a placeholder", (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);
      await tapCircle(tester, 2);
      final base = baseOnScreen(tester);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(base.ai!.homeRoster, <UnitType, int>{
        UnitType.infantry: 2,
        UnitType.archer: 2,
        UnitType.ladder: 1,
      });
      expect(
        find.text(GameStrings.totalEnemyUnits.fill(<Object?>[5])),
        findsOneWidget,
      );
      expect(
        find.text(GameStrings.totalEnemyUnits.fill(<Object?>[12])),
        findsNothing,
      );
    });

    testWidgets("Confirm attacks campaign 2's castle on campaign 2's map", (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);
      await tapCircle(tester, 2);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await pressLaunchAttackButton(tester, Icons.check);

      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(playerIsDefending, isFalse);

      expect(BattleField.size.width, mapSizeFor(2).width);
      expect(BattleField.defenderCastle.design.name, campaignTwoCastle.name);
      expect(
        BattleField.defenderCastle.footprint.right,
        greaterThan(BattleField.whole.center.dx),
      );
      expect(attackerComesFrom, CastleSide.west);

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final battle = tester
          .widget<BattleScreen>(find.byType(BattleScreen))
          .battle;
      expect(battle.campaign, 2);
      expect(battle.playerSide, BattleRole.offense);
      expect(battle.captureSeconds, playerCaptureSeconds);
    });

    testWidgets('Cancel changes nothing and leaves the player at their base', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);
      await tapCircle(tester, 2);
      final base = baseOnScreen(tester);

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await pressLaunchAttackButton(tester, Icons.close);

      expect(find.byType(DeploymentScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
      expect(base.gameState.day, 1);
    });
  });

  group("4. the day 3 AI attack is fought on campaign 2's map", () {
    testWidgets('two End Turns open the siege, with the player defending', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);
      await tapCircle(tester, 2);
      final base = baseOnScreen(tester);

      await endTurn(tester);
      expect(find.byType(DeploymentScreen), findsNothing);
      await endTurn(tester);

      expect(base.gameState.day, 3);
      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(playerIsDefending, isTrue);
      expect(base.ai!.attacksLaunched, 1);
    });

    testWidgets("the field is campaign 2's map, not campaign 1's", (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);
      await tapCircle(tester, 2);
      await endTurn(tester);
      await endTurn(tester);
      expect(find.byType(DeploymentScreen), findsOneWidget);

      expect(BattleField.size.width, mapSizeFor(2).width);
      expect(BattleField.size.height, mapSizeFor(2).height);
      expect(BattleField.whole.width, originalMapSize.width * 2);
      expect(BattleField.whole.height, originalMapSize.height * 1.2);
      expect(BattleField.whole.width, isNot(mapSizeFor(1).width));

      final castle = BattleField.defenderCastle;
      expect(castle.design.name, contains(playerCastleDesign.name));
      expect(
        castle.design.name,
        contains('mirrored'),
        reason: "the player's own castle, turned round to face the besieger",
      );
      expect(
        castle.design.name,
        isNot(contains(campaignTwoCastle.name)),
        reason: "campaign 2's enemy castle is not what the player defends",
      );
      expect(castle.footprint.left, lessThan(BattleField.whole.center.dx));
      expect(
        BattleField.attackerZone.right,
        closeTo(BattleField.whole.right, 0.001),
      );
      expect(attackerComesFrom, CastleSide.east);
    });

    testWidgets('the schedule holds across several real days: day 7 is next', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);
      await tapCircle(tester, 2);
      final base = baseOnScreen(tester);

      await endTurn(tester);
      await endTurn(tester);
      expect(find.byType(DeploymentScreen), findsOneWidget);

      await beatOffTheSiege(tester);
      expect(base.ai!.attacksLaunched, 1);

      for (final day in <int>[4, 5, 6]) {
        await endTurn(tester);
        expect(base.gameState.day, day);
        expect(
          find.byType(DeploymentScreen),
          findsNothing,
          reason: 'day $day is not an attack day',
        );
      }
      expect(aiOf(base).garrisonCountOf(UnitType.cavalry), 4);

      await endTurn(tester);

      expect(base.gameState.day, 7);
      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(base.ai!.attacksLaunched, 2);
      expect(playerIsDefending, isTrue);
      expect(
        aiIncomeSoFar(aiOf(base)) + totalPriceOf(campaignTwoAttackBaseForce),
        campaignTwoDailyGold * 7,
      );
      expect(base.gameState.earnGoldAttemptsLeft, 2);
    });

    testWidgets('the siege runs on the 50 s capture and the defence clock', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);
      await tapCircle(tester, 2);
      await endTurn(tester);
      await endTurn(tester);

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final battle = tester
          .widget<BattleScreen>(find.byType(BattleScreen))
          .battle;
      expect(battle.campaign, 2);
      expect(battle.playerSide, BattleRole.defense);
      expect(battle.captureSeconds, enemyCaptureSeconds);
      expect(
        battle.startingSeconds,
        battleSeconds(campaign: 2, role: BattleRole.defense),
      );
    });
  });

  group('5. a campaign 2 offensive victory unlocks campaign 3', () {
    testWidgets('the flag is written and campaign 1 keeps its own', (
      tester,
    ) async {
      final battle = offensiveAlmostWon(2);
      final progress = await pumpStackIntoBattle(
        tester,
        battle: battle,
        campaign: 2,
        won: <int>[1],
      );
      expect(progress.isUnlocked(3), isFalse);

      await tester.pump(const Duration(seconds: 2));

      expect(battle.playerWon, isTrue);
      expect(progress.hasWon(2), isTrue);
      expect(progress.isUnlocked(3), isTrue);
      expect(progress.hasWon(1), isTrue, reason: 'campaign 1 is untouched');

      final nextRun = CampaignProgress();
      await nextRun.load();
      expect(nextRun.isUnlocked(3), isTrue);
      expect(nextRun.hasWon(1), isTrue);
    });

    testWidgets('it routes to Campaign Selection with circle 3 now open', (
      tester,
    ) async {
      final battle = offensiveAlmostWon(2);
      await pumpStackIntoBattle(
        tester,
        battle: battle,
        campaign: 2,
        won: <int>[1],
      );
      await tester.pump(const Duration(seconds: 2));

      await tapVictoryScreen(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(BaseScreen), findsNothing);
      expect(circleFor(tester, 3).isUnlocked, isTrue);
      expect(find.text(CampaignSelectScreen.lockedHintFor(3)), findsNothing);
    });
  });

  group('6. a campaign 2 defensive loss is a Game Over', () {
    testWidgets('the panel says Game Over and the way out is the title', (
      tester,
    ) async {
      final battle = defensiveAlmostLost(2);
      final progress = await pumpStackIntoBattle(
        tester,
        battle: battle,
        campaign: 2,
        won: <int>[1],
        defending: true,
      );

      await tester.pump(const Duration(seconds: 2));

      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      expect(find.text(BattleResultPanel.gameOverMessage), findsOneWidget);
      expect(find.text(BattleResultPanel.defeatMessage), findsNothing);
      expect(find.text(BattleResultPanel.gameOverReason), findsOneWidget);

      expect(find.text(BattleResultPanel.gameOverButtonLabel), findsOneWidget);
      await leaveGameOver(tester);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.text(MainMenuScreen.tapPrompt), findsOneWidget);
      expect(find.byType(BaseScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsNothing);
      expect(progress.isUnlocked(3), isFalse);
      expect(progress.hasWon(1), isTrue);
      expect(progress.isUnlocked(2), isTrue);
    });

    testWidgets('beating the siege off opens nothing, and goes home', (
      tester,
    ) async {
      final battle = defensiveAlmostWon(2);
      final progress = await pumpStackIntoBattle(
        tester,
        battle: battle,
        campaign: 2,
        won: <int>[1],
        defending: true,
      );

      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);

      await tapVictoryScreen(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(find.byType(CampaignSelectScreen), findsNothing);
      expect(progress.hasWon(2), isFalse);
      expect(progress.isUnlocked(3), isFalse);
    });
  });
}
