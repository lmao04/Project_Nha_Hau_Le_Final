import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'earn_gold_attempt.dart';
import 'earn_gold_config.dart';
import 'game_area.dart';
import 'gold_target.dart';
import 'slide_path.dart';

class EarnGoldGame extends FlameGame {
  EarnGoldGame({
    required this.attempt,
    required this.onGoldEarned,
    required this.onAttemptFinished,
    this.guidedSwipes = 0,
    int? campaign,
    Random? random,
  }) : campaign = campaign ?? currentCampaign,
       _guidesLeft = guidedSwipes,
       _random = random ?? Random(),
       super(
         camera: CameraComponent.withFixedResolution(
           width: gameWidth,
           height: gameHeight,
         ),
       );

  final EarnGoldAttempt attempt;

  final void Function(int amount) onGoldEarned;

  final VoidCallback onAttemptFinished;

  final int campaign;

  final int guidedSwipes;

  int _guidesLeft;

  int get guidesLeft => _guidesLeft;

  late final double tapLifeSeconds = tapTargetLifeSeconds(campaign);

  late final double slideLifeSeconds = slideTargetLifeSeconds(campaign);

  final Random _random;

  static const String hudOverlay = 'earnGoldHud';
  static const String summaryOverlay = 'earnGoldSummary';

  static const double areaLeft = 16;
  static const double areaTop = 34;
  static const double areaRight = gameWidth - 16;
  static const double areaBottom = gameHeight - 8;

  @override
  Color backgroundColor() => const Color(0xFF15202B);

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;
    _spawnTarget();
  }

  void _spawnTarget() {
    if (attempt.isFinished || isRemoving || isRemoved) {
      return;
    }

    final GoldTarget target;
    if (attempt.nextGesture == TargetKind.tap) {
      target = TapTarget(
        lifeSeconds: tapLifeSeconds,
        onHit: _onTargetHit,
        onExpired: _onTargetMissed,
      );
    } else {
      final isGuided = _guidesLeft > 0;
      if (isGuided) {
        _guidesLeft--;
      }
      target = SlideTarget(
        path: SlidePath.random(_random),
        camera: camera,
        lifeSeconds: slideLifeSeconds,
        onHit: _onTargetHit,
        onExpired: _onTargetMissed,
        isGuided: isGuided,
      );
    }
    target.position = _randomSpotFor(target.size);
    world.add(target);
  }

  void _onTargetHit() {
    final reward = attempt.recordHit();
    if (reward > 0) {
      onGoldEarned(reward);
    }
    _afterGesture();
  }

  void _onTargetMissed() {
    attempt.recordMiss();
    _afterGesture();
  }

  void _afterGesture() {
    if (attempt.isFinished) {
      onAttemptFinished();
    } else {
      _scheduleNextTarget();
    }
  }

  void _scheduleNextTarget() {
    add(
      TimerComponent(
        period: targetGapSeconds,
        removeOnFinish: true,
        onTick: _spawnTarget,
      ),
    );
  }

  Vector2 _randomSpotFor(Vector2 targetSize) {
    final furthestX = max(areaLeft, areaRight - targetSize.x);
    final furthestY = max(areaTop, areaBottom - targetSize.y);
    return Vector2(
      areaLeft + _random.nextDouble() * (furthestX - areaLeft),
      areaTop + _random.nextDouble() * (furthestY - areaTop),
    );
  }
}
