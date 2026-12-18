import 'package:flutter/material.dart';

import 'confirm_choice_buttons.dart';
import 'unit_detail_dialog.dart';
import '../text/game_strings.dart';

class RetreatDialog extends StatelessWidget {
  const RetreatDialog({super.key});

  static const double panelOpacity = UnitDetailDialog.panelOpacity;
  static const double textOpacity = UnitDetailDialog.textOpacity;

  static const Color panelColour = Color(0xFF1B2838);
  static const Color titleColour = Color(0xFFEDE3CC);
  static const Color warningColour = Color(0xFFE2756B);

  static const double maxWidth = 460;

  static String get title => GameStrings.retreatTheBattle.text;

  static String get warning => GameStrings.retreatWarning.text;

  static Future<bool> show({required BuildContext context}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => const RetreatDialog(),
    );
    return confirmed ?? false;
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
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: titleColour.withValues(alpha: textOpacity),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                warning,
                style: TextStyle(
                  fontSize: 15,
                  color: warningColour.withValues(alpha: textOpacity),
                ),
              ),
              const SizedBox(height: 16),
              ConfirmChoiceButtons(
                onCancel: () => Navigator.of(context).pop(false),
                onConfirm: () => Navigator.of(context).pop(true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
