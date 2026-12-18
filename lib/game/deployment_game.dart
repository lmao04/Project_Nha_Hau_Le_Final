import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../army/unit_type.dart';
import '../battle/battle_config.dart';
import '../battle/battle_field.dart';
import '../battle/deployment_state.dart';
import 'field_game.dart';
import 'unit_token.dart';

class DeploymentGame extends FieldGame {
  DeploymentGame({
    required this.player,
    required this.enemy,
    required super.fieldCamera,
  });

  final DeploymentState player;

  final DeploymentState enemy;

  static const String hudOverlay = 'deploymentHud';

  @override
  BattleRole? get deploymentZonesFor => player.role;

  @override
  void onFieldTapped(Offset point) => player.placeSelectedAt(point);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _rebuildTokens();

    player.addListener(_rebuildTokens);
    enemy.addListener(_rebuildTokens);
  }

  @override
  void onRemove() {
    player.removeListener(_rebuildTokens);
    enemy.removeListener(_rebuildTokens);
    super.onRemove();
  }

  void _rebuildTokens() {
    world.children.whereType<UnitToken>().forEach(
      (token) => token.removeFromParent(),
    );

    for (final side in <DeploymentState>[enemy, player]) {
      final isPlayer = side == player;
      for (final unit in side.deployed) {
        final at = unit.position;
        if (unit.type == UnitType.ladder || at == null) {
          continue;
        }
        world.add(
          UnitToken(
            unit: unit,
            state: side,
            camera: camera,
            canBeDragged: isPlayer,
            isCarryingLadder: side.isCarryingLadder(unit),
          )..position = Vector2(at.dx, at.dy),
        );
      }
    }
  }

  bool dropFromTray(int unitId, Offset canvasPoint) {
    final unit = player.unitById(unitId);
    if (unit == null) {
      return false;
    }
    final onField = camera.globalToLocal(
      Vector2(canvasPoint.dx, canvasPoint.dy),
    );
    final spot = Offset(onField.x, onField.y);

    if (BattleField.isBelowField(spot)) {
      return false;
    }

    if (unit.type == UnitType.ladder) {
      return player.attachLadderNear(unit, spot);
    }
    return player.place(unit, spot);
  }
}
