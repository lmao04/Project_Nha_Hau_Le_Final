import 'package:flutter/material.dart';
import '../text/game_strings.dart';

class PauseButton extends StatelessWidget {
  const PauseButton({
    required this.isPaused,
    required this.enabled,
    required this.onPressed,
    super.key,
  });

  final bool isPaused;

  final bool enabled;

  final VoidCallback onPressed;

  static const Color runningColour = Color(0xFF3D5166);
  static const Color pausedColour = Color(0xFF2E7D4F);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 128,
      height: 34,
      child: ElevatedButton.icon(
        onPressed: enabled ? onPressed : null,
        icon: Icon(isPaused ? Icons.play_arrow : Icons.pause, size: 20),
        label: Text(
          isPaused ? GameStrings.resume.text : GameStrings.pause.text,
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: isPaused ? pausedColour : runningColour,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
