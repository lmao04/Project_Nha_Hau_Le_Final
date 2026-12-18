library;

import 'battle_config.dart';

bool sideHasTurnedDesperate({
  required int troopsLeft,
  required int startedWith,
}) {
  if (startedWith <= 0) {
    return false;
  }
  return troopsLeft < startedWith * desperateTroopFraction;
}
