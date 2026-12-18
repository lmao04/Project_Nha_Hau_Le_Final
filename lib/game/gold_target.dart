import 'dart:math';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/text.dart';
import 'package:flutter/material.dart';

import 'slide_path.dart';
import 'swipe_guide_hand.dart';

abstract class GoldTarget extends PositionComponent {
  GoldTarget({
    required this.lifeSeconds,
    required this.onHit,
    required this.onExpired,
    this.isTimerPaused = false,
    super.size,
  });

  final double lifeSeconds;

  final VoidCallback onHit;

  final VoidCallback onExpired;

  final bool isTimerPaused;

  static const double timerBarHeight = 8;

  late double _timeLeft = lifeSeconds;

  bool _isDone = false;

  double get timeLeftFraction => (_timeLeft / lifeSeconds).clamp(0.0, 1.0);

  @override
  void update(double dt) {
    super.update(dt);
    if (_isDone || isTimerPaused) {
      return;
    }
    _timeLeft -= dt;
    if (_timeLeft <= 0) {
      _finish(onExpired);
    }
  }

  void succeed() => _finish(onHit);

  void _finish(VoidCallback whatHappened) {
    if (_isDone) {
      return;
    }
    _isDone = true;
    removeFromParent();
    whatHappened();
  }

  @protected
  void renderTimerBar(Canvas canvas, Color colour) {
    final top = size.y - timerBarHeight;
    canvas.drawRect(
      Rect.fromLTWH(0, top, size.x, timerBarHeight),
      Paint()..color = Colors.white.withValues(alpha: 0.18),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, top, size.x * timeLeftFraction, timerBarHeight),
      Paint()..color = colour,
    );
  }
}

class TapTarget extends GoldTarget with TapCallbacks {
  TapTarget({
    required super.lifeSeconds,
    required super.onHit,
    required super.onExpired,
  }) : super(size: Vector2(110, 110 + GoldTarget.timerBarHeight + 6));

  static const Color colour = Color(0xFFE0B330);

  static final TextPaint _label = TextPaint(
    style: const TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.bold,
      color: Color(0xFF15202B),
    ),
  );

  @override
  void onTapDown(TapDownEvent event) => succeed();

  @override
  void render(Canvas canvas) {
    final radius = size.x / 2;
    final centre = Offset(radius, radius);
    canvas.drawCircle(centre, radius, Paint()..color = colour);
    _label.render(
      canvas,
      'TAP',
      Vector2(centre.dx, centre.dy),
      anchor: Anchor.center,
    );
    renderTimerBar(canvas, colour);
  }
}

class SlideTarget extends GoldTarget with DragCallbacks {
  SlideTarget({
    required this.path,
    required this.camera,
    required super.lifeSeconds,
    required super.onHit,
    required super.onExpired,
    this.isGuided = false,
  }) : linePoints = _shiftIntoBox(path.points, path.bounds),
       checkpointPoints = _shiftIntoBox(path.checkpoints, path.bounds),
       super(size: _boxSizeFor(path.bounds), isTimerPaused: isGuided);

  final bool isGuided;

  SwipeGuideHand? get guideHand =>
      children.whereType<SwipeGuideHand>().firstOrNull;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    if (isGuided) {
      add(SwipeGuideHand(route: linePoints));
    }
  }

  final SlidePath path;

  final CameraComponent camera;

  static const Color colour = Color(0xFF5BA4D6);

  static const double padding = 34;

  static const double tolerance = 50;

  static const double startZoneRadius = 52;

  final List<Vector2> linePoints;

  final List<Vector2> checkpointPoints;

  bool _isTracing = false;

  int _checkpointsPassed = 0;

  Vector2 _lastPoint = Vector2.zero();

  int get checkpointsPassed => _checkpointsPassed;

  Vector2 _toLocal(Vector2 canvasPoint) =>
      camera.globalToLocal(canvasPoint) - position;

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    final start = _toLocal(event.canvasPosition);
    _isTracing = start.distanceTo(linePoints.first) <= startZoneRadius;
    _checkpointsPassed = 0;
    _lastPoint = start;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (!_isTracing) {
      return;
    }
    final here = _toLocal(event.canvasEndPosition);

    while (_checkpointsPassed < checkpointPoints.length &&
        _distanceToSegment(
              checkpointPoints[_checkpointsPassed],
              _lastPoint,
              here,
            ) <=
            tolerance) {
      _checkpointsPassed++;
    }
    _lastPoint = here;

    if (_checkpointsPassed == checkpointPoints.length) {
      succeed();
    }
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _isTracing = false;
    _checkpointsPassed = 0;
  }

  @override
  void render(Canvas canvas) {
    final line = Path()..moveTo(linePoints.first.x, linePoints.first.y);
    for (final point in linePoints.skip(1)) {
      line.lineTo(point.x, point.y);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = colour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final start = linePoints.first;
    canvas.drawCircle(Offset(start.x, start.y), 22, Paint()..color = colour);

    _renderArrowHead(canvas);
    renderTimerBar(canvas, colour);
  }

  void _renderArrowHead(Canvas canvas) {
    final tip = linePoints.last;
    final angle = path.endAngle;
    const size = 26.0;
    const spread = 2.6;

    final head = Path()
      ..moveTo(tip.x, tip.y)
      ..lineTo(
        tip.x + cos(angle + spread) * size,
        tip.y + sin(angle + spread) * size,
      )
      ..lineTo(
        tip.x + cos(angle - spread) * size,
        tip.y + sin(angle - spread) * size,
      )
      ..close();
    canvas.drawPath(head, Paint()..color = colour);
  }

  static List<Vector2> _shiftIntoBox(List<Vector2> points, Rect bounds) {
    return points
        .map(
          (point) => Vector2(
            point.x - bounds.left + padding,
            point.y - bounds.top + padding,
          ),
        )
        .toList();
  }

  static Vector2 _boxSizeFor(Rect bounds) {
    return Vector2(
      bounds.width + padding * 2,
      bounds.height + padding * 2 + GoldTarget.timerBarHeight,
    );
  }

  static double _distanceToSegment(Vector2 point, Vector2 a, Vector2 b) {
    final line = b - a;
    final lengthSquared = line.length2;
    if (lengthSquared == 0) {
      return point.distanceTo(a);
    }
    final along = ((point - a).dot(line) / lengthSquared).clamp(0.0, 1.0);
    final closest = a + line * along;
    return point.distanceTo(closest);
  }
}
