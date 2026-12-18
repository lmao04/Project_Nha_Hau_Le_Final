import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';
import 'package:nha_hau_le/widgets/campaign_circle.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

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

Future<CampaignProgress> pumpStackIntoBattle(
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
  expect(find.byType(CampaignSelectScreen), findsOneWidget);

  await tester.tap(
    find.descendant(
      of: find.byWidget(
        tester
            .widgetList<CampaignCircle>(find.byType(CampaignCircle))
            .firstWhere((circle) => circle.campaign == 1),
      ),
      matching: find.byType(Container),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(BaseScreen), findsOneWidget);

  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.push(BattleScreen.route(battle: battle, progress: progress));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(BattleScreen), findsOneWidget);

  return progress;
}

BattleState almostWon() => BattleState(
  units: <BattleUnit>[
    playerUnit(UnitType.infantry, const Offset(100, 150)),
    enemyUnit(UnitType.infantry, const Offset(120, 150), health: 1),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.offense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

BattleState almostLost() => BattleState(
  units: <BattleUnit>[
    playerUnit(UnitType.infantry, const Offset(100, 150)),
    enemyUnit(UnitType.archer, const Offset(900, 150)),
  ],
  startingSeconds: 2,
  playerSide: BattleRole.offense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('the words on the way out', () {
    testWidgets('a win says Continue, a loss says Return to base', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      for (final won in <bool>[true, false]) {
        await tester.pumpWidget(
          MaterialApp(
            home: BattleResultPanel(
              playerWon: won,
              reason: BattleEndReason.armyDestroyed,
              onLeaveBattle: () {},
            ),
          ),
        );
        await tester.pump();

        expect(
          find.text(BattleResultPanel.buttonLabelFor(playerWon: won)),
          findsOneWidget,
        );
      }
      expect(
        BattleResultPanel.victoryButtonLabel,
        GameStrings.continueLabel.text,
      );
      expect(
        BattleResultPanel.defeatButtonLabel,
        GameStrings.returnToBase.text,
      );
    });
  });

  group('5. a win goes on to Campaign Selection', () {
    testWidgets('the victory screen takes the player there', (tester) async {
      final battle = almostWon();
      await pumpStackIntoBattle(tester, battle: battle);

      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);
      await waitForVictoryScreen(tester);
      expect(find.text(victoryHeadline), findsOneWidget);
      expect(
        find.text(BattleResultPanel.victoryButtonLabel),
        findsNothing,
        reason: 'no button on the victory screen',
      );

      await tapVictoryScreen(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(BattleScreen), findsNothing);
      expect(
        find.byType(BaseScreen),
        findsNothing,
        reason: 'the base is left behind too, not just the battle',
      );
    });

    testWidgets('a tap anywhere takes the player there as well', (
      tester,
    ) async {
      final battle = almostWon();
      await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);

      await tapVictoryScreen(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(BattleScreen), findsNothing);
      expect(find.byType(BaseScreen), findsNothing);
    });

    testWidgets('and the campaign it opened is unlocked when it lands', (
      tester,
    ) async {
      final battle = almostWon();
      final progress = await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));

      await tapVictoryScreen(tester);

      expect(progress.isUnlocked(2), isTrue);
      final circles = tester.widgetList<CampaignCircle>(
        find.byType(CampaignCircle),
      );
      expect(
        circles.firstWhere((circle) => circle.campaign == 2).isUnlocked,
        isTrue,
      );
    });
  });

  group('6. a loss goes back to the base', () {
    testWidgets('the panel button leaves the player at their base', (
      tester,
    ) async {
      final battle = almostLost();
      await pumpStackIntoBattle(tester, battle: battle);

      await tester.pump(const Duration(seconds: 3));
      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);

      await tester.tap(find.text(BattleResultPanel.defeatButtonLabel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(find.byType(BattleScreen), findsNothing);
      expect(
        find.byType(CampaignSelectScreen),
        findsNothing,
        reason: 'a loss stops at the base, it does not go further back',
      );
      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[1])),
        findsOneWidget,
      );
    });

    testWidgets('the back gesture does the same', (tester) async {
      final battle = almostLost();
      await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 3));
      expect(battle.playerWon, isFalse);

      await pressDeviceBack(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('and nothing is unlocked by losing', (tester) async {
      final battle = almostLost();
      final progress = await pumpStackIntoBattle(tester, battle: battle);

      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.text(BattleResultPanel.defeatButtonLabel));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(progress.hasWon(1), isFalse);
      expect(progress.isUnlocked(2), isFalse);
    });
  });

  group('a battle still being fought is not left at all', () {
    testWidgets('the back gesture offers a retreat, as it did', (tester) async {
      final battle = BattleState(
        units: <BattleUnit>[
          playerUnit(UnitType.infantry, const Offset(100, 150)),
          enemyUnit(UnitType.archer, const Offset(900, 150)),
        ],
        startingSeconds: 300,
        playerSide: BattleRole.offense,
        campaign: 1,
      );
      await pumpStackIntoBattle(tester, battle: battle);

      await pressDeviceBack(tester);

      expect(find.text(GameStrings.retreatTheBattle.text), findsOneWidget);
      expect(find.byType(BattleScreen), findsOneWidget);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });
  });

  group('a battle opened on its own still has a way out', () {
    testWidgets('a win with no Campaign Selection under it does not crash', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final battle = almostWon();
      await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);

      await tapVictoryScreen(tester);

      expect(find.byType(BattleScreen), findsOneWidget);
    });
  });

  group('the route name a win comes back to', () {
    test('it is on the Campaign Selection route', () {
      final route = CampaignSelectScreen.route(progress: CampaignProgress());

      expect(route.settings.name, CampaignSelectScreen.routeName);
      expect(CampaignSelectScreen.routeName, '/campaign-select');
    });
  });
}
