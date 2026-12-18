import 'package:flutter/material.dart';
import '../text/game_strings.dart';

class ConfirmChoiceButtons extends StatelessWidget {
  const ConfirmChoiceButtons({
    required this.onCancel,
    required this.onConfirm,
    this.cancelLabel,
    this.confirmLabel,
    super.key,
  });

  final VoidCallback onCancel;

  final VoidCallback onConfirm;

  final String? cancelLabel;

  final String? confirmLabel;

  static const Color cancelColour = Color(0xFFB3352F);

  static const Color confirmColour = Color(0xFF2E7D4F);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ChoiceButton(
            label: cancelLabel ?? GameStrings.cancel.text,
            colour: cancelColour,
            icon: Icons.close,
            onPressed: onCancel,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _ChoiceButton(
            label: confirmLabel ?? GameStrings.confirm.text,
            colour: confirmColour,
            icon: Icons.check,
            onPressed: onConfirm,
          ),
        ),
      ],
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.colour,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final Color colour;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: colour,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      icon: Icon(icon, size: 20),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
