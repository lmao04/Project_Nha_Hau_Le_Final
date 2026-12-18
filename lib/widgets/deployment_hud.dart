import 'package:flutter/material.dart';

import '../battle/battle_phase.dart';
import '../battle/deployment_state.dart';
import '../game/field_camera.dart';
import 'battle_clock.dart';
import 'field_minimap.dart';
import 'unit_tray.dart';
import '../text/game_strings.dart';

class DeploymentHud extends StatelessWidget {
  const DeploymentHud({
    required this.state,
    required this.clockSeconds,
    required this.phase,
    required this.onDefault,
    required this.onStartBattle,
    required this.trayHeight,
    required this.camera,
    required this.minimapDots,
    super.key,
  });

  final DeploymentState state;

  final FieldCamera camera;

  final List<MinimapDot> minimapDots;

  final int clockSeconds;

  final BattlePhase phase;

  final VoidCallback onDefault;

  final VoidCallback onStartBattle;

  final double trayHeight;

  static const Color panelColour = Color(0xFF1B2838);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          _TopStrip(
            state: state,
            clockSeconds: clockSeconds,
            phase: phase,
            onDefault: onDefault,
          ),
          Expanded(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: IgnorePointer(child: _HelpLine(state: state)),
            ),
          ),
          SizedBox(
            height: trayHeight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: FieldMinimap(camera: camera, dots: minimapDots),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: UnitTray(state: state)),
                  const SizedBox(width: 12),
                  Center(
                    child: _StartBattleButton(
                      state: state,
                      onStartBattle: onStartBattle,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpLine extends StatelessWidget {
  const _HelpLine({required this.state});

  final DeploymentState state;

  String get _help {
    final picked = state.selectedUnit;
    if (picked == null) {
      return GameStrings.deploymentHelpIdle.text;
    }
    return GameStrings.deploymentHelpPicked.fill(<Object?>[
      picked.type.displayName,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Text(
        _help,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, color: Color(0xFFEDE3CC)),
      ),
    );
  }
}

class _TopStrip extends StatelessWidget {
  const _TopStrip({
    required this.state,
    required this.clockSeconds,
    required this.phase,
    required this.onDefault,
  });

  final DeploymentState state;
  final int clockSeconds;
  final BattlePhase phase;
  final VoidCallback onDefault;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Stack(
        alignment: Alignment.center,
        children: [
          IgnorePointer(
            child: BattleClock(seconds: clockSeconds, phase: phase),
          ),
          Row(
            children: [
              IgnorePointer(
                child: Text(
                  GameStrings.deployment.text,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFEDE3CC),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              if (state.hasMovedFromDefault)
                SizedBox(
                  height: 32,
                  child: ElevatedButton.icon(
                    onPressed: onDefault,
                    icon: const Icon(Icons.restart_alt, size: 18),
                    label: Text(GameStrings.defaultFormation.text),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF3D5166),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(fontSize: 13),
                    ),
                  ),
                ),
              const Spacer(),
            ],
          ),
        ],
      ),
    );
  }
}

class _StartBattleButton extends StatelessWidget {
  const _StartBattleButton({required this.state, required this.onStartBattle});

  final DeploymentState state;
  final VoidCallback onStartBattle;

  static const Color colour = Color(0xFF2E7D4F);

  @override
  Widget build(BuildContext context) {
    final nothingDeployed = state.deployed.isEmpty;
    return SizedBox(
      width: 150,
      height: 44,
      child: ElevatedButton(
        onPressed: onStartBattle,
        style: ElevatedButton.styleFrom(
          backgroundColor: nothingDeployed
              ? colour.withValues(alpha: 0.45)
              : colour,
          foregroundColor: Colors.white,
        ),
        child: Text(GameStrings.startBattle.text),
      ),
    );
  }
}
