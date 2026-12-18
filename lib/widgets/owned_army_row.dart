import 'package:flutter/material.dart';

import '../army/unit_type.dart';
import '../screens/ui_config.dart';
import '../text/game_strings.dart';

class OwnedArmyRow extends StatelessWidget {
  const OwnedArmyRow({
    required this.selection,
    required this.onUnitDropped,
    required this.canAccept,
    super.key,
  });

  final Map<UnitType, int> selection;

  final void Function(UnitType unit) onUnitDropped;

  final bool Function(UnitType unit) canAccept;

  static String get label => GameStrings.ownedArmy.text;

  static String get hint => GameStrings.dragFromTopToBottom.text;

  static const Color borderColour = Color(0xFF4A5A6B);
  static const Color highlightColour = Color(0xFF2E7D4F);

  static const Color labelColour = Color(0xFFEDE3CC);

  static const Color hintColour = Color(0xFFA8A49C);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: labelColour,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                hint,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: ownedArmyHintTextSize,
                  fontStyle: FontStyle.italic,
                  color: hintColour,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: DragTarget<UnitType>(
            onWillAcceptWithDetails: (details) => canAccept(details.data),
            onAcceptWithDetails: (details) => onUnitDropped(details.data),
            builder: (context, candidate, rejected) {
              final isHovered = candidate.isNotEmpty;
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                  border: Border.all(
                    color: isHovered ? highlightColour : borderColour,
                    width: isHovered ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: selection.isEmpty
                    ? null
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final unit in UnitType.values)
                              if ((selection[unit] ?? 0) > 0)
                                _SelectedUnitChip(
                                  unit: unit,
                                  quantity: selection[unit]!,
                                ),
                          ],
                        ),
                      ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SelectedUnitChip extends StatelessWidget {
  const _SelectedUnitChip({required this.unit, required this.quantity});

  final UnitType unit;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF243447),
        border: Border.all(color: OwnedArmyRow.borderColour),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Center(
        child: Text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            unit.displayName,
            quantity,
          ]),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Color(0xFFEDE3CC),
          ),
        ),
      ),
    );
  }
}
