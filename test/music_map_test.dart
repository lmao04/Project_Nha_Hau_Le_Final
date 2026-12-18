import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';
import 'package:nha_hau_le/audio/screen_music.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/debug_battle.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/credit_roll_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/screens/game_over_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/raise_army_screen.dart';
import 'package:nha_hau_le/screens/earn_gold_screen.dart';
import 'package:nha_hau_le/screens/settings_screen.dart';
import 'package:nha_hau_le/settings/debug_mode.dart';
import 'package:nha_hau_le/settings/settings_store.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/confirm_choice_buttons.dart';
import 'package:nha_hau_le/widgets/retreat_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_test_helpers.dart';
import 'test_helpers.dart';

BattleUnit unitOn(
  BattleRole side,
  Offset at, {
  UnitType type = UnitType.infantry,
  double? health,
}) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: side,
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

Future<void> confirmRetreat(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ConfirmChoiceButtons),
      matching: find.byIcon(Icons.check),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> letTheScreenChange(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

BattleState attackAlmostWon() => BattleState(
  units: <BattleUnit>[
    unitOn(BattleRole.offense, const Offset(100, 150)),
    unitOn(BattleRole.defense, const Offset(120, 150), health: 1),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.offense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

BattleState attackAlmostLost() => BattleState(
  units: <BattleUnit>[
    unitOn(BattleRole.offense, const Offset(100, 150)),
    unitOn(BattleRole.defense, const Offset(900, 150), type: UnitType.archer),
  ],
  startingSeconds: 2,
  playerSide: BattleRole.offense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

BattleState attackStillBeingFought() => BattleState(
  units: <BattleUnit>[
    unitOn(BattleRole.offense, const Offset(100, 150)),
    unitOn(BattleRole.offense, const Offset(140, 150)),
    unitOn(BattleRole.defense, const Offset(900, 150), type: UnitType.archer),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.offense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

BattleState siegeAlmostLost() => BattleState(
  units: <BattleUnit>[
    unitOn(BattleRole.defense, const Offset(300, 176), health: 1),
    unitOn(BattleRole.offense, const Offset(320, 176)),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.defense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

BattleState siegeAlmostBeaten() => BattleState(
  units: <BattleUnit>[
    unitOn(BattleRole.defense, const Offset(300, 176)),
    unitOn(BattleRole.offense, const Offset(320, 176), health: 1),
  ],
  startingSeconds: 300,
  playerSide: BattleRole.defense,
  campaign: 1,
  random: const FixedRandom(doubleValue: 1),
);

({BattleState battle, List<BattleUnit> troops}) battleToWhittleDown({
  required int count,
  BattleRole side = BattleRole.offense,
  BattleRole playerSide = BattleRole.offense,
}) {
  final other = side == BattleRole.offense
      ? BattleRole.defense
      : BattleRole.offense;
  final troops = <BattleUnit>[
    for (var i = 0; i < count; i++) unitOn(side, Offset(60 + i * 30, 100)),
  ];
  final enemies = <BattleUnit>[
    for (var i = 0; i < 40; i++)
      unitOn(other, Offset(700 + (i % 8) * 30, 260 + (i ~/ 8) * 30)),
  ];
  return (
    battle: BattleState(
      units: <BattleUnit>[...troops, ...enemies],
      startingSeconds: 600,
      playerSide: playerSide,
      campaign: 1,
      random: const FixedRandom(doubleValue: 1),
    ),
    troops: troops,
  );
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

  final navigator = tester.state<NavigatorState>(find.byType(Navigator));
  navigator.push(
    MaterialPageRoute<void>(
      builder: (context) =>
          BaseScreen(gameState: GameState(), progress: progress),
    ),
  );
  await letTheScreenChange(tester);
  expect(find.byType(BaseScreen), findsOneWidget);

  navigator.push(BattleScreen.route(battle: battle, progress: progress));
  await letTheScreenChange(tester);
  expect(find.byType(BattleScreen), findsOneWidget);
  return progress;
}

void killOff(BattleState battle, BattleUnit unit) {
  unit.health = 0;
  battle.tick(0.25);
}

void main() {
  late RecordingMusicPlayer music;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
    music = useRecordingMusicPlayer();
  });

  tearDown(() {
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('1. the map itself', () {
    test('a defeat is the one row with no music at all', () async {
      final audio = AudioManager.instance;
      await audio.playTrack(MusicTrack.battleLate);
      expect(audio.currentTrack, MusicTrack.battleLate);

      await silenceForADefeat();

      expect(audio.currentTrack, isNull);
      expect(music.isMusicPlaying, isFalse);
      expect(music.stops, 1);
    });

    test('every screen in the map uses one of the five tracks', () {
      for (final screen in ScreenMusic.values) {
        expect(MusicTrack.values, contains(screen.track));
      }
    });

    test('the map says what docs/MUSIC_MAP.md says', () {
      expect(ScreenMusic.mainMenu.track, MusicTrack.mainMenu);
      expect(ScreenMusic.campaignSelect.track, MusicTrack.mainMenu);
      expect(ScreenMusic.base.track, MusicTrack.baseAndGold);
      expect(ScreenMusic.dayCard.track, MusicTrack.baseAndGold);
      expect(
        ScreenMusic.deployment.track,
        MusicTrack.battleEarly,
        reason: "the battle's music starts as the army is laid out",
      );
      expect(ScreenMusic.battleEarly.track, MusicTrack.battleEarly);
      expect(ScreenMusic.battleLate.track, MusicTrack.battleLate);
      expect(
        ScreenMusic.creditsAndGameOver.track,
        MusicTrack.gameOverCredits,
        reason: 'the credit roll and the Game Over screen share one track',
      );
    });

    test('the battle tracks are the two the battle screen plays', () {
      expect(battleMusicTracks, <MusicTrack>{
        MusicTrack.battleEarly,
        MusicTrack.battleLate,
      });
    });
  });

  group('2. the menu screens', () {
    testWidgets('rows 1-2: the title screen plays main_menu', (tester) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: MainMenuScreen()));
      await tester.pumpAndSettle();

      expect(music.tracksAsked, <MusicTrack>[MusicTrack.mainMenu]);
    });

    testWidgets('row 5: Campaign Selection keeps the menu track', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: MainMenuScreen()));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(MainMenuScreen));
      await tester.pumpAndSettle();
      music.clearTheRecord();

      await tester.tap(
        find.widgetWithText(GameButton, MainMenuScreen.newGameLabel),
      );
      await tester.pumpAndSettle();
      await waitOutTheIntro(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(
        music.tracksAsked,
        isEmpty,
        reason: 'it is the same track, so it must not start again',
      );
      expect(AudioManager.instance.currentTrack, MusicTrack.mainMenu);
    });

    testWidgets('rows 3-4: Settings owns no track, so nothing changes', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: MainMenuScreen()));
      await tester.pumpAndSettle();
      music.clearTheRecord();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(SettingsScreen.route(settings: SettingsStore()));
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(music.tracksAsked, isEmpty);
      expect(AudioManager.instance.currentTrack, MusicTrack.mainMenu);
    });
  });

  group('3. the base screen and its sub-screens', () {
    Future<NavigatorState> pumpBase(WidgetTester tester) async {
      await useLandscapeScreen(tester);
      final gameState = GameState();
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      return tester.state<NavigatorState>(find.byType(Navigator));
    }

    testWidgets('row 6: the base screen plays base_and_gold', (tester) async {
      await pumpBase(tester);

      expect(music.tracksAsked, <MusicTrack>[MusicTrack.baseAndGold]);
    });

    testWidgets('rows 7-8: a sub-screen does not restart the base track', (
      tester,
    ) async {
      final navigator = await pumpBase(tester);
      music.clearTheRecord();

      for (final route in <Route<void>>[
        RaiseArmyScreen.route(gameState: GameState()),
        EarnGoldScreen.route(gameState: GameState()),
        SettingsScreen.route(settings: SettingsStore()),
      ]) {
        navigator.push(route);
        await letTheScreenChange(tester);
        navigator.pop();
        await letTheScreenChange(tester);
      }

      expect(
        music.tracksAsked,
        isEmpty,
        reason: 'the base track must carry on, not start again from the top',
      );
      expect(music.stops, 0);
      expect(AudioManager.instance.currentTrack, MusicTrack.baseAndGold);
    });

    testWidgets('row 9: a popup does not restart it either', (tester) async {
      final navigator = await pumpBase(tester);
      music.clearTheRecord();

      navigator.push(
        DialogRoute<void>(
          context: navigator.context,
          builder: (context) => const AlertDialog(content: Text('hello')),
        ),
      );
      await letTheScreenChange(tester);
      navigator.pop();
      await letTheScreenChange(tester);

      expect(music.tracksAsked, isEmpty);
      expect(music.stops, 0);
    });

    testWidgets('row 10: the Day card does not restart the base track', (
      tester,
    ) async {
      final navigator = await pumpBase(tester);
      music.clearTheRecord();

      navigator.push(DayTransitionScreen.route(day: 2));
      await letTheScreenChange(tester);
      expect(find.byType(DayTransitionScreen), findsOneWidget);
      await tester.pump(DayTransitionScreen.visibleFor);
      await letTheScreenChange(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(
        music.tracksAsked,
        isEmpty,
        reason: 'the card owns the base track, so nothing changes at all',
      );
      expect(AudioManager.instance.currentTrack, MusicTrack.baseAndGold);
    });

    testWidgets('row 11: the deployment screen starts the battle track', (
      tester,
    ) async {
      final navigator = await pumpBase(tester);
      music.clearTheRecord();

      navigator.push(DeploymentScreen.route(gameState: GameState()));
      await letTheScreenChange(tester);

      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.battleEarly]);
    });

    testWidgets('row 11: backing out of deployment gives the base track back', (
      tester,
    ) async {
      final navigator = await pumpBase(tester);
      navigator.push(DeploymentScreen.route(gameState: GameState()));
      await letTheScreenChange(tester);
      expect(AudioManager.instance.currentTrack, MusicTrack.battleEarly);
      music.clearTheRecord();

      navigator.pop();
      await letTheScreenChange(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.baseAndGold]);
    });

    testWidgets('row 33: the debug credit roll gives the base track back', (
      tester,
    ) async {
      DebugMode.turnOn();
      addTearDown(DebugMode.turnOff);
      final gameState = GameState();
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      music.clearTheRecord();

      await tester.tap(find.text(GameStrings.debugCredits.text));
      await letTheScreenChange(tester);
      expect(find.byType(CreditRollScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.gameOverCredits]);

      final hold = await tester.startGesture(const Offset(400, 200));
      await tester.pump(const Duration(seconds: 4));
      await hold.up();
      await letTheScreenChange(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[
        MusicTrack.gameOverCredits,
        MusicTrack.baseAndGold,
      ]);
    });
  });

  group('4. a battle opens on the early track', () {
    testWidgets('row 12: an attack', (tester) async {
      await pumpStackIntoBattle(tester, battle: attackStillBeingFought());

      expect(AudioManager.instance.currentTrack, MusicTrack.battleEarly);
      expect(music.tracksAsked.last, MusicTrack.battleEarly);
    });

    testWidgets('row 12: a siege of the player\'s own base', (tester) async {
      playerBattleRole = BattleRole.defense;
      await pumpStackIntoBattle(tester, battle: siegeAlmostBeaten());

      expect(AudioManager.instance.currentTrack, MusicTrack.battleEarly);
    });

    testWidgets('row 12: the Debug Mode test battle', (tester) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: BattleScreen(battle: buildDebugBattle())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(music.tracksAsked, <MusicTrack>[MusicTrack.battleEarly]);
    });
  });

  group('5. row 13: the switch to the late track', () {
    Future<void> pumpAndWhittle(
      WidgetTester tester, {
      required BattleState battle,
      required List<BattleUnit> troops,
      required int losses,
    }) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      music.clearTheRecord();

      for (var i = 0; i < losses; i++) {
        killOff(battle, troops[i]);
        await tester.pump();
      }
    }

    testWidgets('the PLAYER dropping below 40% switches it', (tester) async {
      final set = battleToWhittleDown(count: 10);
      await pumpAndWhittle(
        tester,
        battle: set.battle,
        troops: set.troops,
        losses: 7,
      );

      expect(set.battle.hasTurnedDesperate, isTrue);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.battleLate]);
      expect(AudioManager.instance.currentTrack, MusicTrack.battleLate);
    });

    testWidgets('the AI dropping below 40% switches it too', (tester) async {
      playerBattleRole = BattleRole.defense;
      final set = battleToWhittleDown(
        count: 10,
        side: BattleRole.offense,
        playerSide: BattleRole.defense,
      );
      await pumpAndWhittle(
        tester,
        battle: set.battle,
        troops: set.troops,
        losses: 7,
      );

      expect(music.tracksAsked, <MusicTrack>[MusicTrack.battleLate]);
    });

    testWidgets('exactly 40% is not enough, and nor is more', (tester) async {
      final set = battleToWhittleDown(count: 10);
      await pumpAndWhittle(
        tester,
        battle: set.battle,
        troops: set.troops,
        losses: 6,
      );

      expect(set.battle.troopsLeftOf(BattleRole.offense), 4);
      expect(set.battle.hasTurnedDesperate, isFalse);
      expect(music.tracksAsked, isEmpty);
      expect(AudioManager.instance.currentTrack, MusicTrack.battleEarly);
    });

    testWidgets('it is asked for once, and never goes back', (tester) async {
      final set = battleToWhittleDown(count: 10);
      await pumpAndWhittle(
        tester,
        battle: set.battle,
        troops: set.troops,
        losses: 9,
      );

      expect(music.tracksAsked, <MusicTrack>[MusicTrack.battleLate]);
      for (var i = 0; i < 20; i++) {
        set.battle.tick(0.25);
        await tester.pump();
      }
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.battleLate]);
      expect(AudioManager.instance.currentTrack, MusicTrack.battleLate);
    });

    testWidgets('row 14: pausing does not touch the music', (tester) async {
      final set = battleToWhittleDown(count: 10);
      await pumpAndWhittle(
        tester,
        battle: set.battle,
        troops: set.troops,
        losses: 7,
      );
      music.clearTheRecord();

      set.battle.togglePause();
      await tester.pump();
      set.battle.togglePause();
      await tester.pump();

      expect(music.tracksAsked, isEmpty);
      expect(music.stops, 0);
      expect(AudioManager.instance.currentTrack, MusicTrack.battleLate);
    });
  });

  group('6. leaving a battle, by every route there is', () {
    testWidgets('row 20: VICTORY in an attack goes to the menu track', (
      tester,
    ) async {
      final battle = attackAlmostWon();
      await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);
      music.clearTheRecord();

      await tapVictoryScreen(tester);
      await letTheScreenChange(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.mainMenu]);
      expect(AudioManager.instance.currentTrack, MusicTrack.mainMenu);
    });

    testWidgets('row 16: the victory screen keeps the battle track', (
      tester,
    ) async {
      final battle = attackAlmostWon();
      await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));
      await waitForVictoryScreen(tester);

      expect(
        AudioManager.instance.currentTrack,
        MusicTrack.battleEarly,
        reason: 'nobody has chosen a track for the victory screen',
      );
    });

    testWidgets('row 17: a lost ATTACK falls silent', (tester) async {
      final battle = attackAlmostLost();
      await pumpStackIntoBattle(tester, battle: battle);
      music.clearTheRecord();

      await tester.pump(const Duration(seconds: 3));

      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);
      expect(music.stops, 1);
      expect(music.isMusicPlaying, isFalse);
      expect(
        AudioManager.instance.currentTrack,
        isNull,
        reason: 'a defeat plays nothing at all',
      );
      expect(
        music.tracksAsked,
        isEmpty,
        reason: 'and nothing takes the battle track\'s place',
      );
    });

    testWidgets('row 18: a lost SIEGE falls silent too', (tester) async {
      playerBattleRole = BattleRole.defense;
      final battle = siegeAlmostLost();
      await pumpStackIntoBattle(tester, battle: battle);
      music.clearTheRecord();

      await tester.pump(const Duration(seconds: 2));

      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      expect(find.text(BattleResultPanel.gameOverMessage), findsOneWidget);
      expect(music.stops, 1);
      expect(AudioManager.instance.currentTrack, isNull);
      expect(music.tracksAsked, isEmpty);
    });

    testWidgets('a battle that turned desperate falls silent as well', (
      tester,
    ) async {
      final set = battleToWhittleDown(count: 10);
      await pumpStackIntoBattle(tester, battle: set.battle);
      for (var i = 0; i < 7; i++) {
        killOff(set.battle, set.troops[i]);
        await tester.pump();
      }
      expect(AudioManager.instance.currentTrack, MusicTrack.battleLate);
      music.clearTheRecord();

      for (var i = 7; i < set.troops.length; i++) {
        killOff(set.battle, set.troops[i]);
        await tester.pump();
      }

      expect(set.battle.isOver, isTrue);
      expect(set.battle.playerWon, isFalse);
      expect(AudioManager.instance.currentTrack, isNull);
      expect(music.tracksAsked, isEmpty);
    });

    testWidgets('row 19: VICTORY in a siege goes back to the base track', (
      tester,
    ) async {
      playerBattleRole = BattleRole.defense;
      final battle = siegeAlmostBeaten();
      await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));
      expect(battle.playerWon, isTrue);
      music.clearTheRecord();

      await tapVictoryScreen(tester);
      await letTheScreenChange(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.baseAndGold]);
    });

    testWidgets('row 22: DEFEAT goes back to the base track', (tester) async {
      final battle = attackAlmostLost();
      await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 3));
      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      music.clearTheRecord();

      await tester.tap(find.text(BattleResultPanel.defeatButtonLabel));
      await letTheScreenChange(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.baseAndGold]);
      expect(AudioManager.instance.currentTrack, MusicTrack.baseAndGold);
    });

    testWidgets('row 23: RETREAT goes back to the base track', (tester) async {
      final battle = attackStillBeingFought();
      await pumpStackIntoBattle(tester, battle: battle);
      music.clearTheRecord();

      await pressDeviceBack(tester);
      expect(find.byType(RetreatDialog), findsOneWidget);
      await confirmRetreat(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(battle.hasRetreated, isTrue);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.baseAndGold]);
    });

    testWidgets('row 24: the BACK GESTURE on a decided battle', (tester) async {
      final battle = attackAlmostLost();
      await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 3));
      expect(battle.isOver, isTrue);
      music.clearTheRecord();

      await pressDeviceBack(tester);
      await letTheScreenChange(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.baseAndGold]);
    });

    testWidgets('row 27: a GAME OVER goes to the menu track', (tester) async {
      playerBattleRole = BattleRole.defense;
      final battle = siegeAlmostLost();
      await pumpStackIntoBattle(tester, battle: battle);
      await tester.pump(const Duration(seconds: 2));
      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      expect(AudioManager.instance.currentTrack, isNull);
      music.clearTheRecord();

      await tester.tap(find.text(BattleResultPanel.gameOverButtonLabel));
      await tester.pump();
      await tester.pump(BattleScreen.gameOverFadeOut);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.mainMenu]);
      expect(AudioManager.instance.currentTrack, MusicTrack.mainMenu);
    });

    testWidgets('row 28: the test battle ending goes back to the base', (
      tester,
    ) async {
      DebugMode.turnOn();
      addTearDown(DebugMode.turnOff);
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: GameState())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.text(GameStrings.debugStartTestBattle.text));
      await letTheScreenChange(tester);
      expect(find.byType(BattleScreen), findsOneWidget);
      expect(AudioManager.instance.currentTrack, MusicTrack.battleEarly);
      music.clearTheRecord();

      await pressDeviceBack(tester);
      expect(find.byType(RetreatDialog), findsOneWidget);
      await confirmRetreat(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.baseAndGold]);
      expect(AudioManager.instance.currentTrack, MusicTrack.baseAndGold);
    });

    testWidgets('and the LATE track never follows the player out either', (
      tester,
    ) async {
      final set = battleToWhittleDown(count: 10);
      await pumpStackIntoBattle(tester, battle: set.battle);
      for (var i = 0; i < 7; i++) {
        killOff(set.battle, set.troops[i]);
        await tester.pump();
      }
      expect(AudioManager.instance.currentTrack, MusicTrack.battleLate);
      music.clearTheRecord();

      await pressDeviceBack(tester);
      expect(find.byType(RetreatDialog), findsOneWidget);
      await confirmRetreat(tester);

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.baseAndGold]);
    });
  });

  group('7. rows 29-31: the credit roll and the Game Over screen', () {
    testWidgets('the roll runs into the Game Over screen without a restart', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(const MaterialApp(home: CreditRollScreen()));
      await tester.pump();

      expect(music.tracksAsked, <MusicTrack>[MusicTrack.gameOverCredits]);

      await tester.pump(CreditRollScreen.rollSeconds);
      await tester.pump();
      await letTheScreenChange(tester);
      await letTheScreenChange(tester);

      expect(find.byType(GameOverScreen), findsOneWidget);
      expect(
        music.tracksAsked,
        <MusicTrack>[MusicTrack.gameOverCredits],
        reason: 'one track for both, so it carries on rather than restarting',
      );
      expect(music.stops, 0);
    });

    testWidgets('the Game Over screen goes on to the menu track', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(const MaterialApp(home: GameOverScreen()));
      await tester.pump();
      music.clearTheRecord();

      await tester.tap(find.byType(GameOverScreen));
      await letTheScreenChange(tester);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.mainMenu]);
    });
  });

  group('8. a missing track file', () {
    test('asking for one keeps the music that is playing', () async {
      final audio = AudioManager.instance;
      music.brokenFiles.add(MusicTrack.battleLate.fileName);

      await audio.playTrack(MusicTrack.battleEarly);
      expect(audio.currentTrack, MusicTrack.battleEarly);

      await audio.playTrack(MusicTrack.battleLate);

      expect(audio.currentTrack, MusicTrack.battleEarly);
      expect(audio.isMissing(MusicTrack.battleLate), isTrue);
      expect(music.musicAsked, <String>[MusicTrack.battleEarly.fileName]);
    });

    test(
      'asking again is refused before the audio system is troubled',
      () async {
        final audio = AudioManager.instance;
        music.brokenFiles.add(MusicTrack.gameOverCredits.fileName);

        await audio.playTrack(MusicTrack.mainMenu);
        await audio.playTrack(MusicTrack.gameOverCredits);
        await audio.playTrack(MusicTrack.gameOverCredits);

        expect(audio.currentTrack, MusicTrack.mainMenu);
        expect(music.musicAsked, <String>[MusicTrack.mainMenu.fileName]);
      },
    );

    test('the trigger works the moment the file exists', () async {
      final audio = AudioManager.instance;
      music.brokenFiles.add(MusicTrack.battleLate.fileName);
      await audio.playTrack(MusicTrack.battleEarly);
      await audio.playTrack(MusicTrack.battleLate);
      expect(audio.currentTrack, MusicTrack.battleEarly);

      music.brokenFiles.clear();
      audio.forgetMissingFiles();
      await audio.playTrack(MusicTrack.battleLate);

      expect(audio.currentTrack, MusicTrack.battleLate);
      expect(music.musicAsked.last, MusicTrack.battleLate.fileName);
    });

    testWidgets('a battle with no late track keeps playing the early one', (
      tester,
    ) async {
      music.brokenFiles.add(MusicTrack.battleLate.fileName);
      final set = battleToWhittleDown(count: 10);
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: BattleScreen(battle: set.battle)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      for (var i = 0; i < 7; i++) {
        killOff(set.battle, set.troops[i]);
        await tester.pump();
      }

      expect(set.battle.hasTurnedDesperate, isTrue);
      expect(
        AudioManager.instance.currentTrack,
        MusicTrack.battleEarly,
        reason: 'the battle carries on with the track it has',
      );
      expect(tester.takeException(), isNull);
    });

    test('startup finds which files are missing, and plays the rest', () async {
      final audio = AudioManager.instance;
      music
        ..failToLoad = true
        ..brokenFiles.add(MusicTrack.battleLate.fileName);

      await audio.init();

      expect(audio.missingFiles, <String>{MusicTrack.battleLate.fileName});
      expect(
        audio.isMissing(MusicTrack.mainMenu),
        isFalse,
        reason: 'one missing file must not take the other four with it',
      );
      expect(
        music.watchStarts,
        1,
        reason: 'the background / resume watch still starts',
      );
    });
  });

  group('9. row 15 and the master volume', () {
    testWidgets('going to the background and back does not restart it', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: GameState())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      music.clearTheRecord();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(music.tracksAsked, isEmpty);
      expect(music.stops, 0);
      expect(AudioManager.instance.currentTrack, MusicTrack.baseAndGold);
    });

    test('both battle tracks are asked for as LOOPING music', () async {
      final audio = AudioManager.instance;
      await audio.playTrack(MusicTrack.battleEarly);
      await audio.playTrack(MusicTrack.battleLate);

      expect(music.musicAsked, <String>[
        MusicTrack.battleEarly.fileName,
        MusicTrack.battleLate.fileName,
      ]);
      expect(music.effectsAsked, isEmpty);
    });

    test('the master volume reaches the late battle track too', () async {
      final audio = AudioManager.instance;
      await audio.setMasterVolume(100);
      await audio.playTrack(MusicTrack.battleLate);
      music.clearTheRecord();

      await audio.setMasterVolume(40);

      expect(audio.masterVolume, 40);
      expect(music.volumeChanges, <double>[musicVolume * 0.4]);
      expect(
        music.musicAsked,
        isEmpty,
        reason: 'the volume changes under the track, it does not restart it',
      );
      await audio.setMasterVolume(100);
    });
  });
}
