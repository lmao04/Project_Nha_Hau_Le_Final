import 'package:flutter/material.dart';

import '../army/unit_type.dart';
import '../battle/battle_config.dart';
import 'confirm_choice_buttons.dart';
import 'unit_detail_dialog.dart';
import '../text/game_strings.dart';

class LaunchAttackDialog extends StatefulWidget {
  const LaunchAttackDialog({
    required this.playerUnits,
    required this.enemyRoster,
    super.key,
  });

  final int playerUnits;

  final Map<UnitType, int> enemyRoster;

  static const double screenFraction = 0.5;

  static const double panelOpacity = UnitDetailDialog.panelOpacity;
  static const double textOpacity = UnitDetailDialog.textOpacity;

  static const double scrollbarThickness = 6;

  static const Color panelColour = Color(0xFF1B2838);
  static const Color titleColour = Color(0xFFEDE3CC);

  static const Color enemyColour = Color(0xFFE2756B);

  static String get lowerArmyMessage => GameStrings.armyLowerThanEnemy.text;

  static String get engagingMessage => GameStrings.aboutToEngage.text;

  static String get question => GameStrings.proceedWithOffensive.text;

  int get enemyUnits => totalUnitsIn(enemyRoster);

  bool get armyIsLower =>
      playerArmyIsLower(playerUnits: playerUnits, enemyUnits: enemyUnits);

  String get headline => armyIsLower ? lowerArmyMessage : engagingMessage;

  String get totalLine =>
      GameStrings.totalEnemyUnits.fill(<Object?>[enemyUnits]);

  static Future<bool> show({
    required BuildContext context,
    required int playerUnits,
    required Map<UnitType, int> enemyRoster,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => LaunchAttackDialog(
        playerUnits: playerUnits,
        enemyRoster: enemyRoster,
      ),
    );
    return confirmed ?? false;
  }

  @override
  State<LaunchAttackDialog> createState() => _LaunchAttackDialogState();
}

class _LaunchAttackDialogState extends State<LaunchAttackDialog> {
  final ScrollController _messageScroll = ScrollController();

  @override
  void dispose() {
    _messageScroll.dispose();
    super.dispose();
  }

  Color get _titleInk => LaunchAttackDialog.titleColour.withValues(
    alpha: LaunchAttackDialog.textOpacity,
  );

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);

    return Dialog(
      backgroundColor: LaunchAttackDialog.panelColour.withValues(
        alpha: LaunchAttackDialog.panelOpacity,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: LaunchAttackDialog.titleColour.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: SizedBox(
        width: screen.width * LaunchAttackDialog.screenFraction,
        height: screen.height * LaunchAttackDialog.screenFraction,
        child: Column(
          children: [
            Expanded(child: _scrollingMessage()),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: ConfirmChoiceButtons(
                onCancel: () => Navigator.of(context).pop(false),
                onConfirm: () => Navigator.of(context).pop(true),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _scrollingMessage() {
    const double bar = LaunchAttackDialog.scrollbarThickness;

    return Scrollbar(
      controller: _messageScroll,
      thumbVisibility: true,
      thickness: bar,
      radius: const Radius.circular(bar),
      child: SingleChildScrollView(
        controller: _messageScroll,
        padding: const EdgeInsets.fromLTRB(20, 16, 20 + bar, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.headline,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _titleInk,
              ),
            ),
            const SizedBox(height: 10),
            for (final unit in UnitType.values)
              if ((widget.enemyRoster[unit] ?? 0) > 0)
                _EnemyLine(unit: unit, quantity: widget.enemyRoster[unit]!),
            const SizedBox(height: 6),
            Text(
              widget.totalLine,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: LaunchAttackDialog.enemyColour.withValues(
                  alpha: LaunchAttackDialog.textOpacity,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              LaunchAttackDialog.question,
              style: TextStyle(fontSize: 16, color: _titleInk),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnemyLine extends StatelessWidget {
  const _EnemyLine({required this.unit, required this.quantity});

  final UnitType unit;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 16,
      color: LaunchAttackDialog.enemyColour.withValues(
        alpha: LaunchAttackDialog.textOpacity,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '$quantity',
              style: style.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Text(unit.displayName, style: style),
        ],
      ),
    );
  }
}
