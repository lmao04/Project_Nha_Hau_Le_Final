import 'dart:ui';

import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/battle/path_finder.dart';
import 'package:nha_hau_le/battle/path_grid.dart';

const Offset mapCorner = Offset(20, 52);

class PathFixture {
  PathFixture({
    required this.label,
    required this.design,
    required this.campaign,
  }) : field = Rect.fromLTWH(
         mapCorner.dx,
         mapCorner.dy,
         mapSizeFor(campaign).width,
         mapSizeFor(campaign).height,
       ) {
    castle = design.placeIn(field);
    parts = CastleParts(castle, owner: BattleRole.defense);
  }

  final String label;

  final CastleDesign design;

  final int campaign;

  final Rect field;

  late final Castle castle;

  late final CastleParts parts;

  BattleRole get owner => parts.owner;
  BattleRole get attacker => BattleRole.offense;

  PathFinder finder({List<RaisedLadder> ladders = const <RaisedLadder>[]}) =>
      PathFinder(field: field, parts: parts, raisedLadders: ladders);

  CastleRing get outerRing => castle.outerRing;

  CastleRing get innerRing => castle.innerRing;

  CastleGate get westGate => outerRing.gateOn(CastleSide.west)!;

  CastlePart get westWall =>
      const CastlePart.wall(ring: 0, side: CastleSide.west);
  CastlePart get westGatePart =>
      const CastlePart.gate(ring: 0, side: CastleSide.west);

  Offset get outField => Offset(castle.footprint.left - 150, field.center.dy);

  Offset get outsideWestGate =>
      Offset(castle.footprint.left - 30, westGate.centre.dy);

  Offset get insideWestGate =>
      Offset(outerRing.interior.left + 25, westGate.centre.dy);

  Offset get courtyard => innerRing.interior.center;

  @override
  String toString() => label;
}

PathFixture playerCastleFixture() => PathFixture(
  label: "the player's castle",
  design: playerCastleDesign,
  campaign: 1,
);

PathFixture campaignOneFixture() => PathFixture(
  label: 'campaign 1 castle',
  design: campaignOneCastle,
  campaign: 1,
);

PathFixture campaignTwoFixture() => PathFixture(
  label: 'campaign 2 castle',
  design: campaignTwoCastle,
  campaign: 2,
);

PathFixture campaignThreeFixture() => PathFixture(
  label: 'campaign 3 castle (double wall)',
  design: campaignThreeCastle,
  campaign: 3,
);

List<PathFixture> everyFixture() => <PathFixture>[
  playerCastleFixture(),
  campaignOneFixture(),
  campaignTwoFixture(),
  campaignThreeFixture(),
];
