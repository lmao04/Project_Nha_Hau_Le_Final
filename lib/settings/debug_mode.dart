import 'package:flutter/foundation.dart';

import '../game/earn_gold_debug.dart';

class DebugMode {
  DebugMode._();

  static final ValueNotifier<bool> isOn = ValueNotifier<bool>(false);

  static void turnOn() {
    debugShowGoldNumbers = true;
    isOn.value = true;
  }

  static void turnOff() {
    debugShowGoldNumbers = false;
    isOn.value = false;
  }

  @visibleForTesting
  static void reset() => turnOff();
}
