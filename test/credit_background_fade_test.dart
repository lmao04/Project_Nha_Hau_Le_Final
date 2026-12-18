import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/game/placeholder_images.dart';
import 'package:nha_hau_le/screens/credit_roll_screen.dart';
import 'package:nha_hau_le/screens/game_over_screen.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/widgets/contained_image.dart';
import 'package:nha_hau_le/widgets/hold_to_skip.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

Future<void> pumpRoll(WidgetTester tester, {VoidCallback? onFinished}) async {
  await useLandscapeScreen(tester);
  await tester.pumpWidget(
    MaterialApp(home: CreditRollScreen(onFinished: onFinished)),
  );
  await tester.pump();
}

Future<void> rollTo(WidgetTester tester, double through) async {
  await tester.pump(CreditRollScreen.rollSeconds * through);
}

List<ContainedImage> backgrounds(WidgetTester tester) =>
    tester.widgetList<ContainedImage>(find.byType(ContainedImage)).toList();

double fadeNow(WidgetTester tester) {
  final story = find.byWidgetPredicate(
    (widget) =>
        widget is ContainedImage &&
        widget.assetPath == PlaceholderImages.creditsStoryBackground,
  );
  if (story.evaluate().isEmpty) {
    return 1;
  }
  final veil = find.ancestor(of: story, matching: find.byType(Opacity));
  if (veil.evaluate().isEmpty) {
    return 0;
  }
  return 1 - tester.widget<Opacity>(veil.first).opacity;
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('1. when it happens', () {
    test('it is two seconds long, from the config', () {
      expect(creditBackgroundFade, const Duration(seconds: 2));
      expect(
        CreditRollScreen.rollSeconds * CreditRollScreen.backgroundFadeShare,
        creditBackgroundFade,
      );
    });

    test('it starts exactly where the hard switch used to', () {
      expect(
        CreditRollScreen.backgroundSwapAt,
        CreditRollScreen.storyScreens / CreditRollScreen.travelScreens,
      );
      expect(
        CreditRollScreen.backgroundFadeEndsAt,
        greaterThan(CreditRollScreen.backgroundSwapAt),
      );
    });

    testWidgets('the story background is alone until that moment', (
      tester,
    ) async {
      await pumpRoll(tester, onFinished: () {});

      final atStart = backgrounds(tester);
      expect(atStart, hasLength(1));
      expect(
        atStart.single.assetPath,
        PlaceholderImages.creditsStoryBackground,
      );
      expect(fadeNow(tester), 0);

      await rollTo(tester, CreditRollScreen.backgroundSwapAt * 0.95);
      expect(backgrounds(tester), hasLength(1));
      expect(fadeNow(tester), 0);
    });

    testWidgets('both are on screen while it is happening', (tester) async {
      await pumpRoll(tester, onFinished: () {});
      await rollTo(
        tester,
        CreditRollScreen.backgroundSwapAt +
            CreditRollScreen.backgroundFadeShare / 2,
      );

      final midway = backgrounds(tester);
      expect(midway, hasLength(2));
      expect(
        midway.first.assetPath,
        PlaceholderImages.creditsNamesBackground,
        reason: 'the one being faded to sits underneath, already there',
      );
      expect(midway.last.assetPath, PlaceholderImages.creditsStoryBackground);
      expect(fadeNow(tester), closeTo(0.5, 0.1));
    });

    testWidgets('and only the names background is left afterwards', (
      tester,
    ) async {
      await pumpRoll(tester, onFinished: () {});
      await rollTo(
        tester,
        CreditRollScreen.backgroundFadeEndsAt +
            CreditRollScreen.backgroundFadeShare,
      );

      final after = backgrounds(tester);
      expect(after, hasLength(1));
      expect(after.single.assetPath, PlaceholderImages.creditsNamesBackground);
      expect(fadeNow(tester), 1);
    });

    testWidgets('it only ever goes one way, smoothly', (tester) async {
      await pumpRoll(tester, onFinished: () {});
      var last = 0.0;
      for (var step = 0; step <= 40; step++) {
        await tester.pump(CreditRollScreen.rollSeconds ~/ 40);
        final now = fadeNow(tester);
        expect(
          now,
          greaterThanOrEqualTo(last - 0.0001),
          reason: 'the fade never goes backwards',
        );
        expect(now, inInclusiveRange(0, 1));
        last = now;
      }
      expect(last, 1);
    });
  });

  group('2. no flash, no black frame, no jump', () {
    testWidgets('a whole background is painted on every frame of it', (
      tester,
    ) async {
      await pumpRoll(tester, onFinished: () {});
      await rollTo(tester, CreditRollScreen.backgroundSwapAt);
      for (var step = 0; step < 24; step++) {
        await tester.pump(creditBackgroundFade ~/ 24);
        expect(
          backgrounds(tester),
          isNotEmpty,
          reason: 'there is never a frame with no picture on it',
        );
        final under = backgrounds(tester).first;
        expect(under.featherOpacity, 1);
      }
    });

    testWidgets('the two land in exactly the same place', (tester) async {
      await pumpRoll(tester, onFinished: () {});
      await rollTo(
        tester,
        CreditRollScreen.backgroundSwapAt +
            CreditRollScreen.backgroundFadeShare / 2,
      );

      final pair = backgrounds(tester);
      expect(pair, hasLength(2));
      expect(pair.first.imageAspectRatio, pair.last.imageAspectRatio);
      expect(pair.first.scale, pair.last.scale);
      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(
        shownRect(
          screen: screen,
          imageAspectRatio: pair.first.imageAspectRatio,
        ),
        shownRect(screen: screen, imageAspectRatio: pair.last.imageAspectRatio),
      );
    });

    testWidgets('both stay contained, with feathered edges', (tester) async {
      tester.view.physicalSize = const Size(1920, 900);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(home: CreditRollScreen(onFinished: () {})),
      );
      await tester.pump();
      await rollTo(
        tester,
        CreditRollScreen.backgroundSwapAt +
            CreditRollScreen.backgroundFadeShare / 2,
      );

      for (final picture in backgrounds(tester)) {
        expect(picture.scale, 1, reason: 'contained, never zoomed');
        expect(picture.featherOpacity, 1, reason: 'soft edges, as before');
        expect(
          picture.imageAspectRatio,
          PlaceholderImages.creditsBackgroundAspect,
        );
      }
      final bands = tester
          .widgetList<DecoratedBox>(find.byType(DecoratedBox))
          .where((box) => (box.decoration as BoxDecoration).gradient != null)
          .length;
      expect(bands, 4, reason: 'two sides each, for the two pictures');
    });
  });

  group('3. everything else about the roll is unchanged', () {
    testWidgets('it uses the shared hold-to-skip widget now', (tester) async {
      await pumpRoll(tester, onFinished: () {});

      expect(find.byType(HoldToSkip), findsOneWidget);
      expect(
        tester.widget<HoldToSkip>(find.byType(HoldToSkip)).hold,
        CreditRollScreen.holdToSkip,
      );
    });

    testWidgets('holding for three seconds in the MIDDLE of the fade is '
        'safe', (tester) async {
      var finished = 0;
      await pumpRoll(tester, onFinished: () => finished++);
      await rollTo(
        tester,
        CreditRollScreen.backgroundSwapAt +
            CreditRollScreen.backgroundFadeShare / 2,
      );
      expect(fadeNow(tester), greaterThan(0));
      expect(fadeNow(tester), lessThan(1));

      final finger = await tester.startGesture(const Offset(400, 160));
      await tester.pump(CreditRollScreen.holdToSkip);
      await finger.up();
      await tester.pump();

      expect(finished, 1);
      await tester.pump(const Duration(seconds: 30));
      expect(finished, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the whole roll still ends on the Game Over screen', (
      tester,
    ) async {
      await pumpRoll(tester);
      await tester.pump(CreditRollScreen.rollSeconds);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.byType(GameOverScreen), findsOneWidget);
      expect(find.byType(CreditRollScreen), findsNothing);
    });

    testWidgets('and a roll with somewhere else to go still goes there', (
      tester,
    ) async {
      var finished = 0;
      await pumpRoll(tester, onFinished: () => finished++);

      await tester.pump(CreditRollScreen.rollSeconds);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(finished, 1, reason: 'the debug Credits button comes back');
      expect(find.byType(GameOverScreen), findsNothing);
    });
  });
}
