import 'package:flutter/material.dart';

import '../text/game_strings.dart';

class DebugOptionsRow extends StatelessWidget {
  const DebugOptionsRow({
    required this.showGoldNumbers,
    required this.onGoldInfo,
    required this.onTestBattle,
    required this.onHealAllUnits,
    required this.onCredits,
    super.key,
  });

  final bool showGoldNumbers;

  final VoidCallback onGoldInfo;
  final VoidCallback onTestBattle;
  final VoidCallback onHealAllUnits;
  final VoidCallback onCredits;

  static const Color onColour = Color(0xFFE08A1E);

  static const Color offColour = Color(0xFF55606B);

  static const double buttonHeight = 34;

  static const double spacing = 8;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: _options()),
      ),
    );
  }

  List<Widget> _options() {
    return <Widget>[
      _DebugOptionButton(
        key: const Key('debugShowGoldNumbers'),
        label: GameStrings.debugGoldInfo.text,
        tooltip: GameStrings.debugShowEarnGoldTotal.text,
        colour: showGoldNumbers ? onColour : offColour,
        onPressed: onGoldInfo,
      ),
      const SizedBox(width: spacing),
      _DebugOptionButton(
        key: const Key('debugTestBattle'),
        label: GameStrings.debugStartTestBattle.text,
        colour: offColour,
        onPressed: onTestBattle,
      ),
      const SizedBox(width: spacing),
      _DebugOptionButton(
        key: const Key('debugHealAllUnits'),
        label: GameStrings.debugHealAllUnits.text,
        colour: offColour,
        onPressed: onHealAllUnits,
      ),
      const SizedBox(width: spacing),
      _DebugOptionButton(
        key: const Key('debugCredits'),
        label: GameStrings.debugCredits.text,
        colour: offColour,
        onPressed: onCredits,
      ),
    ];
  }
}

class _DebugOptionButton extends StatelessWidget {
  const _DebugOptionButton({
    required this.label,
    required this.colour,
    required this.onPressed,
    this.tooltip,
    super.key,
  });

  final String label;
  final Color colour;
  final VoidCallback onPressed;

  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      height: DebugOptionsRow.buttonHeight,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: colour,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          textStyle: const TextStyle(fontSize: 13),
        ),
        child: Text(label),
      ),
    );
    final words = tooltip;
    return words == null ? button : Tooltip(message: words, child: button);
  }
}
