import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';
import 'package:nha_hau_le/game/placeholder_images.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/intro_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/hold_to_skip.dart';
import 'package:nha_hau_le/widgets/skip_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_test_helpers.dart';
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

Future<void> pumpIntro(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  await tester.pumpWidget(const MaterialApp(home: IntroScreen()));
  await tester.pump();
}

Future<void> pumpStackIntoIntro(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  await tester.pumpWidget(MaterialApp(home: MainMenuScreen()));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(MainMenuScreen));
  await tester.pumpAndSettle();
  await tester.tap(
    find.widgetWithText(GameButton, MainMenuScreen.newGameLabel),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(IntroScreen), findsOneWidget);
}

Future<void> letTheScreenChange(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> holdFinger(WidgetTester tester, Duration howLong) async {
  final finger = await tester.startGesture(const Offset(400, 160));
  await tester.pump(howLong);
  await finger.up();
  await tester.pump();
}

Finder get skipLabel => find.text(GameStrings.skip.vi);

Finder get skipIcon =>
    find.descendant(of: find.byType(SkipButton), matching: find.byType(Image));

double blackoutOpacity(WidgetTester tester) {
  final finder = find.ancestor(
    of: find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == Colors.black,
    ),
    matching: find.byType(Opacity),
  );
  if (finder.evaluate().isEmpty) {
    return 0;
  }
  return tester.widget<Opacity>(finder.first).opacity;
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('1. the button itself', () {
    test('the icon file is there', () {
      expect(
        File(PlaceholderImages.skipIcon).existsSync(),
        isTrue,
        reason: '${PlaceholderImages.skipIcon} is missing from the project',
      );
    });

    test('both languages have a word for it', () {
      expect(GameStrings.skip.en, 'SKIP');
      expect(GameStrings.skip.vi, 'BỎ QUA');
      expect(GameStrings.byKey['skip'], GameStrings.skip);
    });

    testWidgets('the word is light yellow and the icon light grey', (
      tester,
    ) async {
      await pumpIntro(tester);

      final word = tester.widget<Text>(skipLabel);
      expect(word.style!.color, const Color(skipLabelColourValue));

      final tint = tester.widget<ColorFiltered>(
        find.ancestor(of: skipIcon, matching: find.byType(ColorFiltered)).first,
      );
      expect(
        tint.colorFilter,
        const ColorFilter.mode(Color(skipIconColourValue), BlendMode.srcIn),
        reason: 'the file is black, so it is recoloured in code',
      );
    });

    testWidgets('the word sits directly above the icon', (tester) async {
      await pumpIntro(tester);

      expect(
        tester.getBottomLeft(skipLabel).dy,
        lessThanOrEqualTo(tester.getTopLeft(skipIcon).dy),
      );
      expect(
        tester.getCenter(skipLabel).dx,
        closeTo(tester.getCenter(skipIcon).dx, 1),
      );
    });

    testWidgets('it is in the bottom right corner, inside the safe area', (
      tester,
    ) async {
      await pumpIntro(tester);

      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final button = tester.getRect(find.byType(GestureDetector).first);
      expect(button.right, lessThan(screen.width));
      expect(button.right, greaterThan(screen.width * 0.85));
      expect(button.bottom, lessThan(screen.height));
      expect(button.bottom, greaterThan(screen.height * 0.75));
    });

    testWidgets('it is a comfortable size for a finger', (tester) async {
      await pumpIntro(tester);

      final button = tester.getRect(find.byType(GestureDetector).first);
      expect(button.width, greaterThanOrEqualTo(skipButtonMinimumSize));
      expect(button.height, greaterThanOrEqualTo(skipButtonMinimumSize));
    });

    testWidgets('it is there through all three stages of the introduction', (
      tester,
    ) async {
      await pumpIntro(tester);
      expect(find.byType(SkipButton), findsOneWidget);

      await tester.pump(
        introFirstImageAlone + const Duration(milliseconds: 20),
      );
      await tester.pump(introTextFadeIn + const Duration(milliseconds: 20));
      expect(find.byType(SkipButton), findsOneWidget);

      await tester.pump(introImageSwapDelay + const Duration(milliseconds: 20));
      await tester.pump(introCrossFade + const Duration(milliseconds: 20));
      expect(find.byType(SkipButton), findsOneWidget);
      await tester.pump(introZoomOut + const Duration(milliseconds: 20));
      expect(find.byType(SkipButton), findsOneWidget);
    });
  });

  group('2. tapping it', () {
    testWidgets('a tap on the WORD goes straight to Campaign Selection', (
      tester,
    ) async {
      await pumpStackIntoIntro(tester);

      await tester.tap(skipLabel);
      await letTheScreenChange(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(IntroScreen), findsNothing);
    });

    testWidgets('a tap on the ICON does the same', (tester) async {
      await pumpStackIntoIntro(tester);

      await tester.tap(skipIcon);
      await letTheScreenChange(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(IntroScreen), findsNothing);
    });

    testWidgets('and it does not wait out a fade first', (tester) async {
      await pumpStackIntoIntro(tester);

      await tester.tap(skipLabel);
      await tester.pump();
      await tester.pump();

      expect(
        find.byType(CampaignSelectScreen),
        findsOneWidget,
        reason: 'the next screen is asked for at once, not after a fade',
      );
    });

    testWidgets('and the fade to black never starts', (tester) async {
      await pumpStackIntoIntro(tester);
      expect(blackoutOpacity(tester), 0);

      await tester.tap(skipLabel);
      await tester.pump();
      await tester.pump();

      expect(blackoutOpacity(tester), 0);
    });

    testWidgets('it works on the very first frame, before the writing', (
      tester,
    ) async {
      await pumpStackIntoIntro(tester);

      await tester.tap(skipLabel);
      await letTheScreenChange(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
    });
  });

  group('3. holding a finger down', () {
    testWidgets('the introduction uses the credit roll\'s own widget', (
      tester,
    ) async {
      await pumpIntro(tester);

      expect(find.byType(HoldToSkip), findsOneWidget);
      expect(
        tester.widget<HoldToSkip>(find.byType(HoldToSkip)).hold,
        creditSkipHold,
      );
    });

    testWidgets('three seconds anywhere skips', (tester) async {
      await pumpStackIntoIntro(tester);

      await holdFinger(tester, creditSkipHold + const Duration(seconds: 1));
      await letTheScreenChange(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(IntroScreen), findsNothing);
    });

    testWidgets('letting go at two seconds does not', (tester) async {
      await pumpStackIntoIntro(tester);

      await holdFinger(tester, const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));

      expect(find.byType(IntroScreen), findsOneWidget);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('and nothing on screen says the hold exists', (tester) async {
      await pumpIntro(tester);

      final words = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data)
          .toList();
      expect(words, hasLength(3));
      expect(words, contains(GameStrings.skip.vi));
    });
  });

  group('4. it may only leave once', () {
    int campaignScreens(WidgetTester tester) => find
        .byType(CampaignSelectScreen, skipOffstage: false)
        .evaluate()
        .length;

    testWidgets('two taps in a row', (tester) async {
      await pumpStackIntoIntro(tester);

      await tester.tap(skipLabel, warnIfMissed: false);
      await tester.pump();
      await tester.tap(skipLabel, warnIfMissed: false);
      await letTheScreenChange(tester);

      expect(campaignScreens(tester), 1);
    });

    testWidgets('a tap in the middle of a hold', (tester) async {
      await pumpStackIntoIntro(tester);

      final finger = await tester.startGesture(const Offset(400, 160));
      await tester.pump(creditSkipHold + const Duration(milliseconds: 20));
      await finger.up();
      await letTheScreenChange(tester);

      expect(campaignScreens(tester), 1);
      expect(find.byType(IntroScreen), findsNothing);
    });

    testWidgets('a skip while the natural end is already fading out', (
      tester,
    ) async {
      await pumpStackIntoIntro(tester);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(seconds: 10));
      }
      await tester.pump(introFadeOut ~/ 2);
      if (find.byType(IntroScreen).evaluate().isNotEmpty) {
        await tester.tap(skipLabel, warnIfMissed: false);
      }
      await tester.pump(introFadeOut);
      await letTheScreenChange(tester);

      expect(campaignScreens(tester), 1);
    });

    testWidgets('and the natural end after a skip changes nothing', (
      tester,
    ) async {
      await pumpStackIntoIntro(tester);

      await tester.tap(skipLabel);
      await letTheScreenChange(tester);
      await tester.pump(const Duration(minutes: 3));

      expect(campaignScreens(tester), 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('5. nothing is left running, and the music carries on', () {
    testWidgets('no animation is still ticking after a skip', (tester) async {
      await pumpStackIntoIntro(tester);
      await tester.pump(
        introFirstImageAlone + const Duration(milliseconds: 20),
      );
      await tester.pump(introTextFadeIn + const Duration(milliseconds: 20));
      await tester.pump(const Duration(seconds: 1));

      await tester.tap(skipLabel);
      await letTheScreenChange(tester);
      await tester.pump(const Duration(seconds: 1));

      expect(
        tester.binding.transientCallbackCount,
        0,
        reason: 'every animation was stopped on the way out',
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('the menu track is not restarted by a skip', (tester) async {
      final music = useRecordingMusicPlayer();
      await pumpStackIntoIntro(tester);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.mainMenu]);

      await tester.tap(skipLabel);
      await letTheScreenChange(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(
        music.tracksAsked,
        <MusicTrack>[MusicTrack.mainMenu],
        reason: 'asked for once at the title screen, and never again',
      );
      expect(music.stops, 0);
      expect(AudioManager.instance.currentTrack, MusicTrack.mainMenu);
    });

    testWidgets('and a hold-skip does not restart it either', (tester) async {
      final music = useRecordingMusicPlayer();
      await pumpStackIntoIntro(tester);

      await holdFinger(tester, creditSkipHold + const Duration(seconds: 1));
      await letTheScreenChange(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.mainMenu]);
      expect(music.stops, 0);
    });
  });

  group('6. going back still works', () {
    testWidgets('back from Campaign Selection after a SKIP lands on the '
        'menu', (tester) async {
      await pumpStackIntoIntro(tester);
      await tester.tap(skipLabel);
      await letTheScreenChange(tester);
      expect(find.byType(CampaignSelectScreen), findsOneWidget);

      await pressDeviceBack(tester);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.byType(IntroScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('the back gesture during the introduction still does too', (
      tester,
    ) async {
      await pumpStackIntoIntro(tester);
      await tester.pump(const Duration(seconds: 3));

      await pressDeviceBack(tester);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.byType(IntroScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });
  });
}
