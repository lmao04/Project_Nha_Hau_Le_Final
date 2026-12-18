import 'package:flutter/material.dart';

import '../text/game_strings.dart';

class ArmyReturnButton extends StatelessWidget {
  const ArmyReturnButton({required this.onPressed, super.key});

  final VoidCallback onPressed;

  static const Color returnColour = Color(0xFF7E4440);

  static const double width = 64;
  static const double height = 44;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: returnColour,
          foregroundColor: Colors.white,
          padding: EdgeInsets.zero,
        ),
        child: Tooltip(
          message: GameStrings.returnToTheBase.text,
          child: const Icon(Icons.arrow_back),
        ),
      ),
    );
  }
}
