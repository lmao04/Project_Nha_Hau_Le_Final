import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/game/placeholder_images.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/credit_roll_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/settings_screen.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/settings/settings_store.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/contained_image.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/game_title_block.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

ContainedImage pictureOn(WidgetTester tester, {Finder? of}) {
  final finder = of == null
      ? find.byType(ContainedImage)
      : find.descendant(of: of, matching: find.byType(ContainedImage));
  return tester.widgetList<ContainedImage>(finder).first;
}

double titleMove(WidgetTester tester) {
  final style = tester
      .widget<GameTitleBlock>(find.byType(GameTitleBlock))
      .style;
  final start = TitleBlockStyle.titleState.titleSize;
  final end = TitleBlockStyle.menuState.titleSize;
  return (style.titleSize - start) / (end - start);
}

double expectedSaturation(double move) =>
    titleScreenStartSaturation + (1 - titleScreenStartSaturation) * move;

Future<void> pumpMenu(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  await tester.pumpWidget(MaterialApp(home: MainMenuScreen()));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('1. the title screen and the menu', () {
    testWidgets('the picture is behind it, contained', (tester) async {
      await pumpMenu(tester);

      final picture = pictureOn(tester);
      expect(picture.assetPath, PlaceholderImages.mainMenuBackground);
      expect(
        picture.imageAspectRatio,
        PlaceholderImages.mainMenuBackgroundAspect,
      );
      expect(picture.scale, 1, reason: 'contained, never zoomed or cropped');
    });

    testWidgets('it starts at 15% colour, almost grey', (tester) async {
      await pumpMenu(tester);

      expect(titleScreenStartSaturation, 0.15);
      expect(pictureOn(tester).saturation, titleScreenStartSaturation);
      expect(pictureOn(tester).brightness, 1, reason: 'grey, not dark');
    });

    testWidgets('the colour comes back on the SAME animation as the title', (
      tester,
    ) async {
      await pumpMenu(tester);
      await tester.tap(find.byType(MainMenuScreen));

      for (var i = 0; i < 8; i++) {
        await tester.pump(MainMenuScreen.titleToMenu ~/ 8);
        expect(
          pictureOn(tester).saturation,
          expectedSaturation(titleMove(tester)),
          reason: 'the colour and the title must move together',
        );
      }
    });

    testWidgets('and it is at full colour once the menu is there, and '
        'stays there', (tester) async {
      await pumpMenu(tester);
      await tester.tap(find.byType(MainMenuScreen));
      await tester.pumpAndSettle();

      expect(titleMove(tester), 1);
      expect(pictureOn(tester).saturation, 1);

      await tester.tap(find.byType(MainMenuScreen));
      await tester.pumpAndSettle();
      expect(pictureOn(tester).saturation, 1);
    });
  });

  group('2. the Settings screen', () {
    testWidgets('opened from the MENU it is dark at once, with no fade', (
      tester,
    ) async {
      await pumpMenu(tester);
      await tester.tap(find.byType(MainMenuScreen));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(GameButton, MainMenuScreen.settingsLabel),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(SettingsScreen), findsOneWidget);
      final picture = pictureOn(tester, of: find.byType(SettingsScreen));
      expect(settingsBackgroundBrightness, 0.15);
      expect(picture.brightness, settingsBackgroundBrightness);
      expect(
        picture.saturation,
        1,
        reason: 'full colour, only the light turned down',
      );
    });

    testWidgets('and the menu is bright again the moment it is closed', (
      tester,
    ) async {
      await pumpMenu(tester);
      await tester.tap(find.byType(MainMenuScreen));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(GameButton, MainMenuScreen.settingsLabel),
      );
      await tester.pumpAndSettle();

      Navigator.of(tester.element(find.byType(SettingsScreen))).pop();
      await tester.pumpAndSettle();

      expect(find.byType(SettingsScreen), findsNothing);
      final picture = pictureOn(tester, of: find.byType(MainMenuScreen));
      expect(picture.brightness, 1);
      expect(picture.saturation, 1, reason: 'the menu is in full colour');
    });

    testWidgets('opened from the BASE screen gear it looks the same', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: GameState())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ContainedImage), findsNothing);

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pump();
      await tester.pump();

      expect(find.byType(SettingsScreen), findsOneWidget);
      final picture = pictureOn(tester, of: find.byType(SettingsScreen));
      expect(picture.brightness, settingsBackgroundBrightness);
      expect(picture.saturation, 1);
    });

    testWidgets('and the base screen is unchanged when it closes', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: GameState())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      Navigator.of(tester.element(find.byType(SettingsScreen))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BaseScreen), findsOneWidget);
      expect(
        find.byType(ContainedImage),
        findsNothing,
        reason: 'the base screen looks exactly as it did before',
      );
    });

    testWidgets('the settings still read over the dark picture', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(settings: SettingsStore())),
      );
      await tester.pumpAndSettle();

      expect(find.text(GameStrings.language.text), findsOneWidget);
      expect(find.text(GameStrings.audio.text), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text(GameStrings.debugMode.text), findsOneWidget);
      expect(find.byType(ContainedImage), findsOneWidget);
    });
  });

  group('3. the credit roll backgrounds', () {
    testWidgets('they are contained now, not cropped to fill', (tester) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(const MaterialApp(home: CreditRollScreen()));
      await tester.pump();

      final picture = pictureOn(tester);
      expect(picture.assetPath, PlaceholderImages.creditsStoryBackground);
      expect(
        picture.imageAspectRatio,
        PlaceholderImages.creditsBackgroundAspect,
      );
      expect(picture.scale, 1);
    });
  });
}
