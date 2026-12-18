import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/material.dart';

import '../battle/battle_config.dart';
import '../battle/battle_state.dart';
import '../battle/battle_unit.dart';
import 'field_touches.dart';
import 'unit_look.dart';

class BattleUnitToken extends PositionComponent {
  BattleUnitToken({required this.unit, required this.battle})
    : super(
        position: Vector2(unit.position.dx, unit.position.dy),
        size: Vector2.all(UnitLook.radius * 2),
        anchor: Anchor.center,
        priority: 1,
      );

  final BattleUnit unit;
  final BattleState battle;

  bool get isSelected => battle.selectedUnit?.id == unit.id;

  @override
  void update(double dt) {
    super.update(dt);

    if (unit.isDestroyed || !battle.isOnTheField(unit)) {
      removeFromParent();
      return;
    }

    position.setValues(unit.position.dx, unit.position.dy);
  }

  @override
  void render(Canvas canvas) {
    const centre = Offset(UnitLook.radius, UnitLook.radius);

    if (isSelected) {
      UnitLook.drawSelectionRing(canvas, centre);
    }

    UnitLook.draw(
      canvas,
      centre: centre,
      type: unit.type,
      isCarryingLadder: unit.laddersCarried > 0,
      healthPercent: unit.health,
    );

    UnitLook.drawHealthBar(
      canvas,
      centre: centre,
      fraction: unit.health / fullHealth,
    );

    if (unit.isScaling) {
      UnitLook.drawScalingBar(
        canvas,
        centre: centre,
        fraction: unit.scalingProgress,
      );
    }
  }
}

class PlayerUnitToken extends BattleUnitToken with TapCallbacks, DragCallbacks {
  PlayerUnitToken({required super.unit, required super.battle, this.touches});

  final FieldTouches? touches;

  static const double leastDragDistance = UnitLook.radius + 4;

  Offset? get dragTo => _dragTo;
  Offset? _dragTo;

  bool _dropped = false;

  @override
  void onTapUp(TapUpEvent event) {
    battle.select(unit);
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    touches?.press(event.pointerId);
    _dropped = touches?.isMoreThanOne ?? false;
    _dragTo = unit.position;
    if (!_dropped && battle.selectedUnit?.id != unit.id) {
      battle.select(unit);
    }
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (touches?.isMoreThanOne ?? false) {
      _dropped = true;
    }
    _dragTo = Offset(
      unit.position.dx + event.localEndPosition.x - UnitLook.radius,
      unit.position.dy + event.localEndPosition.y - UnitLook.radius,
    );
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _finishDrag(event.pointerId, giveTheOrder: true);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _finishDrag(event.pointerId, giveTheOrder: false);
  }

  void _finishDrag(int pointerId, {required bool giveTheOrder}) {
    final to = _dragTo;
    final dropped = _dropped;
    touches?.lift(pointerId);
    _dragTo = null;
    _dropped = false;
    if (!giveTheOrder || dropped || to == null) {
      return;
    }
    if ((to - unit.position).distance < leastDragDistance) {
      return;
    }
    battle.orderAt(unit, to);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final to = _dragTo;
    if (to == null) {
      return;
    }
    const centre = Offset(UnitLook.radius, UnitLook.radius);
    UnitLook.drawDragLine(
      canvas,
      from: centre,
      to: centre + (to - unit.position),
    );
  }
}
