import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/material.dart';

import 'earn_gold_config.dart';
import 'placeholder_images.dart';

class SwipeGuideHand extends PositionComponent {
  SwipeGuideHand({required this.route})
    : assert(route.length >= 2, 'A guide needs a line with two ends.'),
      super(size: Vector2.all(swipeGuideHandSize), anchor: Anchor.center);

  final List<Vector2> route;

  static double get cycleSeconds =>
      swipeGuideLoopSeconds + swipeGuideRestSeconds;

  Sprite? _sprite;

  double _elapsed = 0;

  double get progress {
    if (_elapsed >= swipeGuideLoopSeconds) {
      return 0;
    }
    return (_elapsed / swipeGuideLoopSeconds).clamp(0.0, 1.0);
  }

  @override
  void onMount() {
    super.onMount();
    _placeAtProgress();
    _loadThePicture();
  }

  Future<void> _loadThePicture() async {
    try {
      final image = await Flame.images.load(
        PlaceholderImages.swipeGuideHandForFlame,
      );
      if (!isRemoved) {
        _sprite = Sprite(image);
      }
    } catch (error) {
      debugPrint('SwipeGuideHand: could not load the picture ($error)');
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= cycleSeconds) {
      _elapsed -= cycleSeconds;
    }
    _placeAtProgress();
  }

  @override
  void render(Canvas canvas) {
    final sprite = _sprite;
    if (sprite != null) {
      sprite.render(canvas, size: size);
      return;
    }
    final nose = size.x;
    final middle = size.y / 2;
    canvas.drawPath(
      Path()
        ..moveTo(nose, middle)
        ..lineTo(0, 0)
        ..lineTo(0, size.y)
        ..close(),
      Paint()..color = fallbackColour,
    );
  }

  static const Color fallbackColour = Color(0xFFF2EAD8);

  void _placeAtProgress() {
    final here = _pointAt(progress);
    final ahead = _pointAt(min(1, progress + _headingLookAhead));
    position = here;
    final step = ahead - here;
    if (step.length > 0) {
      angle = atan2(step.y, step.x);
    }
  }

  static const double _headingLookAhead = 0.05;

  Vector2 _pointAt(double fraction) {
    final lastIndex = route.length - 1;
    final exact = fraction.clamp(0.0, 1.0) * lastIndex;
    final before = exact.floor();
    if (before >= lastIndex) {
      return route[lastIndex].clone();
    }
    final within = exact - before;
    return route[before] + (route[before + 1] - route[before]) * within;
  }
}
