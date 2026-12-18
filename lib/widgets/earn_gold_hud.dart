import 'package:flutter/material.dart';

import '../game/earn_gold_attempt.dart';
import '../game/earn_gold_debug.dart';
import '../text/game_strings.dart';

class EarnGoldHud extends StatelessWidget {
  const EarnGoldHud({
    required this.attempt,
    required this.attemptsLeft,
    required this.rewardMessage,
    super.key,
  });

  final EarnGoldAttempt attempt;

  final int attemptsLeft;

  final String? rewardMessage;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              _TopStrip(attemptsLeft: attemptsLeft),
              const SizedBox(height: 10),
              SizedBox(
                height: 34,
                child: rewardMessage == null
                    ? null
                    : _RewardMessage(message: rewardMessage!),
              ),
              if (debugShowGoldNumbers) ...[
                const SizedBox(height: 6),
                _DebugPanel(attempt: attempt),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TopStrip extends StatelessWidget {
  const _TopStrip({required this.attemptsLeft});

  final int attemptsLeft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                GameStrings.earnGoldHint.text,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                GameStrings.attemptsLeft.fill(<Object?>[attemptsLeft]),
                style: const TextStyle(fontSize: 13, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardMessage extends StatelessWidget {
  const _RewardMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Color(0xFFE0B330),
        ),
      ),
    );
  }
}

class _DebugPanel extends StatelessWidget {
  const _DebugPanel({required this.attempt});

  final EarnGoldAttempt attempt;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: attempt,
      builder: (context, _) => Container(
        width: 400,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF7A1F1F).withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              GameStrings.debugTag.text,
              style: const TextStyle(
                fontSize: 10,
                letterSpacing: 2,
                color: Colors.white70,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                GameStrings.earnedOfTarget.fill(<Object?>[
                  attempt.earned,
                  attempt.target,
                ]),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: attempt.progress,
                minHeight: 6,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFFE0B330),
                ),
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                GameStrings.attemptPlan.fill(<Object?>[
                  attempt.tapCount,
                  attempt.slideCount,
                  attempt.gesturesLeft,
                ]),
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
