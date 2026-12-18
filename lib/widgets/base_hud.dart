import 'package:flutter/material.dart';

import '../state/game_state.dart';
import 'game_button.dart';
import '../text/game_strings.dart';

class BaseHud extends StatelessWidget {
  const BaseHud({
    required this.gameState,
    required this.onViewArmy,
    required this.onEarnGold,
    required this.onRaiseArmy,
    required this.onEndTurn,
    required this.onLaunchAttack,
    required this.onSettings,
    this.debugOptions,
    super.key,
  });

  final GameState gameState;

  final VoidCallback onViewArmy;

  final VoidCallback onSettings;

  final VoidCallback onEarnGold;
  final VoidCallback onRaiseArmy;
  final VoidCallback onEndTurn;
  final VoidCallback onLaunchAttack;

  final Widget? debugOptions;

  static const Color viewArmyColour = Color(0xFF2E7D4F);

  static const Key statusPanelKey = Key('baseStatusPanel');

  static const Key settingsButtonKey = Key('baseSettingsButton');

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ListenableBuilder(
                  listenable: gameState,
                  builder: (context, _) => _StatusPanel(
                    key: statusPanelKey,
                    day: gameState.day,
                    gold: gameState.gold,
                    earnGoldAttemptsLeft: gameState.earnGoldAttemptsLeft,
                  ),
                ),
                IconButton(
                  key: settingsButtonKey,
                  onPressed: onSettings,
                  icon: const Icon(Icons.settings),
                  color: const Color(0xFFEDE3CC),
                  tooltip: GameStrings.settings.text,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 40,
                    height: 34,
                  ),
                ),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(reverse: true, child: _bottomRows()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomRows() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListenableBuilder(
          listenable: gameState,
          builder: (context, _) => gameState.hasArmy
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Center(
                    child: SizedBox(
                      width: 190,
                      height: 40,
                      child: ElevatedButton(
                        onPressed: onViewArmy,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: viewArmyColour,
                          foregroundColor: Colors.white,
                        ),
                        child: Text(GameStrings.viewArmy.text),
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (debugOptions != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: debugOptions,
          ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            GameButton(label: GameStrings.earnGold.text, onPressed: onEarnGold),
            GameButton(
              label: GameStrings.raiseArmy.text,
              onPressed: onRaiseArmy,
            ),
            GameButton(label: GameStrings.endTurn.text, onPressed: onEndTurn),
            GameButton(
              label: GameStrings.launchAttack.text,
              onPressed: onLaunchAttack,
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.day,
    required this.gold,
    required this.earnGoldAttemptsLeft,
    super.key,
  });

  final int day;
  final int gold;
  final int earnGoldAttemptsLeft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            GameStrings.dayNumber.fill(<Object?>[day]),
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            GameStrings.goldOwned.fill(<Object?>[gold]),
            style: const TextStyle(fontSize: 18, color: Color(0xFFE0B330)),
          ),
          const SizedBox(height: 2),
          Text(
            GameStrings.earnGoldLeft.fill(<Object?>[earnGoldAttemptsLeft]),
            style: const TextStyle(fontSize: 15, color: Color(0xFF9AA7B4)),
          ),
        ],
      ),
    );
  }
}
