import '../text/game_strings.dart';
import 'unit_prices.dart';
import 'unit_type.dart';

List<String> bulletPointsFor(UnitType unit) {
  final damage = damageMultipliersFor(unit);
  return <String>[
    if (damage != null)
      GameStrings.strongVersus.fill(<Object?>[
        damage.against.displayName,
        formatMultiplier(damage.dealt),
      ]),
    unit.ladderNote,
    unit.roleNote,
  ];
}

String formatMultiplier(double value) {
  var text = value.toStringAsFixed(2);
  while (text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}
