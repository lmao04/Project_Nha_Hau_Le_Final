import 'package:flutter/material.dart';

import '../battle/battle_config.dart';
import '../battle/battle_phase.dart';

class BattleClock extends StatelessWidget {
  const BattleClock({required this.seconds, required this.phase, super.key});

  final int seconds;

  final BattlePhase phase;

  static const double deploymentTextOpacity = 0.6;

  static const double battleTextOpacity = 1.0;

  static const Color colour = Color(0xFFEDE3CC);

  static double opacityFor(BattlePhase phase) {
    switch (phase) {
      case BattlePhase.deployment:
        return deploymentTextOpacity;
      case BattlePhase.battle:
        return battleTextOpacity;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      formatBattleClock(seconds),
      style: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.bold,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        color: colour.withValues(alpha: opacityFor(phase)),
      ),
    );
  }
}
