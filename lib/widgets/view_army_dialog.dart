import 'package:flutter/material.dart';

import '../army/army_group.dart';
import 'unit_detail_dialog.dart';
import '../text/game_strings.dart';

class ViewArmyDialog extends StatelessWidget {
  const ViewArmyDialog({required this.army, super.key});

  final List<ArmyGroup> army;

  static const double panelOpacity = UnitDetailDialog.panelOpacity;
  static const double textOpacity = UnitDetailDialog.textOpacity;

  static const Color panelColour = Color(0xFF1B2838);
  static const Color titleColour = Color(0xFFEDE3CC);
  static const Color healthyColour = Color(0xFF4CAF6B);
  static const Color hurtColour = Color(0xFFD6A93A);
  static const Color criticalColour = Color(0xFFD63A3A);

  static Future<void> show({
    required BuildContext context,
    required List<ArmyGroup> army,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => ViewArmyDialog(army: army),
    );
  }

  static Color healthColour(int healthPercent) {
    if (healthPercent >= 67) {
      return healthyColour;
    }
    if (healthPercent >= 34) {
      return hurtColour;
    }
    return criticalColour;
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: panelColour.withValues(alpha: panelOpacity),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: titleColour.withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              GameStrings.yourArmy.text,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: titleColour.withValues(alpha: textOpacity),
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [for (final group in army) _ArmyLine(group: group)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArmyLine extends StatelessWidget {
  const _ArmyLine({required this.group});

  final ArmyGroup group;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 15,
      color: ViewArmyDialog.titleColour.withValues(
        alpha: ViewArmyDialog.textOpacity,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Text(
              '${group.quantity}',
              style: style.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          SizedBox(
            width: 90,
            child: Text(group.unit.displayName, style: style),
          ),
          SizedBox(
            width: 110,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: group.healthPercent / 100,
                minHeight: 9,
                backgroundColor: Colors.white24,
                valueColor: AlwaysStoppedAnimation<Color>(
                  ViewArmyDialog.healthColour(group.healthPercent),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text('${group.healthPercent}%', style: style),
        ],
      ),
    );
  }
}
