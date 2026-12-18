import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/game/earn_gold_attempt.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/earn_gold_debug.dart';
import 'package:nha_hau_le/game/earn_gold_game.dart';
import 'package:nha_hau_le/game/gold_target.dart';
import 'package:nha_hau_le/game/slide_path.dart';
import 'package:nha_hau_le/screens/earn_gold_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/earn_gold_summary.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

GoldTarget? currentTarget(EarnGoldGame game) =>
    game.world.children.whereType<GoldTarget>().firstOrNull;

Offset screenPoint(EarnGoldGame game, GoldTarget target, Vector2 localPoint) {
  final onCanvas = game.camera.localToGlobal(target.position + localPoint);
  return Offset(onCanvas.x, onCanvas.y);
}

Offset centreOf(EarnGoldGame game, GoldTarget target) =>
    screenPoint(game, target, target.size / 2);

Future<(GameState, EarnGoldGame)> pumpMinigame(
  WidgetTester tester, {
  EarnGoldAttempt? attempt,
}) async {
  await useLandscapeScreen(tester);
  final gameState = GameState();
  gameState.useEarnGoldAttempt();

  await tester.pumpWidget(
    MaterialApp(
      home: EarnGoldScreen(
        gameState: gameState,
        attempt: attempt ?? EarnGoldAttempt(random: fixedPlanRandom),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 60));

  final widget = tester.widget<GameWidget<EarnGoldGame>>(
    find.byType(GameWidget<EarnGoldGame>),
  );
  return (gameState, widget.game!);
}

Future<void> expireCurrentTarget(WidgetTester tester, EarnGoldGame game) async {
  final target = currentTarget(game)!;
  await tester.pump(
    Duration(milliseconds: (target.lifeSeconds * 1000).ceil() + 100),
  );
  await waitForNextTarget(tester);
}

Future<void> waitForNextTarget(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump(const Duration(milliseconds: 30));
}

Future<void> settleTimers(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<SlideTarget> advanceToSlideTarget(
  WidgetTester tester,
  EarnGoldGame game,
) async {
  for (var i = 0; i < 40; i++) {
    final target = currentTarget(game);
    if (target is SlideTarget) {
      return target;
    }
    target?.succeed();
    await tester.pump();
    await waitForNextTarget(tester);
  }
  fail('No slide target appeared.');
}

Future<void> swipeThrough(WidgetTester tester, List<Offset> route) async {
  final gesture = await tester.startGesture(route.first);
  for (final point in route.skip(1)) {
    await gesture.moveTo(point);
    await tester.pump();
  }
  await gesture.up();
  await tester.pump();
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    debugShowGoldNumbers = false;
    currentCampaign = 1;
  });

  tearDown(() {
    debugShowGoldNumbers = true;
    currentCampaign = 1;
  });

  group('EarnGoldScreen display', () {
    testWidgets('shows attempts left but never the target or the total', (
      tester,
    ) async {
      await pumpMinigame(tester);

      expect(
        find.text(GameStrings.attemptsLeft.fill(<Object?>[1])),
        findsOneWidget,
      );
      expect(find.textContaining('1600'), findsNothing);
      expect(find.textContaining('/'), findsNothing);
    });

    testWidgets('puts exactly one target on screen at a time', (tester) async {
      final (_, game) = await pumpMinigame(tester);

      expect(game.world.children.whereType<GoldTarget>(), hasLength(1));
    });

    testWidgets('with the debug flag on, the target and total come back', (
      tester,
    ) async {
      debugShowGoldNumbers = true;

      await pumpMinigame(tester);

      expect(
        find.text(GameStrings.earnedOfTarget.fill(<Object?>[0, 1600])),
        findsOneWidget,
      );
      expect(
        find.text(GameStrings.attemptPlan.fill(<Object?>[8, 4, 12])),
        findsOneWidget,
      );
    });

    testWidgets('the debug total goes up as gold is banked', (tester) async {
      debugShowGoldNumbers = true;
      final (_, game) = await pumpMinigame(tester);

      currentTarget(game)!.succeed();
      await tester.pump();

      expect(
        find.text(GameStrings.earnedOfTarget.fill(<Object?>[100, 1600])),
        findsOneWidget,
      );
      await settleTimers(tester);
    });
  });

  group('EarnGoldScreen reward message', () {
    testWidgets('a tap briefly shows "100 gold earned!"', (tester) async {
      final (_, game) = await pumpMinigame(tester);
      expect(currentTarget(game), isA<TapTarget>());

      currentTarget(game)!.succeed();
      await tester.pump();

      expect(
        find.text(GameStrings.goldEarnedNow.fill(<Object?>[100])),
        findsOneWidget,
      );
      expect(find.textContaining('1600'), findsNothing);

      await tester.pump(EarnGoldScreen.rewardMessageDuration);
      await tester.pump();
      expect(
        find.text(GameStrings.goldEarnedNow.fill(<Object?>[100])),
        findsNothing,
      );
      await settleTimers(tester);
    });

    testWidgets('a slide briefly shows "200 gold earned!"', (tester) async {
      final (_, game) = await pumpMinigame(tester);
      final slide = await advanceToSlideTarget(tester, game);

      slide.succeed();
      await tester.pump();

      expect(
        find.text(GameStrings.goldEarnedNow.fill(<Object?>[200])),
        findsOneWidget,
      );
      await settleTimers(tester);
    });

    testWidgets('a missed gesture shows no message', (tester) async {
      final (_, game) = await pumpMinigame(tester);

      await expireCurrentTarget(tester, game);

      expect(find.textContaining('gold earned!'), findsNothing);
    });
  });

  group('EarnGoldScreen slide gesture', () {
    testWidgets('swiping along the line earns 200 gold', (tester) async {
      final (_, game) = await pumpMinigame(tester);
      final slide = await advanceToSlideTarget(tester, game);
      final earnedBefore = game.attempt.earned;

      await swipeThrough(tester, [
        for (final point in slide.linePoints) screenPoint(game, slide, point),
      ]);

      expect(
        game.attempt.earned - earnedBefore,
        200,
        reason: 'following ${slide.path.label} should pay out',
      );
      await settleTimers(tester);
    });

    testWidgets('swiping the wrong way earns nothing', (tester) async {
      final (_, game) = await pumpMinigame(tester);
      final slide = await advanceToSlideTarget(tester, game);
      final earnedBefore = game.attempt.earned;

      final start = slide.linePoints.first;
      final backwards = <Offset>[
        for (final point in slide.linePoints)
          screenPoint(game, slide, start - (point - start)),
      ];
      await swipeThrough(tester, backwards);

      expect(
        game.attempt.earned,
        earnedBefore,
        reason: 'a backwards swipe on ${slide.path.label} must not pay',
      );
      expect(
        find.text(GameStrings.goldEarnedNow.fill(<Object?>[200])),
        findsNothing,
        reason: 'no slide reward should be announced',
      );
      expect(currentTarget(game), same(slide), reason: 'the target stays');
      await settleTimers(tester);
    });

    testWidgets('a swipe that starts away from the line earns nothing', (
      tester,
    ) async {
      final (_, game) = await pumpMinigame(tester);
      final slide = await advanceToSlideTarget(tester, game);
      final earnedBefore = game.attempt.earned;

      await swipeThrough(tester, [
        for (final point in slide.linePoints.reversed)
          screenPoint(game, slide, point),
      ]);

      expect(game.attempt.earned, earnedBefore);
      await settleTimers(tester);
    });

    testWidgets('the slide line is the full 1.5x length', (tester) async {
      final (_, game) = await pumpMinigame(tester);
      final slide = await advanceToSlideTarget(tester, game);

      var walked = 0.0;
      for (var i = 1; i < slide.linePoints.length; i++) {
        walked += slide.linePoints[i].distanceTo(slide.linePoints[i - 1]);
      }

      expect(walked, closeTo(315, 0.5));
      await settleTimers(tester);
    });
  });

  group('EarnGoldScreen gestures', () {
    testWidgets('a real tap on a tap target is worth 100 gold', (tester) async {
      final (_, game) = await pumpMinigame(tester);
      final target = currentTarget(game)!;
      expect(target, isA<TapTarget>());

      await tester.tapAt(centreOf(game, target));
      await settleTimers(tester);

      expect(game.attempt.earned, 100);
    });

    testWidgets('a tap that misses the target earns nothing', (tester) async {
      final (_, game) = await pumpMinigame(tester);

      await tester.tapAt(const Offset(2, 2));
      await settleTimers(tester);

      expect(game.attempt.earned, 0);
      expect(currentTarget(game), isNotNull, reason: 'the target stays put');
    });

    testWidgets('a target nobody touches is gone for good, at no cost', (
      tester,
    ) async {
      final (_, game) = await pumpMinigame(tester);
      final first = currentTarget(game)!;
      final left = game.attempt.gesturesLeft;

      await expireCurrentTarget(tester, game);

      expect(currentTarget(game), isNot(same(first)));
      expect(game.attempt.earned, 0, reason: 'missing must not cost gold');
      expect(
        game.attempt.gesturesLeft,
        left - 1,
        reason: 'the missed gesture is used up, not replaced',
      );
    });
  });

  group('EarnGoldScreen slide target look', () {
    testWidgets('a slide target carries no direction letter', (tester) async {
      final (_, game) = await pumpMinigame(tester);
      final slide = await advanceToSlideTarget(tester, game);

      for (final direction in SlideDirection.values) {
        expect(
          find.text(direction.label),
          findsNothing,
          reason: 'the "${direction.label}" label should be gone',
        );
      }
      expect(currentTarget(game), same(slide));
      await settleTimers(tester);
    });

    testWidgets('the tap target keeps its TAP label', (tester) async {
      final (_, game) = await pumpMinigame(tester);

      expect(currentTarget(game), isA<TapTarget>());
      expect(find.text('N'), findsNothing);
    });
  });

  group('EarnGoldScreen campaign timers', () {
    testWidgets('campaign 1 gives both targets longer than campaign 2', (
      tester,
    ) async {
      currentCampaign = 1;
      final (_, game) = await pumpMinigame(tester);

      expect(game.campaign, 1);
      expect(game.tapLifeSeconds, closeTo(tapTargetLifeSeconds(1), 1e-9));
      expect(game.slideLifeSeconds, closeTo(slideTargetLifeSeconds(1), 1e-9));

      expect(game.tapLifeSeconds, greaterThan(tapTargetLifeSeconds(2)));
      expect(game.slideLifeSeconds, greaterThan(slideTargetLifeSeconds(2)));
      expect(
        game.tapLifeSeconds / tapTargetLifeSeconds(2),
        closeTo(1 / 0.7, 0.0001),
      );
      expect(
        game.slideLifeSeconds / slideTargetLifeSeconds(2),
        closeTo(1 / 0.7, 0.0001),
      );
    });

    testWidgets('a real target is given its campaign timer', (tester) async {
      currentCampaign = 2;
      final (_, game) = await pumpMinigame(tester);

      final tap = currentTarget(game)!;
      expect(tap, isA<TapTarget>());
      expect(tap.lifeSeconds, closeTo(1.6, 0.0001));

      final slide = await advanceToSlideTarget(tester, game);
      expect(
        slide.lifeSeconds,
        closeTo(1.6 / 0.85, 0.0001),
        reason: 'the slide runs at 0.85 speed, so it lasts longer',
      );
      await settleTimers(tester);
    });

    testWidgets('campaign 3 matches campaign 2', (tester) async {
      currentCampaign = 3;
      final (_, game) = await pumpMinigame(tester);

      expect(game.tapLifeSeconds, closeTo(tapTargetLifeSeconds(2), 1e-9));
      expect(game.slideLifeSeconds, closeTo(slideTargetLifeSeconds(2), 1e-9));
    });

    testWidgets('a slide target really does outlive the old 1.6s timer', (
      tester,
    ) async {
      currentCampaign = 2;
      final (_, game) = await pumpMinigame(tester);
      final slide = await advanceToSlideTarget(tester, game);

      await tester.pump(const Duration(milliseconds: 1650));

      expect(
        currentTarget(game),
        same(slide),
        reason: 'at 0.85 speed it should still be waiting',
      );
      await settleTimers(tester);
    });
  });

  group('EarnGoldScreen finishing an attempt', () {
    Future<void> landEverything(WidgetTester tester, EarnGoldGame game) async {
      var safetyCounter = 0;
      while (!game.attempt.isFinished && safetyCounter < 80) {
        safetyCounter++;
        final target = currentTarget(game);
        if (target == null) {
          await waitForNextTarget(tester);
          continue;
        }
        target.succeed();
        await tester.pump();
        if (!game.attempt.isFinished) {
          await waitForNextTarget(tester);
        }
      }
      expect(game.attempt.isFinished, isTrue);
    }

    testWidgets('landing everything pays exactly the target, then returns', (
      tester,
    ) async {
      final (gameState, game) = await pumpMinigame(tester);

      await landEverything(tester, game);

      expect(game.attempt.earned, 1600);
      expect(gameState.gold, 1600, reason: 'the gold reached the player');
      expect(find.byType(EarnGoldSummary), findsOneWidget);
      expect(
        find.text(GameStrings.youEarnedGold.fill(<Object?>[1600])),
        findsOneWidget,
      );

      await tester.pump(EarnGoldScreen.summaryDuration);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(EarnGoldScreen), findsNothing);
    });

    testWidgets('missing every gesture ends the attempt with nothing', (
      tester,
    ) async {
      final (gameState, game) = await pumpMinigame(tester);

      var safetyCounter = 0;
      while (!game.attempt.isFinished && safetyCounter < 80) {
        safetyCounter++;
        await expireCurrentTarget(tester, game);
      }

      expect(game.attempt.isFinished, isTrue);
      expect(gameState.gold, 0);
      expect(
        find.text(GameStrings.youEarnedGold.fill(<Object?>[0])),
        findsOneWidget,
      );
    });

    testWidgets('the gold is paid exactly once', (tester) async {
      final (gameState, game) = await pumpMinigame(tester);

      await landEverything(tester, game);
      await tester.pump(const Duration(milliseconds: 500));

      expect(gameState.gold, 1600);
    });

    testWidgets('no more targets appear once the attempt is over', (
      tester,
    ) async {
      final (_, game) = await pumpMinigame(tester);

      await landEverything(tester, game);
      await tester.pump(const Duration(milliseconds: 500));

      expect(currentTarget(game), isNull);
    });

    testWidgets('leaving early pays nothing', (tester) async {
      final (gameState, game) = await pumpMinigame(tester);

      currentTarget(game)!.succeed();
      await tester.pump();
      expect(game.attempt.earned, 100, reason: 'part way through the attempt');
      await settleTimers(tester);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(gameState.gold, 0, reason: 'only a finished attempt pays out');
      expect(
        gameState.earnGoldAttemptsLeft,
        1,
        reason: 'the attempt stays spent, so the target cannot be re-rolled',
      );
    });
  });
}
