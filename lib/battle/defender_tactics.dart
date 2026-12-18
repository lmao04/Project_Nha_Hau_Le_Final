import 'dart:ui';

import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import 'battle_config.dart';
import 'siege_tactics.dart';

UnitType? bestCounterFor(Map<UnitType, int> chargers, List<UnitType> from) {
  UnitType? best;
  var mostCountered = 0;
  for (final mine in from) {
    final beats = damageMultipliersFor(mine)?.against;
    final countered = beats == null ? 0 : (chargers[beats] ?? 0);
    if (countered > mostCountered) {
      best = mine;
      mostCountered = countered;
    }
  }
  return best;
}

double combinedHealthShare({
  required Iterable<double> healthsNow,
  required int ofUnits,
}) {
  if (ofUnits <= 0) {
    return 0;
  }
  final left = healthsNow.fold<double>(0, (total, health) => total + health);
  return left / (ofUnits * fullHealth);
}

List<Offset> lineAcross({
  required Offset breach,
  required Offset inwards,
  required double back,
  required double spread,
  required int howMany,
}) {
  if (howMany <= 0) {
    return <Offset>[];
  }
  final sideways = Offset(-inwards.dy, inwards.dx);
  final middle = breach + inwards * back;
  return <Offset>[
    for (var i = 0; i < howMany; i++)
      middle + sideways * ((i - (howMany - 1) / 2) * spread),
  ];
}

List<Offset> archerSpotsEitherSideOf({
  required Offset breach,
  required Offset inwards,
  required double back,
  required double spread,
  required int howMany,
}) {
  if (howMany <= 0) {
    return <Offset>[];
  }
  final sideways = Offset(-inwards.dy, inwards.dx);
  final middle = breach + inwards * back;
  return <Offset>[
    for (var i = 0; i < howMany; i++)
      middle + sideways * ((i.isEven ? 1 : -1) * (i ~/ 2 + 1) * spread),
  ];
}

Offset stepBackInto({
  required Offset here,
  required Offset inwards,
  required double distance,
}) => here + inwards * distance;

List<T> rearmostFirst<T>(
  Iterable<T> units, {
  required Offset Function(T) positionOf,
  required Offset castleMiddle,
}) {
  final sorted = units.toList()
    ..sort(
      (a, b) => (positionOf(b) - castleMiddle).distance.compareTo(
        (positionOf(a) - castleMiddle).distance,
      ),
    );
  return sorted;
}

Offset stepTowards({required Offset from, required Offset to}) =>
    stepAwayFrom(here: to, threat: from);

int archersOntoTheWalls({
  required int archers,
  required int spotsAvailable,
  int numerator = 3,
  int denominator = 4,
}) {
  if (archers <= 0 || spotsAvailable <= 0) {
    return 0;
  }
  final asManyAsFit = archers * numerator ~/ denominator;
  final atLeastHalf = (archers / 2).ceil();
  final wanted = asManyAsFit < atLeastHalf ? atLeastHalf : asManyAsFit;
  return wanted < spotsAvailable ? wanted : spotsAvailable;
}

bool isInsideShootingBand({
  required Offset spot,
  required Offset target,
  required double nearest,
  required double furthest,
}) {
  final away = (spot - target).distance;
  return away >= nearest && away <= furthest;
}

Offset ontoShootingBand({
  required Offset spot,
  required Offset target,
  required double nearest,
  required double furthest,
}) {
  final away = (spot - target).distance;
  if (away >= nearest && away <= furthest) {
    return spot;
  }
  final outwards = stepAwayFrom(here: spot, threat: target);
  return target + outwards * (away < nearest ? nearest : furthest);
}
