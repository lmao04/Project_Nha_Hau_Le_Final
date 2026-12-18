import 'package:flutter/material.dart';

import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import 'unit_detail_dialog.dart';
import '../text/game_strings.dart';

class PurchaseConfirmDialog extends StatelessWidget {
  const PurchaseConfirmDialog({required this.selection, super.key});

  final Map<UnitType, int> selection;

  static const double panelOpacity = UnitDetailDialog.panelOpacity;
  static const double textOpacity = UnitDetailDialog.textOpacity;

  static const Color panelColour = Color(0xFF1B2838);
  static const Color titleColour = Color(0xFFEDE3CC);
  static const Color goldColour = Color(0xFFE0B330);
  static const Color cancelColour = Color(0xFF6B7683);
  static const Color confirmColour = Color(0xFF2E7D4F);

  static Future<bool> show({
    required BuildContext context,
    required Map<UnitType, int> selection,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => PurchaseConfirmDialog(selection: selection),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final total = totalPriceOf(selection);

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
              GameStrings.confirmPurchase.text,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: titleColour.withValues(alpha: textOpacity),
              ),
            ),
            const SizedBox(height: 12),
            for (final unit in UnitType.values)
              if ((selection[unit] ?? 0) > 0)
                _PurchaseLine(unit: unit, quantity: selection[unit]!),
            const SizedBox(height: 10),
            Text(
              GameStrings.totalGold.fill(<Object?>[total]),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: goldColour.withValues(alpha: textOpacity),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _DialogButton(
                  label: GameStrings.cancel.text,
                  colour: cancelColour,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
                const SizedBox(width: 12),
                _DialogButton(
                  label: GameStrings.confirm.text,
                  colour: confirmColour,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PurchaseLine extends StatelessWidget {
  const _PurchaseLine({required this.unit, required this.quantity});

  final UnitType unit;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 16,
      color: PurchaseConfirmDialog.titleColour.withValues(
        alpha: PurchaseConfirmDialog.textOpacity,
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
          const Spacer(),
          Text(
            GameStrings.goldAmount.fill(<Object?>[priceOf(unit) * quantity]),
            style: style.copyWith(
              color: PurchaseConfirmDialog.goldColour.withValues(
                alpha: PurchaseConfirmDialog.textOpacity,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({
    required this.label,
    required this.colour,
    required this.onPressed,
  });

  final String label;
  final Color colour;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: colour,
        foregroundColor: Colors.white,
      ),
      child: Text(label),
    );
  }
}
