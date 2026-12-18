import 'package:flutter/material.dart';

import '../battle/battle_phase.dart';
import '../battle/battle_state.dart';
import '../game/field_camera.dart';
import 'battle_clock.dart';
import 'battle_function_buttons.dart';
import 'battle_unit_tray.dart';
import 'field_minimap.dart';
import 'pause_button.dart';
import 'battle_result_panel.dart';
import '../text/game_strings.dart';

class BattleHud extends StatelessWidget {
  const BattleHud({
    required this.battle,
    required this.onLeaveBattle,
    required this.camera,
    required this.minimapDots,
    required this.trayHeight,
    super.key,
  });

  final BattleState battle;

  final FieldCamera camera;

  final List<MinimapDot> minimapDots;

  final VoidCallback onLeaveBattle;

  final double trayHeight;

  static const Color textColour = Color(0xFFEDE3CC);

  static const Color pausedColour = Color(0xFFE0B04A);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: battle,
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          if (battle.isOver && !battle.playerWon)
            BattleResultPanel(
              playerWon: battle.playerWon,
              reason: battle.endReason,
              isGameOver: !battle.playerIsAttacking,
              onLeaveBattle: onLeaveBattle,
            ),
          SafeArea(
            child: Column(
              children: [
                _TopStrip(battle: battle),
                const Spacer(),
                if (!battle.isOver)
                  IgnorePointer(child: _CaptureLine(battle: battle)),
                if (!battle.isOver)
                  IgnorePointer(child: _HelpLine(battle: battle)),
                if (!battle.isOver && battle.selectedUnit != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                    child: Row(
                      children: [
                        BattleFunctionButtons(
                          ladderAction: battle.ladderActionFor(
                            battle.selectedUnit,
                          ),
                          onStop: battle.stopSelected,
                          onLadderAction: () =>
                              battle.useLadderAction(battle.selectedUnit!),
                        ),
                        const Spacer(),
                      ],
                    ),
                  ),
                if (!battle.isOver)
                  SizedBox(
                    height: trayHeight,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(
                            child: FieldMinimap(
                              camera: camera,
                              dots: minimapDots,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: BattleUnitTray(battle: battle)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopStrip extends StatelessWidget {
  const _TopStrip({required this.battle});

  final BattleState battle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Stack(
        alignment: Alignment.center,
        children: [
          IgnorePointer(
            child: BattleClock(
              seconds: battle.clockSeconds,
              phase: BattlePhase.battle,
            ),
          ),
          Row(
            children: [
              PauseButton(
                isPaused: battle.isPaused,
                enabled: !battle.isOver,
                onPressed: battle.togglePause,
              ),
              const SizedBox(width: 12),
              if (battle.isPaused) const IgnorePointer(child: _PausedLabel()),
              const Spacer(),
            ],
          ),
        ],
      ),
    );
  }
}

class _PausedLabel extends StatelessWidget {
  const _PausedLabel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: BattleHud.pausedColour, width: 1.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        GameStrings.paused.text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.5,
          color: BattleHud.pausedColour,
        ),
      ),
    );
  }
}

class _CaptureLine extends StatelessWidget {
  const _CaptureLine({required this.battle});

  final BattleState battle;

  static const Color holdingColour = Color(0xFFE0B04A);

  @override
  Widget build(BuildContext context) {
    final held = battle.secondsHoldingBase;
    if (held <= 0) {
      return const SizedBox.shrink();
    }
    final needed = battle.captureSeconds.round();
    final line = battle.playerIsAttacking
        ? GameStrings.youAreHoldingTheBase
        : GameStrings.enemyIsHoldingTheBase;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      child: Text(
        line.fill(<Object?>[held.floor(), needed]),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: holdingColour,
        ),
      ),
    );
  }
}

class _HelpLine extends StatelessWidget {
  const _HelpLine({required this.battle});

  final BattleState battle;

  String get _orderHelp {
    final picked = battle.selectedUnit;
    if (picked == null) {
      return GameStrings.battleHelpIdle.text;
    }
    return GameStrings.battleHelpPicked.fill(<Object?>[
      picked.type.displayName,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (battle.isPaused)
            Text(
              GameStrings.pausedHelp.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: BattleHud.pausedColour,
              ),
            ),
          Text(
            _orderHelp,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: BattleHud.textColour),
          ),
        ],
      ),
    );
  }
}
