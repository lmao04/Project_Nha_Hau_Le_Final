import 'package:flutter/material.dart';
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
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/campaign_circle.dart';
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

Future<CampaignProgress> pumpSelect(
  WidgetTester tester, {
  List<int> won = const <int>[],
}) async {
  await useLandscapeScreen(tester);
  final progress = await progressWith(won);

  await tester.pumpWidget(
    MaterialApp(home: CampaignSelectScreen(progress: progress)),
  );
  await tester.pumpAndSettle();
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

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('the unlock rule', () {
    test('campaign 1 is open on a fresh install, 2 and 3 are not', () async {
      final progress = await progressWith(const <int>[]);

      expect(progress.isUnlocked(1), isTrue);
      expect(progress.isUnlocked(2), isFalse);
      expect(progress.isUnlocked(3), isFalse);
      expect(progress.isLocked(2), isTrue);
      for (final campaign in CampaignProgress.allCampaigns) {
        expect(progress.hasWon(campaign), isFalse);
      }
    });

    test('winning campaign 1 opens campaign 2, and only campaign 2', () async {
      final progress = await progressWith(const <int>[1]);

      expect(progress.hasWon(1), isTrue);
      expect(progress.isUnlocked(2), isTrue);
      expect(progress.isUnlocked(3), isFalse, reason: 'that waits on 2');
    });

    test('winning campaign 2 opens campaign 3', () async {
      final progress = await progressWith(const <int>[1, 2]);

      expect(progress.isUnlocked(2), isTrue);
      expect(progress.isUnlocked(3), isTrue);
    });

    test('campaign 1 stays open even with nothing won', () async {
      final progress = await progressWith(const <int>[]);

      expect(progress.unlockedBy(1), isNull);
      expect(progress.unlockedBy(2), 1);
      expect(progress.unlockedBy(3), 2);
    });

    test('a victory recorded twice changes nothing', () async {
      final progress = await progressWith(const <int>[]);

      expect(await progress.recordVictory(1), isTrue, reason: 'news');
      expect(await progress.recordVictory(1), isFalse, reason: 'not news');
      expect(progress.isUnlocked(2), isTrue);
    });

    test('before it is loaded, only campaign 1 reads as open', () {
      final progress = CampaignProgress();

      expect(progress.isLoaded, isFalse);
      expect(progress.isUnlocked(1), isTrue);
      expect(progress.isUnlocked(2), isFalse);
      expect(progress.isUnlocked(3), isFalse);
    });
  });

  group('6. the unlock state persists', () {
    test('a new store reads back what the last one wrote', () async {
      final firstRun = await progressWith(const <int>[1]);
      expect(firstRun.isUnlocked(2), isTrue);

      final secondRun = CampaignProgress();
      await secondRun.load();

      expect(secondRun.isLoaded, isTrue);
      expect(secondRun.hasWon(1), isTrue);
      expect(secondRun.isUnlocked(2), isTrue, reason: 'still open');
      expect(secondRun.isUnlocked(3), isFalse);
    });

    test('it really is written to the store, under a steady key', () async {
      await progressWith(const <int>[1]);

      final store = await SharedPreferences.getInstance();
      expect(store.getBool(CampaignProgress.victoryKey(1)), isTrue);
      expect(store.getBool(CampaignProgress.victoryKey(2)), isNull);
      expect(CampaignProgress.victoryKey(1), 'campaign_1_won');
      expect(CampaignProgress.victoryKey(2), 'campaign_2_won');
    });

    test('a fresh install has nothing stored', () async {
      final progress = CampaignProgress();
      await progress.load();

      final store = await SharedPreferences.getInstance();
      expect(store.getBool(CampaignProgress.victoryKey(1)), isNull);
      expect(progress.isUnlocked(2), isFalse);
    });

    test('clearing it puts the player back to campaign 1 only', () async {
      final progress = await progressWith(const <int>[1, 2]);
      expect(progress.isUnlocked(3), isTrue);

      await progress.clear();

      expect(progress.isUnlocked(2), isFalse);
      expect(progress.isUnlocked(3), isFalse);
      expect(progress.isUnlocked(1), isTrue);
      final nextRun = CampaignProgress();
      await nextRun.load();
      expect(nextRun.isUnlocked(2), isFalse);
    });
  });

  group('4. the Campaign Selection screen', () {
    testWidgets('shows three circles, one per campaign', (tester) async {
      await pumpSelect(tester);

      expect(find.byType(CampaignCircle), findsNWidgets(3));
      expect(find.text(CampaignSelectScreen.labelFor(1)), findsOneWidget);
      expect(find.text(CampaignSelectScreen.labelFor(2)), findsOneWidget);
      expect(find.text(CampaignSelectScreen.labelFor(3)), findsOneWidget);
      final first = tester.getCenter(
        find.text(CampaignSelectScreen.labelFor(1)),
      );
      final second = tester.getCenter(
        find.text(CampaignSelectScreen.labelFor(2)),
      );
      final third = tester.getCenter(
        find.text(CampaignSelectScreen.labelFor(3)),
      );
      expect(first.dx, lessThan(second.dx));
      expect(second.dx, lessThan(third.dx));
      expect(first.dy, closeTo(second.dy, 1), reason: 'in a row');
    });

    testWidgets('campaign 1 is unlocked, 2 and 3 are greyed out', (
      tester,
    ) async {
      await pumpSelect(tester);

      expect(circleFor(tester, 1).isUnlocked, isTrue);
      expect(circleFor(tester, 2).isUnlocked, isFalse);
      expect(circleFor(tester, 3).isUnlocked, isFalse);

      expect(find.text('1'), findsOneWidget);
      expect(find.text('2'), findsNothing);
      expect(find.text('3'), findsNothing);
      expect(find.byIcon(Icons.lock), findsNWidgets(2));
    });

    testWidgets('a locked circle is dimmed and says what would open it', (
      tester,
    ) async {
      await pumpSelect(tester);

      expect(find.byType(Opacity), findsNWidgets(2));
      for (final dimmed in tester.widgetList<Opacity>(find.byType(Opacity))) {
        expect(dimmed.opacity, CampaignCircle.lockedOpacity);
        expect(dimmed.opacity, lessThan(1));
      }
      expect(find.text(CampaignSelectScreen.lockedHintFor(2)), findsOneWidget);
      expect(find.text(CampaignSelectScreen.lockedHintFor(3)), findsOneWidget);
    });

    testWidgets('tapping a locked circle does nothing at all', (tester) async {
      await pumpSelect(tester);

      await tapCircle(tester, 2);

      expect(find.byType(BaseScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(currentCampaign, 1, reason: 'not switched to campaign 2');
    });

    testWidgets('an unlocked campaign 2 looks and behaves like campaign 1', (
      tester,
    ) async {
      await pumpSelect(tester, won: <int>[1]);

      expect(circleFor(tester, 2).isUnlocked, isTrue);
      expect(circleFor(tester, 3).isUnlocked, isFalse);
      expect(find.text('2'), findsOneWidget, reason: 'its number, not a lock');
      expect(find.byIcon(Icons.lock), findsOneWidget, reason: 'only 3 now');
      expect(find.byType(Opacity), findsOneWidget);
    });

    testWidgets('with both won, all three are open', (tester) async {
      await pumpSelect(tester, won: <int>[1, 2]);

      for (final campaign in CampaignProgress.allCampaigns) {
        expect(circleFor(tester, campaign).isUnlocked, isTrue);
      }
      expect(find.byIcon(Icons.lock), findsNothing);
    });

    testWidgets('it fits a small landscape phone without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 720);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final progress = await progressWith(const <int>[]);

      await tester.pumpWidget(
        MaterialApp(home: CampaignSelectScreen(progress: progress)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CampaignCircle), findsNWidgets(3));
    });
  });

  group('5. picking campaign 1 leads into the base screen', () {
    testWidgets('it opens the base screen on day 1 with the starting gift', (
      tester,
    ) async {
      await pumpSelect(tester);

      await tapCircle(tester, 1);

      expect(find.byType(BaseScreen), findsOneWidget);
      final base = tester.widget<BaseScreen>(find.byType(BaseScreen));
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
    });

    testWidgets('it sets the campaign the rest of the game reads', (
      tester,
    ) async {
      currentCampaign = 3;
      await pumpSelect(tester);

      await tapCircle(tester, 1);

      expect(currentCampaign, 1);
    });

    testWidgets('the base screen is given the progress store', (tester) async {
      final progress = await pumpSelect(tester);

      await tapCircle(tester, 1);

      final base = tester.widget<BaseScreen>(find.byType(BaseScreen));
      expect(base.progress, same(progress));
    });
  });

  group('a victory writes itself down', () {
    BattleState almostWon() => BattleState(
      units: <BattleUnit>[
        playerUnit(UnitType.infantry, const Offset(100, 150)),
        enemyUnit(UnitType.infantry, const Offset(120, 150), health: 10),
      ],
      startingSeconds: 300,
      playerSide: BattleRole.offense,
      campaign: 1,
      random: const FixedRandom(doubleValue: 1),
    );

    testWidgets('winning campaign 1 unlocks campaign 2', (tester) async {
      await useLandscapeScreen(tester);
      final progress = await progressWith(const <int>[]);
      expect(progress.isUnlocked(2), isFalse);

      final battle = almostWon();
      await tester.pumpWidget(
        MaterialApp(
          home: BattleScreen(battle: battle, progress: progress),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      expect(battle.outcome, BattleOutcome.attackerWon);
      expect(battle.playerWon, isTrue);
      expect(progress.hasWon(1), isTrue);
      expect(progress.isUnlocked(2), isTrue);

      await tester.pump();
      final nextRun = CampaignProgress();
      await nextRun.load();
      expect(nextRun.isUnlocked(2), isTrue);
    });

    testWidgets('losing writes nothing down', (tester) async {
      await useLandscapeScreen(tester);
      final progress = await progressWith(const <int>[]);

      final battle = BattleState(
        units: <BattleUnit>[
          playerUnit(UnitType.infantry, const Offset(100, 150)),
        ],
        startingSeconds: 2,
        playerSide: BattleRole.offense,
        campaign: 1,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: BattleScreen(battle: battle, progress: progress),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));

      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      expect(progress.hasWon(1), isFalse);
      expect(progress.isUnlocked(2), isFalse);
    });

    testWidgets('a battle with no progress store never crashes', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final battle = almostWon();

      await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));

      expect(battle.playerWon, isTrue);
    });
  });
}
