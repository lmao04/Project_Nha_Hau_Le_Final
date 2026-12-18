import 'package:flutter/material.dart';
import '../text/game_strings.dart';

class NoRetreatMessage {
  static String get text => GameStrings.noRetreatFromThisSiege.text;

  static const Duration visibleFor = Duration(seconds: 4);

  static const double width = 360;

  bool get hasBeenShown => _hasBeenShown;
  bool _hasBeenShown = false;

  bool showOnce(BuildContext context) {
    if (_hasBeenShown) {
      return false;
    }
    _hasBeenShown = true;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          duration: visibleFor,
          behavior: SnackBarBehavior.floating,
          width: width,
        ),
      );
    return true;
  }
}
