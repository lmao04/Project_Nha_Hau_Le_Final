import 'package:flutter/material.dart';

import '../text/game_strings.dart';

class VictoryScreen extends StatelessWidget {
  const VictoryScreen({required this.onContinue, super.key});

  final VoidCallback onContinue;

  static const String routeName = '/victory';

  static const Color background = Color(0xFF101820);
  static const Color headlineColour = Color(0xFF6FD99A);
  static const Color subtitleColour = Color(0xFFEDE3CC);

  static const double headlineSize = 44;
  static const double subtitleSize = 16;

  static Route<void> route({required VoidCallback onContinue}) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: routeName),
      builder: (context) => VictoryScreen(onContinue: onContinue),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          onContinue();
        }
      },
      child: _buildScreen(),
    );
  }

  Widget _buildScreen() {
    return Scaffold(
      backgroundColor: background,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onContinue,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                GameStrings.victoryHeadline.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: headlineSize,
                  fontWeight: FontWeight.bold,
                  color: headlineColour,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                GameStrings.pressAnywhereToContinue.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: subtitleSize,
                  color: subtitleColour,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
