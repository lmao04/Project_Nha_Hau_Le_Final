import 'package:flutter/material.dart';
import '../text/game_strings.dart';

class EarnGoldSummary extends StatelessWidget {
  const EarnGoldSummary({required this.earned, super.key});

  final int earned;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF0E141B),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            GameStrings.youEarnedGold.fill(<Object?>[earned]),
            style: const TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.bold,
              color: Color(0xFFE0B330),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            GameStrings.returningToYourBase.text,
            style: const TextStyle(fontSize: 16, color: Color(0xFF9AA7B4)),
          ),
        ],
      ),
    );
  }
}
