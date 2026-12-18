import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/game/earn_gold_attempt.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/earn_gold_debug.dart';
import 'package:nha_hau_le/game/earn_gold_game.dart';
import 'package:nha_hau_le/game/gold_target.dart';
import 'package:nha_hau_le/game/swipe_guide_hand.dart';
import 'package:nha_hau_le/screens/earn_gold_screen.dart';
import 'package:nha_hau_le/settings/settings_store.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

GoldTarget? currentTarget(EarnGoldGame game) =>
    game.world.children.whereType<GoldTarget>().firstOrNull;

Future<SettingsStore> loadedSettings() async {
  final settings = SettingsStore();
  await settings.load();
  return settings;
}

int _attemptsOpened = 0;

Future<EarnGoldGame> pumpGuide(
  WidgetTester tester, {
  required SettingsStore settings,
}) async {
  await useLandscapeScreen(tester);
  final gameState = GameState()..useEarnGoldAttempt();
  _attemptsOpened++;

  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey<int>(_attemptsOpened),
      home: EarnGoldScreen(
        key: ValueKey<int>(_attemptsOpened),
        gameState: gameState,
        settings: settings,
        attempt: EarnGoldAttempt(random: fixedPlanRandom),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 60));

  return tester
      .widget<GameWidget<EarnGoldGame>>(find.byType(GameWidget<EarnGoldGame>))
      .game!;
}

Future<void> waitForNextTarget(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump(const Duration(milliseconds: 30));
}

Future<SlideTarget?> nextSlide(WidgetTester tester, EarnGoldGame game) async {
  for (var i = 0; i < 40; i++) {
    final target = currentTarget(game);
    if (target is SlideTarget) {
      return target;
    }
    if (target == null && game.world.children.isEmpty) {
      return null;
    }
    target?.succeed();
    await tester.pump();
    await waitForNextTarget(tester);
  }
  return null;
}

Future<List<bool>> guidedFlagsThroughAttempt(
  WidgetTester tester,
  EarnGoldGame game,
) async {
  final flags = <bool>[];
  for (var i = 0; i < 40; i++) {
    final slide = await nextSlide(tester, game);
    if (slide == null) {
      break;
    }
    flags.add(slide.isGuided);
    slide.succeed();
    await tester.pump();
    await waitForNextTarget(tester);
  }
  return flags;
}

