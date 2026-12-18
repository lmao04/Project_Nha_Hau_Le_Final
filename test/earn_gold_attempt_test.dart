import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/earn_gold_attempt.dart';

import 'test_helpers.dart';

int planValue(EarnGoldAttempt attempt) {
  return attempt.tapCount * EarnGoldAttempt.tapReward +
      attempt.slideCount * EarnGoldAttempt.slideReward;
}

void main() {
  group('EarnGoldAttempt target', () {
    test('the lowest roll gives exactly 1600', () {
      expect(EarnGoldAttempt(random: const FixedRandom()).target, 1600);
    });

    test('the highest roll gives exactly 2500, so 2500 is reachable', () {
      expect(
        EarnGoldAttempt(random: const FixedRandom(intValue: 9)).target,
        2500,
      );
    });

    test('every target is a whole hundred between 1600 and 2500', () {
      final random = Random();

      for (var i = 0; i < 5000; i++) {
        final target = EarnGoldAttempt(random: random).target;
        expect(target, inInclusiveRange(1600, 2500));
        expect(target % 100, 0, reason: '$target is not a round hundred');
      }
    });

    test('all ten possible targets come up', () {
      final random = Random();
      final seen = <int>{};

      for (var i = 0; i < 5000; i++) {
        seen.add(EarnGoldAttempt(random: random).target);
      }

      expect(seen, hasLength(10));
      expect(seen.reduce(min), 1600);
      expect(seen.reduce(max), 2500);
    });
  });

  group('EarnGoldAttempt plan', () {
    test('a 1600 target gives 8 taps and 4 slides', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());

      expect(attempt.target, 1600);
      expect(attempt.tapCount, 8);
      expect(attempt.slideCount, 4);
      expect(attempt.plan, hasLength(12));
    });

    test('the plan is always worth exactly the target', () {
      final random = Random();

      for (var i = 0; i < 2000; i++) {
        final attempt = EarnGoldAttempt(random: random);
        expect(
          planValue(attempt),
          attempt.target,
          reason: 'landing everything must come to the target, never more',
        );
      }
    });

    test('taps are 50% to 70% of the gestures in the plan', () {
      final random = Random();

      for (var i = 0; i < 2000; i++) {
        final attempt = EarnGoldAttempt(random: random);
        final tapShare = attempt.tapCount / attempt.plan.length;
        expect(tapShare, inInclusiveRange(0.5, 0.7));
        expect(attempt.tapCount + attempt.slideCount, attempt.plan.length);
      }
    });

    test('a plan can be built for every one of the ten targets', () {
      final seenTargets = <int>{};
      final random = Random();

      for (var i = 0; i < 5000; i++) {
        final attempt = EarnGoldAttempt(random: random);
        seenTargets.add(attempt.target);
        expect(attempt.plan, isNotEmpty);
        expect(planValue(attempt), attempt.target);
      }

      expect(seenTargets, hasLength(10));
    });

    test('the order of taps and slides is mixed up', () {
      final random = Random();
      final orders = <String>{};

      for (var i = 0; i < 200; i++) {
        final attempt = EarnGoldAttempt(random: random);
        orders.add(attempt.plan.map((kind) => kind.name[0]).join());
      }

      expect(
        orders.length,
        greaterThan(1),
        reason: 'the gestures must not always come in the same order',
      );
    });
  });

  group('EarnGoldAttempt scoring', () {
    test('an attempt starts empty and unfinished', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());

      expect(attempt.earned, 0);
      expect(attempt.isFinished, isFalse);
      expect(attempt.progress, 0);
      expect(attempt.gesturesLeft, attempt.plan.length);
    });

    test('a tap is worth 100 and a slide is worth 200', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());
      var tapped = 0;
      var slid = 0;

      while (!attempt.isFinished) {
        final kind = attempt.nextGesture;
        final reward = attempt.recordHit();
        if (kind == TargetKind.tap) {
          tapped++;
          expect(reward, 100);
        } else {
          slid++;
          expect(reward, 200);
        }
      }

      expect(tapped, 8);
      expect(slid, 4);
    });

    test('landing everything earns exactly the target, never more', () {
      final random = Random();

      for (var i = 0; i < 500; i++) {
        final attempt = EarnGoldAttempt(random: random);
        while (!attempt.isFinished) {
          attempt.recordHit();
        }
        expect(attempt.earned, attempt.target);
      }
    });

    test('a missed gesture is gone and is never offered again', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());
      final planLength = attempt.plan.length;

      attempt.recordMiss();

      expect(attempt.earned, 0, reason: 'a miss earns nothing');
      expect(attempt.gesturesLeft, planLength - 1, reason: 'no replacement');
    });

    test('the design example: all 8 taps and 1 slide comes to 1000', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());
      expect(attempt.target, 1600);
      var slidesLanded = 0;

      while (!attempt.isFinished) {
        if (attempt.nextGesture == TargetKind.tap) {
          attempt.recordHit();
        } else if (slidesLanded < 1) {
          slidesLanded++;
          attempt.recordHit();
        } else {
          attempt.recordMiss();
        }
      }

      expect(attempt.earned, 1000);
      expect(attempt.target, 1600);
    });

    test('missing everything earns nothing but still ends the attempt', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());

      while (!attempt.isFinished) {
        attempt.recordMiss();
      }

      expect(attempt.earned, 0);
      expect(attempt.isFinished, isTrue);
      expect(attempt.gesturesLeft, 0);
    });

    test('hits after the attempt is over are ignored', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());
      while (!attempt.isFinished) {
        attempt.recordHit();
      }

      expect(attempt.recordHit(), 0);
      expect(attempt.earned, 1600, reason: 'the total must not creep up');
    });

    test('progress runs from 0 to 1', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());

      expect(attempt.progress, 0);
      while (!attempt.isFinished) {
        attempt.recordHit();
      }
      expect(attempt.progress, 1.0);
    });

    test('a hit and a miss both tell listeners so the screen can redraw', () {
      final attempt = EarnGoldAttempt(random: const FixedRandom());
      var notifications = 0;
      attempt.addListener(() => notifications++);

      attempt.recordHit();
      attempt.recordMiss();

      expect(notifications, 2);
    });
  });
}
