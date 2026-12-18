import 'package:flutter/material.dart';

import '../battle/battle_outcome.dart';
import '../text/game_strings.dart';

class BattleResultPanel extends StatelessWidget {
  const BattleResultPanel({
    required this.playerWon,
    this.isGameOver = false,
    required this.reason,
    required this.onLeaveBattle,
    super.key,
  });

  final bool playerWon;

  final bool isGameOver;

  final BattleEndReason reason;

  String get reasonLine => reason.messageFor(playerWon: playerWon);

  final VoidCallback onLeaveBattle;

  static String get victoryMessage => GameStrings.victoryHeadline.text;
  static String get defeatMessage => GameStrings.defeat.text;

  static String get gameOverMessage => GameStrings.gameOverHeadline.text;

  static const String gameOverReason =
      'Your base has fallen. The campaign is lost.';

  String get headline {
    if (playerWon) {
      return victoryMessage;
    }
    return isGameOver ? gameOverMessage : defeatMessage;
  }

  static String get victoryButtonLabel => GameStrings.continueLabel.text;

  static String get defeatButtonLabel => GameStrings.returnToBase.text;

  static String get gameOverButtonLabel => GameStrings.backToMainScreen.text;

  static String buttonLabelFor({
    required bool playerWon,
    bool isGameOver = false,
  }) {
    if (playerWon) {
      return victoryButtonLabel;
    }
    return isGameOver ? gameOverButtonLabel : defeatButtonLabel;
  }

  bool get showsGameOver => isGameOver && !playerWon;

  static const Color panelColour = Color(0xFF1B2838);
  static const Color textColour = Color(0xFFEDE3CC);
  static const Color victoryColour = Color(0xFF6FD99A);
  static const Color defeatColour = Color(0xFFE2756B);

  @override
  Widget build(BuildContext context) {
    final panel = _buildPanel();
    if (!showsGameOver) {
      return panel;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onLeaveBattle,
      child: panel,
    );
  }

  Widget _buildPanel() {
    return ColoredBox(
      color: const Color(0x99000000),
      child: Center(
        child: Container(
          padding: const EdgeInsets.fromLTRB(28, 22, 28, 18),
          margin: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: panelColour,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                headline,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: playerWon ? victoryColour : defeatColour,
                ),
              ),
              if (showsGameOver) ...[
                const SizedBox(height: 6),
                const Text(
                  gameOverReason,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: textColour),
                ),
              ],
              if (reasonLine.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  reasonLine,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: textColour),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: onLeaveBattle,
                child: Text(
                  buttonLabelFor(
                    playerWon: playerWon,
                    isGameOver: showsGameOver,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
