import 'package:flutter/material.dart';

class CampaignCircle extends StatelessWidget {
  const CampaignCircle({
    required this.campaign,
    required this.label,
    required this.isUnlocked,
    required this.onPressed,
    this.lockedHint,
    super.key,
  });

  final int campaign;

  final String label;

  final bool isUnlocked;

  final VoidCallback onPressed;

  final String? lockedHint;

  static const double diameter = 108;

  static const Color unlockedColour = Color(0xFF2E7D4F);
  static const Color unlockedEdge = Color(0xFFEDE3CC);
  static const Color lockedColour = Color(0xFF3A444F);
  static const Color lockedEdge = Color(0xFF5A6673);
  static const Color labelColour = Color(0xFFEDE3CC);
  static const Color lockedLabelColour = Color(0xFF8A96A3);

  static const double lockedOpacity = 0.55;

  @override
  Widget build(BuildContext context) {
    final circle = Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isUnlocked ? unlockedColour : lockedColour,
        border: Border.all(
          color: isUnlocked ? unlockedEdge : lockedEdge,
          width: 2,
        ),
      ),
      child: Center(
        child: isUnlocked
            ? Text(
                '$campaign',
                style: const TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.lock, size: 40, color: Color(0xFFBFC6CE)),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isUnlocked)
          InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: circle,
          )
        else
          Opacity(
            opacity: lockedOpacity,
            child: IgnorePointer(child: circle),
          ),
        const SizedBox(height: 10),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: isUnlocked ? labelColour : lockedLabelColour,
          ),
        ),
        if (!isUnlocked && lockedHint != null) ...[
          const SizedBox(height: 4),
          SizedBox(
            width: diameter + 40,
            child: Text(
              lockedHint!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: lockedLabelColour),
            ),
          ),
        ],
      ],
    );
  }
}
