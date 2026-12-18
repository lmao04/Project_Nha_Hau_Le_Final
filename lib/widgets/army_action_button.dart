import 'package:flutter/material.dart';

class ArmyActionButton extends StatelessWidget {
  const ArmyActionButton({
    required this.label,
    required this.colour,
    required this.onPressed,
    super.key,
  });

  final String label;
  final Color colour;

  final VoidCallback? onPressed;

  static const Color resetColour = Color(0xFFB3352F);

  static const Color purchaseColour = Color(0xFF2E7D4F);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 170,
      height: 44,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: colour,
          foregroundColor: Colors.white,
        ),
        child: Text(label),
      ),
    );
  }
}
