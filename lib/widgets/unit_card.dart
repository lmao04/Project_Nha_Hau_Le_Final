import 'package:flutter/material.dart';

import '../army/unit_type.dart';
import 'unit_emblem.dart';
import '../text/game_strings.dart';

class UnitCard extends StatelessWidget {
  const UnitCard({
    required this.unit,
    required this.price,
    required this.canAfford,
    required this.onTap,
    super.key,
  });

  final UnitType unit;

  final int price;

  final bool canAfford;

  final VoidCallback onTap;

  static const Color panelColour = Color(0xFF243447);
  static const Color borderColour = Color(0xFF6E7C8C);
  static const Color nameColour = Color(0xFFEDE3CC);
  static const Color priceColour = Color(0xFFE0B330);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              color: panelColour,
              border: Border.all(color: borderColour, width: 2),
              borderRadius: BorderRadius.circular(6),
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Expanded(child: UnitEmblem(unit: unit)),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    unit.displayName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: nameColour,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    GameStrings.goldAmount.fill(<Object?>[price]),
                    style: const TextStyle(fontSize: 13, color: priceColour),
                  ),
                ),
              ],
            ),
          ),
          if (!canAfford) const UnaffordableStrike(),
        ],
      ),
    );
  }
}

class UnaffordableStrike extends StatelessWidget {
  const UnaffordableStrike({super.key});

  static const Color colour = Color(0xFFD63A3A);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(painter: _StrikePainter(), size: Size.infinite),
    );
  }
}

class _StrikePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset.zero,
      Offset(size.width, size.height),
      Paint()
        ..color = UnaffordableStrike.colour
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StrikePainter oldDelegate) => false;
}