Future<void> settleTimers(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    debugShowGoldNumbers = false;
    currentCampaign = 1;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() {
    debugShowGoldNumbers = true;
    currentCampaign = 1;
  });

  group('1. the numbers and the flag', () {
    test('three swipes are guided, in campaign 1 only', () {
      expect(earnGoldGuidedSwipes, 3);
      expect(swipeGuideCampaign, 1);
    });

    test('a fresh phone has the guide still to come', () async {
      final settings = await loadedSettings();

      expect(settings.swipeGuideUsed, isFalse);
      expect(settings.isSwipeGuideDue, isTrue);
    });

    test('a store that has not been read never asks for the guide', () {
      final settings = SettingsStore();

      expect(settings.isLoaded, isFalse);
      expect(settings.isSwipeGuideDue, isFalse);
    });

    test('marking it used sticks, and sticks on the phone too', () async {
      final settings = await loadedSettings();

      await settings.markSwipeGuideUsed();

      expect(settings.isSwipeGuideDue, isFalse);
      final store = await SharedPreferences.getInstance();
      expect(store.getBool(SettingsStore.swipeGuideUsedKey), isTrue);

      final afterRestart = await loadedSettings();
      expect(afterRestart.isSwipeGuideDue, isFalse);
    });
  });

  group('2. the first attempt guides up to three swipes', () {
    testWidgets('the game is handed three guides', (tester) async {
      final game = await pumpGuide(tester, settings: await loadedSettings());

      expect(game.guidedSwipes, earnGoldGuidedSwipes);

      await settleTimers(tester);
    });

    testWidgets('the first three swipes are guided and the fourth is not', (
      tester,
    ) async {
      final game = await pumpGuide(tester, settings: await loadedSettings());

      final flags = await guidedFlagsThroughAttempt(tester, game);

      expect(flags.length, 4, reason: 'the fixed plan holds four slides');
      expect(flags, <bool>[true, true, true, false]);
      expect(game.guidesLeft, 0, reason: 'all three were handed out');

      await settleTimers(tester);
    });

    testWidgets('a guided swipe shows the pointing hand', (tester) async {
      final game = await pumpGuide(tester, settings: await loadedSettings());

      final slide = (await nextSlide(tester, game))!;

      expect(slide.isGuided, isTrue);
      expect(slide.guideHand, isNotNull);
      expect(
        slide.children.whereType<SwipeGuideHand>().length,
        1,
        reason: 'one hand, not one per frame',
      );

      await settleTimers(tester);
    });

    testWidgets('the hand travels along the line, in the swipe direction', (
      tester,
    ) async {
      final game = await pumpGuide(tester, settings: await loadedSettings());
      final slide = (await nextSlide(tester, game))!;
      final hand = slide.guideHand!;

      final start = slide.linePoints.first;
      final heading = (slide.linePoints[1] - start)..normalize();

      expect(
        hand.position.distanceTo(start),
        lessThan(swipeGuideHandSize),
        reason: 'it begins at the start of the line',
      );

      final before = (hand.position - start).dot(heading);
      await tester.pump(
        Duration(milliseconds: (swipeGuideLoopSeconds * 1000 / 3).round()),
      );
      final after = (hand.position - start).dot(heading);

      expect(after, greaterThan(before), reason: 'it moved along the line');
      expect(
        hand.progress,
        greaterThan(0),
        reason: 'it is part way through its journey',
      );

      await settleTimers(tester);
    });

    testWidgets('the hand goes back to the start and sets off again', (
      tester,
    ) async {
      final game = await pumpGuide(tester, settings: await loadedSettings());
      final slide = (await nextSlide(tester, game))!;
      final hand = slide.guideHand!;
      final start = slide.linePoints.first;

      await tester.pump(
        Duration(milliseconds: (swipeGuideLoopSeconds * 1000).round() - 50),
      );
      expect(hand.progress, greaterThan(0.9));
      final farAway = hand.position.distanceTo(start);

      await tester.pump(
        Duration(milliseconds: (swipeGuideRestSeconds * 1000).round() + 60),
      );
      expect(
        hand.position.distanceTo(start),
        lessThan(farAway),
        reason: 'back at the start, ready to show the swipe again',
      );

      await settleTimers(tester);
    });
  });

  group('3. a guided swipe stops the clock', () {
    testWidgets('its countdown never runs down', (tester) async {
      final game = await pumpGuide(tester, settings: await loadedSettings());
      final slide = (await nextSlide(tester, game))!;

      expect(slide.isTimerPaused, isTrue);
      expect(slide.timeLeftFraction, 1);

      await tester.pump(
        Duration(milliseconds: (slide.lifeSeconds * 3000).round()),
      );

      expect(slide.timeLeftFraction, 1, reason: 'the bar is still full');
      expect(
        currentTarget(game),
        same(slide),
        reason: 'and the swipe is still waiting to be traced',
      );

      await settleTimers(tester);
    });

    testWidgets('tracing it earns the gold and starts the clock again', (
      tester,
    ) async {
      final game = await pumpGuide(tester, settings: await loadedSettings());
      final guided = (await nextSlide(tester, game))!;

      await tester.pump(
        Duration(milliseconds: (guided.lifeSeconds * 2000).round()),
      );
      guided.succeed();
      await tester.pump();
      await waitForNextTarget(tester);

      expect(game.attempt.earned, greaterThanOrEqualTo(200));

      final next = currentTarget(game)!;
      if (!(next is SlideTarget && next.isGuided)) {
        final was = next.timeLeftFraction;
        await tester.pump(const Duration(milliseconds: 200));
        expect(next.timeLeftFraction, lessThan(was));
      }

      await settleTimers(tester);
    });

    testWidgets('taps are not guided and still run out of time', (
      tester,
    ) async {
      final game = await pumpGuide(tester, settings: await loadedSettings());

      final first = currentTarget(game)!;
      expect(first, isA<TapTarget>());
      expect(first.isTimerPaused, isFalse);

      await tester.pump(
        Duration(milliseconds: (first.lifeSeconds * 1000).ceil() + 100),
      );

      expect(
        game.attempt.gesturesDone,
        1,
        reason: 'the tap ran out of time, exactly as it always did',
      );
      expect(game.attempt.earned, 0);

      await settleTimers(tester);
    });
  });

  group('4. it never happens twice', () {
    testWidgets('starting the attempt uses the guide up at once', (
      tester,
    ) async {
      final settings = await loadedSettings();

      await pumpGuide(tester, settings: settings);

      expect(
        settings.swipeGuideUsed,
        isTrue,
        reason: 'used the moment the attempt starts, not when it ends',
      );
      final store = await SharedPreferences.getInstance();
      expect(store.getBool(SettingsStore.swipeGuideUsedKey), isTrue);

      await settleTimers(tester);
    });

    testWidgets('a second attempt gets no guides at all', (tester) async {
      final settings = await loadedSettings();

      final first = await pumpGuide(tester, settings: settings);
      final slide = (await nextSlide(tester, first))!;
      expect(slide.isGuided, isTrue);
      slide.succeed();
      await tester.pump();
      expect(first.guidesLeft, 2, reason: 'two guides left on the table');
      await settleTimers(tester);

      final second = await pumpGuide(tester, settings: settings);
      expect(second.guidedSwipes, 0);
      expect(second.guidesLeft, 0);

      final flags = await guidedFlagsThroughAttempt(tester, second);
      expect(flags, isNotEmpty);
      expect(flags.any((guided) => guided), isFalse);

      await settleTimers(tester);
    });

    testWidgets('a restart does not bring it back', (tester) async {
      await pumpGuide(tester, settings: await loadedSettings());
      await settleTimers(tester);

      final afterRestart = await loadedSettings();
      expect(afterRestart.isSwipeGuideDue, isFalse);

      final game = await pumpGuide(tester, settings: afterRestart);
      expect(game.guidedSwipes, 0);

      await settleTimers(tester);
    });

    testWidgets('leaving the attempt early does not bring it back', (
      tester,
    ) async {
      final settings = await loadedSettings();
      await pumpGuide(tester, settings: settings);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump();

      expect(settings.isSwipeGuideDue, isFalse);
      final game = await pumpGuide(tester, settings: settings);
      expect(game.guidedSwipes, 0);

      await settleTimers(tester);
    });

    testWidgets('a Game Over does not bring it back either', (tester) async {
      final settings = await loadedSettings();
      await pumpGuide(tester, settings: settings);
      await settleTimers(tester);

      final store = await SharedPreferences.getInstance();
      expect(store.getBool(SettingsStore.swipeGuideUsedKey), isTrue);

      final game = await pumpGuide(tester, settings: await loadedSettings());
      expect(game.guidedSwipes, 0);

      await settleTimers(tester);
    });
  });

  group('5. campaigns 2 and 3 are never guided', () {
    testWidgets('campaign 2 gets no guide, even on a fresh phone', (
      tester,
    ) async {
      currentCampaign = 2;
      final settings = await loadedSettings();
      expect(settings.isSwipeGuideDue, isTrue, reason: 'the phone is fresh');

      final game = await pumpGuide(tester, settings: settings);

      expect(game.guidedSwipes, 0);
      final slide = (await nextSlide(tester, game))!;
      expect(slide.isGuided, isFalse);
      expect(slide.guideHand, isNull);
      expect(slide.isTimerPaused, isFalse);

      await settleTimers(tester);
    });

    testWidgets('campaign 3 gets no guide either', (tester) async {
      currentCampaign = 3;
      final game = await pumpGuide(tester, settings: await loadedSettings());

      expect(game.guidedSwipes, 0);

      await settleTimers(tester);
    });

    testWidgets('and campaign 2 leaves the flag alone for campaign 1', (
      tester,
    ) async {
      currentCampaign = 2;
      final settings = await loadedSettings();
      await pumpGuide(tester, settings: settings);
      await settleTimers(tester);

      expect(settings.isSwipeGuideDue, isTrue);

      currentCampaign = 1;
      final game = await pumpGuide(tester, settings: settings);
      expect(game.guidedSwipes, earnGoldGuidedSwipes);

      await settleTimers(tester);
    });
  });
}
