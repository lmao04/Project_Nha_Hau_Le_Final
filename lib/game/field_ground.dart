import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../settings/game_settings.dart';
import 'field_camera.dart';
import 'field_touches.dart';

class _Finger {
  _Finger({required this.onScreen, required this.onField});

  Offset onScreen;

  Offset onField;
}

class FieldGround extends PositionComponent
    with TapCallbacks, DragCallbacks, PointerMoveCallbacks {
  FieldGround({
    required this.fieldCamera,
    required this.onTapField,
    this.touches,
    super.priority = -2,
  }) : super(size: Vector2(fieldCamera.view.width, fieldCamera.view.height));

  final FieldCamera fieldCamera;

  final void Function(Offset point) onTapField;

  final FieldTouches? touches;

  final Map<int, _Finger> _fingers = <int, _Finger>{};

  double? _spanAtPinchStart;

  Offset _pinchAround = Offset.zero;

  double _zoomAtPinchStart = FieldCamera.minZoom;

  Offset? _mouseAt;

  bool get _isPinching => _fingers.length >= 2;

  @override
  void onTapUp(TapUpEvent event) {
    onTapField(Offset(event.localPosition.x, event.localPosition.y));
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    touches?.press(event.pointerId);
    _fingers[event.pointerId] = _Finger(
      onScreen: Offset(event.devicePosition.x, event.devicePosition.y),
      onField: Offset(event.localPosition.x, event.localPosition.y),
    );
    _beginPinchIfTwoFingers();
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    final finger = _fingers[event.pointerId];
    if (finger != null) {
      finger.onScreen = Offset(
        event.deviceEndPosition.x,
        event.deviceEndPosition.y,
      );
      finger.onField = Offset(
        event.localEndPosition.x,
        event.localEndPosition.y,
      );
    }

    if (_isPinching) {
      _zoomFromPinch();
      return;
    }

    fieldCamera.panBy(-Offset(event.localDelta.x, event.localDelta.y));
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _liftFinger(event.pointerId);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _liftFinger(event.pointerId);
  }

  void _beginPinchIfTwoFingers() {
    if (!_isPinching) {
      _spanAtPinchStart = null;
      return;
    }
    final two = _fingers.values.take(2).toList();
    _spanAtPinchStart = (two.first.onScreen - two.last.onScreen).distance;
    _pinchAround = (two.first.onField + two.last.onField) / 2;
    _zoomAtPinchStart = fieldCamera.zoom;
  }

  void _zoomFromPinch() {
    final began = _spanAtPinchStart;
    if (began == null || began <= 0) {
      return;
    }
    final two = _fingers.values.take(2).toList();
    final span = (two.first.onScreen - two.last.onScreen).distance;
    fieldCamera.zoomTo(
      _zoomAtPinchStart * (span / began),
      around: _pinchAround,
    );
  }

  void _liftFinger(int pointerId) {
    touches?.lift(pointerId);
    _fingers.remove(pointerId);
    if (!_isPinching) {
      _spanAtPinchStart = null;
    }
  }

  @override
  void onPointerMove(PointerMoveEvent event) {
    _mouseAt = Offset(event.localPosition.x, event.localPosition.y);
  }

  @override
  void onPointerMoveStop(PointerMoveEvent event) {
    _mouseAt = null;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _panFromEdges(dt);
  }

  void _panFromEdges(double dt) {
    final mouse = _mouseAt;
    if (!edgePanningEnabled || mouse == null || fieldCamera.isZoomedOut) {
      return;
    }

    final seen = fieldCamera.visible;
    final margin = edgePanMargin / fieldCamera.zoom;
    final step = (edgePanSpeed / fieldCamera.zoom) * dt;

    var across = 0.0;
    var down = 0.0;
    if (mouse.dx < seen.left + margin) {
      across = -step;
    } else if (mouse.dx > seen.right - margin) {
      across = step;
    }
    if (mouse.dy < seen.top + margin) {
      down = -step;
    } else if (mouse.dy > seen.bottom - margin) {
      down = step;
    }

    if (across != 0 || down != 0) {
      fieldCamera.panBy(Offset(across, down));
    }
  }
}
