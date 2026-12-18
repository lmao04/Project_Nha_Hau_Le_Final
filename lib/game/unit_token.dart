import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';

import '../battle/battle_field.dart';
import '../battle/deployment_state.dart';
import '../battle/field_unit.dart';
import '../battle/battle_config.dart';
import 'unit_look.dart';

class UnitToken extends PositionComponent with DragCallbacks, TapCallbacks {
  UnitToken({
    required this.unit,
    required this.state,
    required this.camera,
    required this.canBeDragged,
    required this.isCarryingLadder,
  }) : super(size: Vector2.all(radius * 2), anchor: Anchor.center);

  static const double radius = UnitLook.radius;

  final FieldUnit unit;

  final DeploymentState state;

  final CameraComponent camera;

  final bool canBeDragged;

  final bool isCarryingLadder;

  Vector2 _grabOffset = Vector2.zero();

  Vector2 _toField(Vector2 canvasPoint) => camera.globalToLocal(canvasPoint);

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    if (!canBeDragged) {
      return;
    }
    _grabOffset = position - _toField(event.canvasPosition);
    priority = 10;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (!canBeDragged) {
      return;
    }
    position = _toField(event.canvasEndPosition) + _grabOffset;
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    if (!canBeDragged) {
      return;
    }
    priority = 0;
    final dropped = Offset(position.x, position.y);

    if (BattleField.isBelowField(dropped)) {
      state.sendToReserve(unit);
      return;
    }

    _putTokenBack();
  }

  void _putTokenBack() {
    final at = unit.position;
    if (at != null) {
      position = Vector2(at.dx, at.dy);
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (!canBeDragged) {
      return;
    }
    state.select(unit);
  }

  @override
  void render(Canvas canvas) {
    const centre = Offset(radius, radius);
    if (state.isSelected(unit)) {
      UnitLook.drawSelectionRing(canvas, centre);
    }
    UnitLook.draw(
      canvas,
      centre: centre,
      type: unit.type,
      isCarryingLadder: isCarryingLadder,
      healthPercent: unit.healthPercent.toDouble(),
    );
    UnitLook.drawHealthBar(
      canvas,
      centre: centre,
      fraction: unit.healthPercent / fullHealth,
    );
  }
}
