import 'dart:math';

import 'package:flutter/foundation.dart';

enum TargetKind { tap, slide }

class EarnGoldAttempt extends ChangeNotifier {
  static const int lowestTarget = 1600;
  static const int highestTarget = 2500;
  static const int targetStep = 100;

  static const int tapReward = 100;
  static const int slideReward = 200;

  static const double lowestTapShare = 0.5;
  static const double highestTapShare = 0.7;

  EarnGoldAttempt({Random? random}) : _random = random ?? Random() {
    target = _rollTarget();
    plan = _buildPlan(target);
  }

  final Random _random;

  late final int target;

  late final List<TargetKind> plan;

  int get earned => _earned;
  int _earned = 0;

  int get gesturesDone => _gesturesDone;
  int _gesturesDone = 0;

  int get gesturesLeft => plan.length - _gesturesDone;

  bool get isFinished => _gesturesDone >= plan.length;

  TargetKind get nextGesture {
    assert(!isFinished, 'The plan is finished; there is nothing left to show.');
    return plan[_gesturesDone];
  }

  double get progress => (_earned / target).clamp(0.0, 1.0);

  int get tapCount => plan.where((kind) => kind == TargetKind.tap).length;

  int get slideCount => plan.where((kind) => kind == TargetKind.slide).length;

  int recordHit() {
    if (isFinished) {
      return 0;
    }
    final reward = plan[_gesturesDone] == TargetKind.tap
        ? tapReward
        : slideReward;
    _earned += reward;
    _gesturesDone++;
    notifyListeners();
    return reward;
  }

  void recordMiss() {
    if (isFinished) {
      return;
    }
    _gesturesDone++;
    notifyListeners();
  }

  int _rollTarget() {
    final stepCount = (highestTarget - lowestTarget) ~/ targetStep;
    return lowestTarget + _random.nextInt(stepCount + 1) * targetStep;
  }

  List<TargetKind> _buildPlan(int target) {
    final hundreds = target ~/ tapReward;
    final allowedSlideCounts = <int>[];

    for (var slides = 0; slides * 2 <= hundreds; slides++) {
      final taps = hundreds - slides * 2;
      final total = taps + slides;
      if (total == 0) {
        continue;
      }
      final tapShare = taps / total;
      if (tapShare >= lowestTapShare && tapShare <= highestTapShare) {
        allowedSlideCounts.add(slides);
      }
    }

    assert(
      allowedSlideCounts.isNotEmpty,
      'No tap and slide split fits the target $target.',
    );

    final slides =
        allowedSlideCounts[_random.nextInt(allowedSlideCounts.length)];
    final taps = hundreds - slides * 2;

    return <TargetKind>[
      ...List<TargetKind>.filled(taps, TargetKind.tap),
      ...List<TargetKind>.filled(slides, TargetKind.slide),
    ]..shuffle(_random);
  }
}
