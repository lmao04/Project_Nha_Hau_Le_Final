import 'dart:ui';

import '../game/earn_gold_config.dart' show currentCampaign;
import 'battle_config.dart';
import 'battle_setup.dart';
import 'castle_design.dart';
import 'castle_layouts.dart';

class BattleField {
  const BattleField._();

  static const double left = 20;
  static const double top = 52;

  static const double unitRadius = 13;

  static MapSize get size => mapSizeFor(currentCampaign);

  static double get right => left + size.width;
  static double get bottom => top + size.height;

  static Rect get whole => Rect.fromLTRB(left, top, right, bottom);

  static Rect get attackerZone {
    final zoneWidth = size.width * attackerZoneFraction;
    return playerIsDefending
        ? Rect.fromLTRB(right - zoneWidth, top, right, bottom)
        : Rect.fromLTRB(left, top, left + zoneWidth, bottom);
  }

  static Castle get defenderCastle => playerIsDefending
      ? playerCastleDesign.mirrored.placeIn(whole, atLeftEnd: true)
      : enemyCastleFor(currentCampaign).placeIn(whole);

  static Rect get defenderZone => defenderCastle.deployZone;

  static Rect zoneFor(BattleRole role, {Castle? castle}) =>
      role == BattleRole.offense
      ? attackerZone
      : (castle ?? defenderCastle).deployZone;

  static bool canDeploy(BattleRole role, Offset point, {Castle? castle}) =>
      rectHoldsPoint(zoneFor(role, castle: castle), point);

  static bool isNeutral(Offset point, {Castle? castle}) =>
      rectHoldsPoint(whole, point) &&
      !canDeploy(BattleRole.offense, point) &&
      !canDeploy(BattleRole.defense, point, castle: castle);

  static Offset clampIntoZone(
    BattleRole role,
    Offset point, {
    Castle? castle,
  }) => clampInto(point, zoneFor(role, castle: castle));

  static const double _lineOneShare = 0.85;
  static const double _lineTwoShare = 0.55;
  static const double _lineThreeShare = 0.25;

  static double get lineOneX => _attackerLine(_lineOneShare);
  static double get lineTwoX => _attackerLine(_lineTwoShare);
  static double get lineThreeX => _attackerLine(_lineThreeShare);

  static double _attackerLine(double share) {
    final zone = attackerZone;
    return playerIsDefending
        ? zone.right - zone.width * share
        : zone.left + zone.width * share;
  }

  static Offset clampInto(Offset point, Rect zone) {
    return Offset(
      point.dx.clamp(zone.left, zone.right),
      point.dy.clamp(zone.top, zone.bottom),
    );
  }

  static bool isBelowField(Offset point) => point.dy > bottom;
}
