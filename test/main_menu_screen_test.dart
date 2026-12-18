import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/settings_screen.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/game_title_block.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

TitleBlockStyle styleOf(WidgetTester tester) =>
    tester.widget<GameTitleBlock>(find.byType(GameTitleBlock)).style;

Future<CampaignProgress> pumpTitleScreen(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  final progress = CampaignProgress();
  await progress.load();

  await tester.pumpWidget(
    MaterialApp(home: MainMenuScreen(progress: progress)),
  );
  await tester.pump();
  return progress;
}

Future<void> tapEmptySpace(WidgetTester tester) async {
  await tester.tapAt(const Offset(60, 60));
  await tester.pump();
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('1. the title screen', () {
    testWidgets('shows the title, the subtitle and the tap prompt', (
      tester,
    ) async {
      await pumpTitleScreen(tester);

      expect(find.text(GameTitleBlock.title), findsOneWidget);
      expect(find.text(GameStrings.gameTitle.text), findsOneWidget);
      expect(find.text(GameTitleBlock.subtitle), findsOneWidget);
      expect(find.text(GameStrings.gameSubtitle.text), findsOneWidget);
      expect(find.text(MainMenuScreen.tapPrompt), findsOneWidget);
      expect(find.text(GameStrings.tapTheScreen.text), findsOneWidget);
    });

    testWidgets('the title is big and bold, the subtitle smaller and not', (
      tester,
    ) async {
      await pumpTitleScreen(tester);

      final title = tester.widget<Text>(find.text(GameTitleBlock.title));
      final subtitle = tester.widget<Text>(find.text(GameTitleBlock.subtitle));

      expect(title.style!.fontWeight, FontWeight.bold);
      expect(title.style!.fontSize, TitleBlockStyle.titleState.titleSize);
      expect(subtitle.style!.fontSize, lessThan(title.style!.fontSize!));
      expect(subtitle.style!.fontWeight, isNot(FontWeight.bold));
    });

    testWidgets('the title block starts in the middle of the screen', (
      tester,
    ) async {
      await pumpTitleScreen(tester);

      final block = tester.getRect(find.byType(GameTitleBlock));
      expect(block.center.dy, closeTo(540 / 2, 20));
      expect(block.center.dx, closeTo(960 / 2, 1));
    });

    testWidgets('the prompt sits near the bottom, under the title', (
      tester,
    ) async {
      await pumpTitleScreen(tester);

      final prompt = tester.getCenter(find.text(MainMenuScreen.tapPrompt));
      final block = tester.getRect(find.byType(GameTitleBlock));

      expect(prompt.dy, greaterThan(block.bottom));
      expect(prompt.dy, greaterThan(540 * 0.7), reason: 'near the bottom');
    });

    testWidgets('the menu options are not there yet', (tester) async {
      await pumpTitleScreen(tester);

      expect(
        tester
            .widget<Opacity>(
              find
                  .ancestor(
                    of: find.widgetWithText(
                      GameButton,
                      MainMenuScreen.newGameLabel,
                    ),
                    matching: find.byType(Opacity),
                  )
                  .first,
            )
            .opacity,
        0,
      );
    });

    testWidgets('asks for the main_menu track', (tester) async {
      await pumpTitleScreen(tester);

      expect(AudioManager.instance.currentTrack, MusicTrack.mainMenu);
    });
  });

  group('2. the move up to the main menu', () {
    testWidgets('a tap on empty space starts it', (tester) async {
      await pumpTitleScreen(tester);
      final startedAt = tester.getRect(find.byType(GameTitleBlock));

      await tapEmptySpace(tester);
      await tester.pump(const Duration(milliseconds: 200));

      final partWay = tester.getRect(find.byType(GameTitleBlock));
      expect(partWay.center.dy, lessThan(startedAt.center.dy));
      expect(styleOf(tester).subtitleOpacity, lessThan(1));
      expect(styleOf(tester).subtitleOpacity, greaterThan(0.3));
    });

    testWidgets('the title ends up at the top of the screen', (tester) async {
      await pumpTitleScreen(tester);
      final startedAt = tester.getRect(find.byType(GameTitleBlock));

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      final ended = tester.getRect(find.byType(GameTitleBlock));
      expect(ended.top, lessThan(startedAt.top));
      expect(ended.top, lessThan(540 * 0.2), reason: 'at the top');
      expect(ended.center.dx, closeTo(960 / 2, 1), reason: 'still centred');
    });

    testWidgets('the subtitle fades from 100% to exactly 30%', (tester) async {
      await pumpTitleScreen(tester);
      expect(styleOf(tester).subtitleOpacity, 1.0);

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      expect(styleOf(tester).subtitleOpacity, 0.3);
    });

    testWidgets('the gap between the two lines collapses to 0', (tester) async {
      await pumpTitleScreen(tester);
      expect(styleOf(tester).gap, TitleBlockStyle.titleState.gap);
      expect(styleOf(tester).gap, greaterThan(0));

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      expect(styleOf(tester).gap, 0);
      final title = tester.getRect(find.text(GameTitleBlock.title));
      final subtitle = tester.getRect(find.text(GameTitleBlock.subtitle));
      expect(subtitle.top - title.bottom, closeTo(0, 1));
    });

    testWidgets('the title and subtitle end up smaller', (tester) async {
      await pumpTitleScreen(tester);

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      expect(styleOf(tester).titleSize, TitleBlockStyle.menuState.titleSize);
      expect(
        styleOf(tester).titleSize,
        lessThan(TitleBlockStyle.titleState.titleSize),
      );
      expect(
        styleOf(tester).subtitleSize,
        lessThan(TitleBlockStyle.titleState.subtitleSize),
      );
    });

    testWidgets('the tap prompt is gone for good', (tester) async {
      await pumpTitleScreen(tester);

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      final prompt = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.text(MainMenuScreen.tapPrompt),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(prompt.opacity, 0);

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();
      expect(styleOf(tester).subtitleOpacity, 0.3);
      expect(find.byType(GameTitleBlock), findsOneWidget);
    });

    testWidgets('nothing of the title screen is lost on the way', (
      tester,
    ) async {
      await pumpTitleScreen(tester);

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      expect(find.text(GameTitleBlock.title), findsOneWidget);
      expect(find.text(GameTitleBlock.subtitle), findsOneWidget);
    });
  });

  group('3. the main menu', () {
    testWidgets('shows both options, under the title', (tester) async {
      await pumpTitleScreen(tester);
      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      final newGame = find.widgetWithText(
        GameButton,
        MainMenuScreen.newGameLabel,
      );
      final settings = find.widgetWithText(
        GameButton,
        MainMenuScreen.settingsLabel,
      );
      expect(newGame, findsOneWidget);
      expect(settings, findsOneWidget);
      expect(find.text(GameStrings.startTheGame.text), findsOneWidget);
      expect(find.text(GameStrings.settings.text), findsOneWidget);

      final block = tester.getRect(find.byType(GameTitleBlock));
      expect(tester.getCenter(newGame).dy, greaterThan(block.bottom));
      expect(
        tester.getCenter(newGame).dy,
        lessThan(tester.getCenter(settings).dy),
      );
    });

    testWidgets('Cài đặt now opens the Settings screen', (tester) async {
      await pumpTitleScreen(tester);
      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(GameButton, MainMenuScreen.settingsLabel),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('Bắt đầu trò chơi opens the Campaign Selection screen', (
      tester,
    ) async {
      await pumpTitleScreen(tester);
      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(GameButton, MainMenuScreen.newGameLabel),
      );
      await tester.pumpAndSettle();
      await waitOutTheIntro(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.text(CampaignSelectScreen.title), findsOneWidget);
    });

    testWidgets('coming back to the menu puts the menu music back on', (
      tester,
    ) async {
      await pumpTitleScreen(tester);
      await tapEmptySpace(tester);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(GameButton, MainMenuScreen.newGameLabel),
      );
      await tester.pumpAndSettle();

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pumpAndSettle();

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(AudioManager.instance.currentTrack, MusicTrack.mainMenu);
      expect(styleOf(tester).subtitleOpacity, 0.3);
    });

    testWidgets('a tap on empty space on the menu does nothing', (
      tester,
    ) async {
      await pumpTitleScreen(tester);
      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      expect(find.byType(CampaignSelectScreen), findsNothing);
      expect(find.byType(MainMenuScreen), findsOneWidget);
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
      final progress = CampaignProgress();
      await progress.load();

      await tester.pumpWidget(
        MaterialApp(home: MainMenuScreen(progress: progress)),
      );
      await tester.pump();
      expect(find.text(MainMenuScreen.tapPrompt), findsOneWidget);

      await tapEmptySpace(tester);
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(GameButton, MainMenuScreen.newGameLabel),
        findsOneWidget,
      );
      expect(find.text(GameTitleBlock.title), findsOneWidget);
    });
  });
}
