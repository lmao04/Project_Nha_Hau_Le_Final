import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../battle/battle_state.dart';

class OrderMarkers extends Component {
  OrderMarkers({required this.battle}) : super(priority: 0);

  final BattleState battle;

  static const Color colour = Color(0xCCEDE3CC);

  static const double crossSize = 5;

  @override
  void render(Canvas canvas) {
    if (battle.isStopped) {
      return;
    }
    final paint = Paint()
      ..color = colour
      ..strokeWidth = 1.5;

    for (final unit in battle.playerUnits) {
      final target = unit.target;
      if (target == null) {
        continue;
      }
      canvas.drawLine(unit.position, target, paint);
      canvas.drawLine(
        target + const Offset(-crossSize, -crossSize),
        target + const Offset(crossSize, crossSize),
        paint,
      );
      canvas.drawLine(
        target + const Offset(-crossSize, crossSize),
        target + const Offset(crossSize, -crossSize),
        paint,
      );
    }
  }
}
