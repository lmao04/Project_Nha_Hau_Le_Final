import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/battle/debug_battle.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/earn_gold_debug.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/settings_screen.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/settings/debug_mode.dart';
import 'package:nha_hau_le/settings/settings_store.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/text/language_scope.dart';
import 'package:nha_hau_le/widgets/debug_pin_dialog.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'debug_pin_test.dart' show dummyHash, dummyPin, dummySalt;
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

Future<SettingsStore> pumpSettings(
  WidgetTester tester, {
  GameState? gameState,
}) async {
  await useLandscapeScreen(tester);
  final settings = SettingsStore();
  await settings.load();
  await tester.pumpWidget(
    MaterialApp(
      home: SettingsScreen(settings: settings, gameState: gameState),
    ),
  );
  await tester.pumpAndSettle();
  return settings;
}

Future<void> unlockDebugMode(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () async {
            final unlocked = await DebugPinDialog.show(
              context: context,
              salt: dummySalt,
              expectedHash: dummyHash,
            );
            if (unlocked) {
              DebugMode.turnOn();
            }
          },
          child: const Text('unlock'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('unlock'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), dummyPin);
  await tester.pumpAndSettle();
}

Color debugBoxColour(WidgetTester tester) {
  final box = tester.widget<Container>(
    find
        .ancestor(
          of: find.text(GameStrings.debugMode.text),
          matching: find.byType(Container),
        )
        .first,
  );
  return (box.decoration! as BoxDecoration).color!;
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

  group('1. it opens and closes from every entry point', () {
    testWidgets('the title screen opens it, and Back closes it', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: MainMenuScreen()));
      await tester.pump();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(GameButton, GameStrings.settings.text),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.byType(MainMenuScreen), findsOneWidget);
    });

    testWidgets('the gear at the base opens it, and Back closes it', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final gameState = GameState();
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });

    testWidgets('and the device back gesture closes it too', (tester) async {
      await useLandscapeScreen(tester);
      final gameState = GameState();
      await tester.pumpWidget(
        MaterialApp(home: BaseScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.settings));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await pressDeviceBack(tester);

      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });

    testWidgets('it shows the three settings, top to bottom', (tester) async {
      await pumpSettings(tester);

      final language = tester
          .getCenter(find.text(GameStrings.language.text))
          .dy;
      final audio = tester.getCenter(find.text(GameStrings.audio.text)).dy;
      final debug = tester.getCenter(find.text(GameStrings.debugMode.text)).dy;

      expect(language, lessThan(audio));
      expect(audio, lessThan(debug));
      expect(find.byType(DropdownButton<GameLanguage>), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
    });
  });

  group('2. the language', () {
    testWidgets('the drop-down offers Vietnamese and English, in their own '
        'names', (tester) async {
      await pumpSettings(tester);

      await tester.tap(find.byType(DropdownButton<GameLanguage>));
      await tester.pumpAndSettle();

      expect(find.text('Tiếng Việt'), findsWidgets);
      expect(find.text('English'), findsWidgets);
    });

    testWidgets('picking English changes this screen at once', (tester) async {
      await pumpSettings(tester);
      expect(find.text('Ngôn ngữ'), findsOneWidget);

      await tester.tap(find.byType(DropdownButton<GameLanguage>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('English').last);
      await tester.pumpAndSettle();

      expect(currentLanguage, GameLanguage.english);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Ngôn ngữ'), findsNothing);
    });

    testWidgets('and changes a screen that was already open, not only this '
        'one', (tester) async {
      await useLandscapeScreen(tester);
      final gameState = GameState();
      final settings = SettingsStore();
      await tester.pumpWidget(
        LanguageScope(
          builder: (context) => MaterialApp(
            home: BaseScreen(gameState: gameState, settings: settings),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.widgetWithText(GameButton, GameStrings.launchAttack.vi),
        findsOneWidget,
      );

      await tester.tap(find.byIcon(Icons.settings));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await settings.setLanguage(GameLanguage.english);
      await tester.pump();
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.widgetWithText(GameButton, GameStrings.launchAttack.en),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(GameButton, GameStrings.launchAttack.vi),
        findsNothing,
      );
    });

    testWidgets('the choice is saved, and read back on the next launch', (
      tester,
    ) async {
      final settings = await pumpSettings(tester);
      await settings.setLanguage(GameLanguage.english);
      await tester.pumpAndSettle();

      currentLanguage = GameLanguage.vietnamese;
      final afterRestart = SettingsStore();
      await afterRestart.load();

      expect(currentLanguage, GameLanguage.english);
    });

    test('an unknown saved language falls back to the default', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SettingsStore.languageKey: 'klingon',
      });
      final settings = SettingsStore();
      await settings.load();
      expect(currentLanguage, SettingsStore.defaultLanguage);
    });
  });

  group('4. the Audio slider', () {
    testWidgets('it runs 0 to 100 and starts on the saved value', (
      tester,
    ) async {
      await pumpSettings(tester);

      final slider = tester.widget<Slider>(find.byType(Slider));
      expect(slider.min, 0);
      expect(slider.max, 100);
      expect(slider.value, SettingsStore.defaultVolume.toDouble());
    });

    testWidgets('dragging it applies at once, before the finger is lifted', (
      tester,
    ) async {
      await pumpSettings(tester);
      final slider = find.byType(Slider);

      await tester.drag(slider, const Offset(-600, 0));
      await tester.pump();

      expect(AudioManager.instance.masterVolume, 0);
      expect(
        AudioManager.instance.musicVolumeNow,
        0,
        reason: '0 mutes everything',
      );
    });

    testWidgets('and all the way up is full volume', (tester) async {
      await pumpSettings(tester);
      final slider = find.byType(Slider);

      await tester.drag(slider, const Offset(-600, 0));
      await tester.pump();
      await tester.drag(slider, const Offset(600, 0));
      await tester.pump();

      expect(AudioManager.instance.masterVolume, 100);
      expect(AudioManager.instance.musicVolumeNow, musicVolume);
    });

    testWidgets('the value is saved, and read back on the next launch', (
      tester,
    ) async {
      final settings = await pumpSettings(tester);

      await settings.setMasterVolume(35);
      final afterRestart = SettingsStore();
      await afterRestart.load();

      expect(afterRestart.masterVolume, 35);
    });

    test('anything outside 0 to 100 is pulled into it', () async {
      final settings = SettingsStore();
      await settings.setMasterVolume(-20);
      expect(settings.masterVolume, 0);
      await settings.setMasterVolume(500);
      expect(settings.masterVolume, 100);
    });

    test('the master volume scales the music, it does not replace it', () {
      AudioManager.instance.setMasterVolume(50);
      expect(AudioManager.instance.musicVolumeNow, musicVolume * 0.5);
      AudioManager.instance.setMasterVolume(100);
      expect(AudioManager.instance.musicVolumeNow, musicVolume);
    });
  });

  group('5. Debug Mode starts off', () {
    test('it is off before anything touches it', () {
      expect(DebugMode.isOn.value, isFalse);
    });

    test('and it is never saved, so every launch starts off', () async {
      DebugMode.turnOn();
      final store = await SharedPreferences.getInstance();
      expect(
        store.getKeys().any((key) => key.toLowerCase().contains('debug')),
        isFalse,
        reason: 'nothing about Debug Mode is written to the phone',
      );
    });

    testWidgets('its box is grey while it is off', (tester) async {
      await pumpSettings(tester);

      expect(DebugMode.isOn.value, isFalse);
      expect(debugBoxColour(tester), SettingsScreen.debugOffColour);
    });

    testWidgets('tapping it while off asks for the PIN', (tester) async {
      await pumpSettings(tester);

      await tester.tap(find.text(GameStrings.debugMode.text));
      await tester.pumpAndSettle();

      expect(find.byType(DebugPinDialog), findsOneWidget);
      expect(DebugMode.isOn.value, isFalse, reason: 'not yet');
    });

    testWidgets('a wrong PIN leaves it off and the popup open', (tester) async {
      await pumpSettings(tester);
      await tester.tap(find.text(GameStrings.debugMode.text));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '4321');
      await tester.pumpAndSettle();

      expect(find.byType(DebugPinDialog), findsOneWidget, reason: 'still open');
      expect(DebugMode.isOn.value, isFalse);
      expect(debugBoxColour(tester), SettingsScreen.debugOffColour);
    });

    testWidgets('Cancel closes the popup and leaves it off', (tester) async {
      await pumpSettings(tester);
      await tester.tap(find.text(GameStrings.debugMode.text));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(TextButton, GameStrings.cancel.text),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DebugPinDialog), findsNothing);
      expect(DebugMode.isOn.value, isFalse);
    });
  });

  group('6 and 7. once it is on', () {
    testWidgets('the box turns orange', (tester) async {
      await unlockDebugMode(tester);
      expect(DebugMode.isOn.value, isTrue);

      await pumpSettings(tester);
      expect(debugBoxColour(tester), SettingsScreen.debugOnColour);
    });

    testWidgets('the options themselves are not on this screen', (
      tester,
    ) async {
      await unlockDebugMode(tester);
      await pumpSettings(tester);

      expect(find.byKey(const Key('debugShowGoldNumbers')), findsNothing);
      expect(find.byKey(const Key('debugTestBattle')), findsNothing);
      expect(find.byKey(const Key('debugHealAllUnits')), findsNothing);
      expect(find.byKey(const Key('debugCredits')), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('tapping the box again turns it off with no PIN asked', (
      tester,
    ) async {
      await unlockDebugMode(tester);
      await pumpSettings(tester);
      expect(debugBoxColour(tester), SettingsScreen.debugOnColour);

      await tester.tap(find.text(GameStrings.debugMode.text));
      await tester.pumpAndSettle();

      expect(find.byType(DebugPinDialog), findsNothing, reason: 'no PIN');
      expect(DebugMode.isOn.value, isFalse);
      expect(debugBoxColour(tester), SettingsScreen.debugOffColour);
    });
  });

  group('8. the test battle the debug option starts', () {
    test('the test battle is handed nothing it could write back to', () {
      final battle = buildDebugBattle();
      expect(battle.campaign, debugBattleCampaign);
      expect(battle.playerIsAttacking, isTrue);
      final mine = battle.units
          .where((unit) => unit.side == BattleRole.offense)
          .length;
      final theirs = battle.units
          .where((unit) => unit.side == BattleRole.defense)
          .length;
      expect(mine, theirs);
      expect(mine, greaterThan(0));
    });
  });

  group('9. turning it off from here takes the options with it', () {
    testWidgets('the gold numbers go back off', (tester) async {
      await unlockDebugMode(tester);
      await pumpSettings(tester);
      expect(debugShowGoldNumbers, isTrue, reason: 'on with Debug Mode');

      await tester.tap(find.text(GameStrings.debugMode.text));
      await tester.pumpAndSettle();

      expect(DebugMode.isOn.value, isFalse);
      expect(debugShowGoldNumbers, isFalse, reason: 'its effect is undone');
    });
  });

  group('10. the content sits in a box in the middle', () {
    testWidgets('it is no wider than the limit, with a margin either side', (
      tester,
    ) async {
      await pumpSettings(tester);

      final screen = tester.getSize(find.byType(SettingsScreen));
      final list = tester.getRect(find.byType(ListView));
      expect(
        list.width,
        lessThanOrEqualTo(settingsContentMaxWidth),
        reason: 'the box is limited',
      );
      expect(
        list.width,
        lessThan(screen.width),
        reason: 'and narrower than the screen',
      );
      expect(list.left, greaterThan(0));
      expect(
        (list.left - (screen.width - list.right)).abs(),
        lessThan(1),
        reason: 'centred',
      );
      final language = tester.getRect(find.text(GameStrings.language.text));
      expect(language.left, greaterThan(screen.width * 0.2));
    });

    testWidgets('a label and its value are close together, not flung to the '
        'edges', (tester) async {
      await pumpSettings(tester);

      final label = tester.getRect(find.text(GameStrings.language.text));
      final dropdown = tester.getRect(
        find.byType(DropdownButton<GameLanguage>),
      );
      final screen = tester.getSize(find.byType(SettingsScreen));
      expect(
        dropdown.right - label.left,
        lessThanOrEqualTo(settingsContentMaxWidth),
      );
      expect(dropdown.right - label.left, lessThan(screen.width * 0.6));
    });

    testWidgets('the writing is four pixels bigger than it was', (
      tester,
    ) async {
      await pumpSettings(tester);

      expect(settingsTextSize, 20, reason: 'it was 16');
      for (final words in <String>[
        GameStrings.language.text,
        GameStrings.audio.text,
        GameStrings.debugMode.text,
      ]) {
        final text = tester.widget<Text>(find.text(words));
        expect(text.style!.fontSize, settingsTextSize, reason: words);
      }
    });
  });
}
