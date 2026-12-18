import 'package:flutter/material.dart';

import '../army/unit_facts.dart';
import '../army/unit_type.dart';
import '../text/game_strings.dart';

class UnitDetailDialog extends StatelessWidget {
  const UnitDetailDialog({required this.unit, required this.price, super.key});

  final UnitType unit;
  final int price;

  static const double panelOpacity = 0.6;

  static const double textOpacity = 0.9;

  static const Color panelColour = Color(0xFF1B2838);
  static const Color titleColour = Color(0xFFEDE3CC);
  static const Color priceColour = Color(0xFFE0B330);
  static const Color bulletColour = Color(0xFFDCE6F0);

  static Future<void> show({
    required BuildContext context,
    required UnitType unit,
    required int price,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => UnitDetailDialog(unit: unit, price: price),
    );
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
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              unit.displayName,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: titleColour.withValues(alpha: textOpacity),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              GameStrings.goldAmount.fill(<Object?>[price]),
              style: TextStyle(
                fontSize: 17,
                color: priceColour.withValues(alpha: textOpacity),
              ),
            ),
            const SizedBox(height: 12),
            for (final bullet in bulletPointsFor(unit))
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Text(
                  '• $bullet',
                  style: TextStyle(
                    fontSize: 15,
                    color: bulletColour.withValues(alpha: textOpacity),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
