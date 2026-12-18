import 'package:flutter/material.dart';

import '../game/placeholder_images.dart';
import '../text/game_strings.dart';
import 'unit_detail_dialog.dart';

class AiAttackWarningDialog extends StatelessWidget {
  const AiAttackWarningDialog({super.key});

  static const double panelOpacity = UnitDetailDialog.panelOpacity;
  static const double textOpacity = UnitDetailDialog.textOpacity;

  static const Color panelColour = Color(0xFF1B2838);
  static const Color textColour = Color(0xFFEDE3CC);

  static const double maxWidth = 460;

  static const double imageHeight = 140;

  static Future<void> show({required BuildContext context}) {
    return showDialog<void>(
      context: context,
      builder: (context) => const AiAttackWarningDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: panelColour.withValues(alpha: panelOpacity),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  PlaceholderImages.aiAttackWarning,
                  height: imageHeight,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stack) => const SizedBox(
                    height: imageHeight,
                    child: ColoredBox(color: Color(0xFF7A3030)),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                GameStrings.enemyIsAttacking.text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textColour.withValues(alpha: textOpacity),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(GameStrings.ok.text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
