import 'package:flutter/material.dart';

import '../battle/battle_unit.dart';
import '../text/game_strings.dart';

class BattleFunctionButtons extends StatelessWidget {
  const BattleFunctionButtons({
    required this.ladderAction,
    required this.onStop,
    required this.onLadderAction,
    super.key,
  });

  final LadderAction ladderAction;

  final VoidCallback onStop;
  final VoidCallback onLadderAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _FunctionButton(
          label: GameStrings.stop.text,
          enabled: true,
          onPressed: onStop,
          child: const Icon(Icons.stop, size: 22, color: Colors.white),
        ),
        const SizedBox(width: 8),
        _FunctionButton(
          label: ladderAction == LadderAction.putDown
              ? GameStrings.putDownLadder.text
              : GameStrings.pickUpLadder.text,
          enabled: ladderAction != LadderAction.none,
          onPressed: onLadderAction,
          child: LadderActionIcon(action: ladderAction),
        ),
      ],
    );
  }
}

class _FunctionButton extends StatelessWidget {
  const _FunctionButton({
    required this.label,
    required this.enabled,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final bool enabled;
  final VoidCallback onPressed;
  final Widget child;

  static const Color onColour = Color(0xFF3D5166);
  static const Color offColour = Color(0xFF6E7C8C);
  static const Color labelColour = Color(0xFFEDE3CC);

  static const double offOpacity = 0.5;

  @override
  Widget build(BuildContext context) {
    final button = Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: enabled ? onColour : offColour,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(height: 24, child: Center(child: child)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: labelColour,
              ),
            ),
          ),
        ],
      ),
    );

    if (!enabled) {
      return Opacity(
        opacity: offOpacity,
        child: IgnorePointer(child: button),
      );
    }

    return GestureDetector(onTap: onPressed, child: button);
  }
}

class LadderActionIcon extends StatelessWidget {
  const LadderActionIcon({required this.action, super.key});

  final LadderAction action;

  static const Color ladderColour = Color(0xFF8ED6A0);
  static const Color handColour = Color(0xFFEDE3CC);
  static const Color arrowColour = Color(0xFFF2C14E);

  static const Color offColour = Color(0xFFBFC6CE);

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(26, 24),
    painter: _LadderActionPainter(action),
  );
}

class _LadderActionPainter extends CustomPainter {
  const _LadderActionPainter(this.action);

  final LadderAction action;

  @override
  void paint(Canvas canvas, Size size) {
    final isOff = action == LadderAction.none;
    final ladder = Paint()
      ..color = isOff
          ? LadderActionIcon.offColour
          : LadderActionIcon.ladderColour
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    final hand = Paint()
      ..color = isOff
          ? LadderActionIcon.offColour
          : LadderActionIcon.handColour;
    final arrow = Paint()
      ..color = isOff
          ? LadderActionIcon.offColour
          : LadderActionIcon.arrowColour
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    const railLeft = 15.0;
    const railRight = 23.0;
    canvas.drawLine(
      const Offset(railLeft, 2),
      const Offset(railLeft, 22),
      ladder,
    );
    canvas.drawLine(
      const Offset(railRight, 2),
      const Offset(railRight, 22),
      ladder,
    );
    for (final y in <double>[6, 12, 18]) {
      canvas.drawLine(Offset(railLeft, y), Offset(railRight, y), ladder);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1, 14, 10, 8),
        const Radius.circular(2),
      ),
      hand,
    );
    for (final x in <double>[3, 6, 9]) {
      canvas.drawRect(Rect.fromLTWH(x - 1, 11, 2, 4), hand);
    }

    if (action == LadderAction.none) {
      return;
    }

    const top = 2.0;
    const bottom = 9.0;
    final isPickingUp = action == LadderAction.pickUp;
    final headAt = isPickingUp ? top : bottom;
    canvas.drawLine(const Offset(6, top), const Offset(6, bottom), arrow);
    canvas.drawLine(
      Offset(6, headAt),
      Offset(3, headAt + (isPickingUp ? 3 : -3)),
      arrow,
    );
    canvas.drawLine(
      Offset(6, headAt),
      Offset(9, headAt + (isPickingUp ? 3 : -3)),
      arrow,
    );
  }

  @override
  bool shouldRepaint(_LadderActionPainter oldDelegate) =>
      oldDelegate.action != action;
}
