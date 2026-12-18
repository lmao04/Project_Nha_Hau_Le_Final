import 'package:flutter/material.dart';

import '../game/placeholder_images.dart';
import '../screens/ui_config.dart';
import '../text/game_strings.dart';

class SkipButton extends StatelessWidget {
  const SkipButton({required this.onSkip, super.key});

  final VoidCallback onSkip;

  static String get label => GameStrings.skip.text;

  static const Color iconColour = Color(skipIconColourValue);
  static const Color labelColour = Color(skipLabelColourValue);

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.all(skipButtonMargin),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSkip,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: skipButtonMinimumSize,
                minHeight: skipButtonMinimumSize,
              ),
              child: Padding(
                padding: const EdgeInsets.all(skipButtonPadding),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: skipLabelTextSize,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.5,
                        color: labelColour,
                        shadows: <Shadow>[
                          Shadow(blurRadius: 8, color: Color(0xCC000000)),
                        ],
                      ),
                    ),
                    const SizedBox(height: skipLabelGap),
                    ColorFiltered(
                      colorFilter: const ColorFilter.mode(
                        iconColour,
                        BlendMode.srcIn,
                      ),
                      child: Image.asset(
                        PlaceholderImages.skipIcon,
                        width: skipIconSize,
                        height: skipIconSize,
                        errorBuilder: (context, error, stack) => const SizedBox(
                          width: skipIconSize,
                          height: skipIconSize,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
