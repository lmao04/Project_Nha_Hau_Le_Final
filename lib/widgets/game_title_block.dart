import 'package:flutter/material.dart';
import '../text/game_strings.dart';

class TitleBlockStyle {
  const TitleBlockStyle({
    required this.titleSize,
    required this.subtitleSize,
    required this.gap,
    required this.subtitleOpacity,
  });

  static const TitleBlockStyle titleState = TitleBlockStyle(
    titleSize: 54,
    subtitleSize: 22,
    gap: 14,
    subtitleOpacity: 1,
  );

  static const TitleBlockStyle menuState = TitleBlockStyle(
    titleSize: 34,
    subtitleSize: 15,
    gap: 0,
    subtitleOpacity: 0.3,
  );

  final double titleSize;

  final double subtitleSize;

  final double gap;

  final double subtitleOpacity;

  static TitleBlockStyle lerp(
    TitleBlockStyle from,
    TitleBlockStyle to,
    double t,
  ) {
    if (t <= 0) {
      return from;
    }
    if (t >= 1) {
      return to;
    }
    double between(double a, double b) => a + (b - a) * t;
    return TitleBlockStyle(
      titleSize: between(from.titleSize, to.titleSize),
      subtitleSize: between(from.subtitleSize, to.subtitleSize),
      gap: between(from.gap, to.gap),
      subtitleOpacity: between(from.subtitleOpacity, to.subtitleOpacity),
    );
  }
}

class GameTitleBlock extends StatelessWidget {
  const GameTitleBlock({required this.style, super.key});

  final TitleBlockStyle style;

  static String get title => GameStrings.gameTitle.text;

  static String get subtitle => GameStrings.gameSubtitle.text;

  static const Color titleColour = Colors.white;
  static const Color subtitleColour = Color(0xFF9AA7B4);

  static const List<Shadow> readableOverPicture = <Shadow>[
    Shadow(blurRadius: 10, color: Color(0xE6000000)),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: style.titleSize,
            fontWeight: FontWeight.bold,
            color: titleColour,
            letterSpacing: 2,
            shadows: readableOverPicture,
          ),
        ),
        SizedBox(height: style.gap),
        Opacity(
          opacity: style.subtitleOpacity,
          child: Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: style.subtitleSize,
              color: subtitleColour,
              shadows: readableOverPicture,
            ),
          ),
        ),
      ],
    );
  }
}
