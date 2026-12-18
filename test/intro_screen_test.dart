import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';
import 'package:nha_hau_le/game/placeholder_images.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/credit_roll_screen.dart';
import 'package:nha_hau_le/screens/intro_crawl.dart';
import 'package:nha_hau_le/screens/intro_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/contained_image.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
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

Future<void> untilTheCrawlStarts(WidgetTester tester) async {
  await tester.pump(introFirstImageAlone + const Duration(milliseconds: 20));
  await tester.pump(introTextFadeIn + const Duration(milliseconds: 20));
}

ContainedImage? courtPicture(WidgetTester tester) {
  final pictures = tester.widgetList<ContainedImage>(
    find.byType(ContainedImage),
  );
  for (final picture in pictures) {
    if (picture.assetPath == PlaceholderImages.introCourt) {
      return picture;
    }
  }
  return null;
}

double writingTop(WidgetTester tester) =>
    tester.getTopLeft(find.text(IntroScreen.paragraphOne)).dy;

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('1. the crawl arithmetic', () {
    test('a word is a word, and a joining dash separates two', () {
      expect(countWords('one two three'), 3);
      expect(countWords('half-brother'), 1);
      expect(countWords('centuries-old rivalry'), 2);
      expect(countWords('expedition\u2014one'), 2);
      expect(countWords('   '), 0);
    });

    test('the introduction is 130 English words', () {
      expect(countWords(GameStrings.introParagraphOne.en), 55);
      expect(countWords(GameStrings.introParagraphTwo.en), 75);
      expect(IntroScreen.timingWordCount, 130);
    });

    test('the reading speed is 238 x 0.8 = 190.4 words a minute', () {
      expect(readingWordsPerMinute, 238);
      expect(readingSpeedFactor, 0.8);
      expect(crawlWordsPerMinute, closeTo(190.4, 0.0001));
    });

    test('130 words take about 41 seconds to read', () {
      final reading = readingTimeFor(IntroScreen.timingWordCount);
      expect(reading.inMilliseconds / 1000, closeTo(130 / 190.4 * 60, 0.01));
      expect(reading.inMilliseconds / 1000, closeTo(40.97, 0.05));
    });

    test('the block travels its own height in exactly the reading time', () {
      const height = 400.0;
      final speed = crawlPixelsPerSecond(
        blockHeight: height,
        words: IntroScreen.timingWordCount,
      );
      final reading =
          readingTimeFor(IntroScreen.timingWordCount).inMicroseconds / 1000000;

      expect(height / speed, closeTo(reading, 0.001));
    });

    test('the whole crawl is the head start plus the height, at that '
        'same speed', () {
      const height = 400.0;
      const startTop = 100.0;
      final speed = crawlPixelsPerSecond(
        blockHeight: height,
        words: IntroScreen.timingWordCount,
      );
      final total = crawlTimeFor(
        blockHeight: height,
        startTop: startTop,
        words: IntroScreen.timingWordCount,
      );

      expect(
        total.inMicroseconds / 1000000,
        closeTo((startTop + height) / speed, 0.001),
      );
      expect(
        total,
        greaterThan(readingTimeFor(IntroScreen.timingWordCount)),
        reason: 'it has the head start to climb as well as its own height',
      );
    });

    test('the Vietnamese is timed by the ENGLISH word count', () {
      final vietnamese =
          countWords(GameStrings.introParagraphOne.vi) +
          countWords(GameStrings.introParagraphTwo.vi);
      expect(vietnamese, isNot(130));

      currentLanguage = GameLanguage.vietnamese;
      expect(IntroScreen.timingWordCount, 130);
      currentLanguage = GameLanguage.english;
      expect(IntroScreen.timingWordCount, 130);
      currentLanguage = GameLanguage.vietnamese;
    });

    test('the writing starts with paragraph one and a quarter of two', () {
      expect(introSecondParagraphVisibleFraction, 0.25);
      final top = crawlStartTop(
        screenHeight: 500,
        firstParagraphHeight: 150,
        secondParagraphHeight: 200,
        paragraphGap: introParagraphGap,
      );
      expect(top, closeTo((500 - 226) / 2, 0.001));
    });

    test('on a screen too short for that, it starts at the very top', () {
      final top = crawlStartTop(
        screenHeight: 100,
        firstParagraphHeight: 300,
        secondParagraphHeight: 200,
        paragraphGap: introParagraphGap,
      );
      expect(top, 0, reason: 'the first line is never cut off above');
    });
  });

  group('2. the writing on screen', () {
    testWidgets('it is the credit roll\'s size, from the one config value', (
      tester,
    ) async {
      await pumpIntro(tester);

      expect(IntroScreen.textStyle.fontSize, crawlStoryTextSize);
      expect(CreditRollScreen.storyTextSize, crawlStoryTextSize);
      expect(
        IntroScreen.textStyle.fontSize,
        CreditRollScreen.storyTextSize,
        reason: 'the two crawls must always read the same size',
      );
    });

    testWidgets('both paragraphs are there, in the game\'s language', (
      tester,
    ) async {
      await pumpIntro(tester);

      expect(find.text(GameStrings.introParagraphOne.vi), findsOneWidget);
      expect(find.text(GameStrings.introParagraphTwo.vi), findsOneWidget);
    });

    testWidgets('it fades in, and only then starts to climb', (tester) async {
      await pumpIntro(tester);
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0);

      await untilTheCrawlStarts(tester);
      final startedAt = writingTop(tester);

      await tester.pump(const Duration(seconds: 5));

      expect(
        writingTop(tester),
        lessThan(startedAt),
        reason: 'the writing climbs',
      );
    });

    testWidgets('it starts where the arithmetic says it should', (
      tester,
    ) async {
      await pumpIntro(tester);
      await untilTheCrawlStarts(tester);

      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final first = tester.getSize(find.text(IntroScreen.paragraphOne));
      final second = tester.getSize(find.text(IntroScreen.paragraphTwo));
      final expectedTop = crawlStartTop(
        screenHeight: screen.height,
        firstParagraphHeight: first.height,
        secondParagraphHeight: second.height,
        paragraphGap: introParagraphGap,
      );

      expect(writingTop(tester), lessThanOrEqualTo(expectedTop + 0.5));
      expect(writingTop(tester), greaterThan(expectedTop - 20));
    });
  });

  group('3. the two pictures', () {
    testWidgets('it opens on the portrait alone, contained', (tester) async {
      await pumpIntro(tester);

      final portrait = tester.widget<ContainedImage>(
        find.byType(ContainedImage).first,
      );
      expect(portrait.assetPath, PlaceholderImages.introPortrait);
      expect(portrait.scale, 1);
      expect(courtPicture(tester), isNull);
    });

    testWidgets('the court picture arrives two seconds into the crawl, '
        'zoomed in on the king', (tester) async {
      await pumpIntro(tester);
      await untilTheCrawlStarts(tester);

      await tester.pump(introImageSwapDelay - const Duration(milliseconds: 50));
      expect(courtPicture(tester), isNull);

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 20));
      final court = courtPicture(tester);
      expect(court, isNotNull);
      expect(court!.scale, introZoomInScale);
      expect(court.focusX, introZoomFocusX);
      expect(court.focusY, introZoomFocusY);
      expect(
        court.featherOpacity,
        0,
        reason: 'nothing to soften while it fills more than the screen',
      );
    });

    testWidgets('it is still the close-up when the cross-fade ends', (
      tester,
    ) async {
      await pumpIntro(tester);
      await untilTheCrawlStarts(tester);
      await tester.pump(introImageSwapDelay + const Duration(milliseconds: 20));
      await tester.pump(introCrossFade);

      final court = courtPicture(tester)!;
      expect(court.scale, introZoomInScale);
    });

    testWidgets('then it pulls back until the whole picture fits, '
        'feathered', (tester) async {
      await pumpIntro(tester);
      await untilTheCrawlStarts(tester);
      await tester.pump(introImageSwapDelay + const Duration(milliseconds: 20));
      await tester.pump(introCrossFade + const Duration(milliseconds: 20));

      await tester.pump(introZoomOut ~/ 2);
      final halfWay = courtPicture(tester)!;
      expect(halfWay.scale, lessThan(introZoomInScale));
      expect(halfWay.scale, greaterThan(1));

      await tester.pump(introZoomOut);
      final fitted = courtPicture(tester)!;
      expect(fitted.scale, closeTo(1, 0.001));
      expect(fitted.focusX, closeTo(0.5, 0.001));
      expect(fitted.focusY, closeTo(0.5, 0.001));
      expect(
        fitted.featherOpacity,
        closeTo(1, 0.001),
        reason: 'now there are edges, so they are softened',
      );
    });
  });

  group('4. where it sits in the flow', () {
    testWidgets('Start the game opens the introduction, not the campaigns', (
      tester,
    ) async {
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
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('and then Campaign Selection, with the introduction gone', (
      tester,
    ) async {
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

      await waitOutTheIntro(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(find.byType(IntroScreen), findsNothing);
    });

    testWidgets('so going back from Campaign Selection lands on the MENU, '
        'never on the introduction again', (tester) async {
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
      await waitOutTheIntro(tester);
      expect(find.byType(CampaignSelectScreen), findsOneWidget);

      await pressDeviceBack(tester);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.byType(IntroScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });

    testWidgets('the back gesture DURING the introduction returns to the '
        'menu', (tester) async {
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
      await tester.pump(introFirstImageAlone + introTextFadeIn);
      await tester.pump(const Duration(seconds: 3));
      expect(find.byType(IntroScreen), findsOneWidget);

      await pressDeviceBack(tester);

      expect(find.byType(MainMenuScreen), findsOneWidget);
      expect(find.byType(IntroScreen), findsNothing);
      expect(find.byType(CampaignSelectScreen), findsNothing);
    });
  });

  group('5. the retreat confirmation, reworded', () {
    test('the Vietnamese asks "Xác nhận lui binh?" now', () {
      expect(GameStrings.retreatWarning.vi, contains('Xác nhận lui binh?'));
      expect(
        GameStrings.retreatWarning.vi,
        isNot(contains('Bệ hạ có chắc')),
        reason: 'the old question is gone',
      );
      expect(GameStrings.retreatWarning.vi, startsWith('Lui binh lúc này'));
    });

    test('the English is unchanged', () {
      expect(GameStrings.retreatWarning.en, endsWith('Are you sure?'));
    });

    test('no other string still asks the old question', () {
      for (final entry in GameStrings.byKey.entries) {
        expect(
          entry.value.vi,
          isNot(contains('Bệ hạ có chắc')),
          reason: '${entry.key} still has the old wording',
        );
      }
    });
  });

  group('6. the music never changes', () {
    testWidgets('title, introduction and Campaign Selection are one '
        'unbroken track', (tester) async {
      final music = useRecordingMusicPlayer();
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: MainMenuScreen()));
      await tester.pumpAndSettle();
      expect(music.tracksAsked, <MusicTrack>[MusicTrack.mainMenu]);

      await tester.tap(find.byType(MainMenuScreen));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(GameButton, MainMenuScreen.newGameLabel),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await waitOutTheIntro(tester);

      expect(find.byType(CampaignSelectScreen), findsOneWidget);
      expect(
        music.tracksAsked,
        <MusicTrack>[MusicTrack.mainMenu],
        reason: 'asked for once, at the title screen, and never again',
      );
      expect(music.stops, 0);
      expect(AudioManager.instance.currentTrack, MusicTrack.mainMenu);
    });
  });
}
