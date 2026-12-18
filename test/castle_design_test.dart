import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

const Map<int, (double, double)> enemyCastleAreaBands = <int, (double, double)>{
  1: (0.20, 0.25),
  2: (0.27, 0.33),
  3: (0.39, 0.41),
};

const List<(CastleDesign, int)> everyCastle = <(CastleDesign, int)>[
  (playerCastleDesign, 1),
  (campaignOneCastle, 1),
  (campaignTwoCastle, 2),
  (campaignThreeCastle, 3),
];

Castle placed(CastleDesign design) => design.placeIn(BattleField.whole);

Rect mapOf(int campaign) {
  final size = mapSizeFor(campaign);
  return Rect.fromLTWH(
    BattleField.left,
    BattleField.top,
    size.width,
    size.height,
  );
}

DeploymentState defenderIn(
  CastleDesign design, {
  Map<UnitType, int> roster = placeholderEnemyRoster,
}) => DeploymentState(
  roster: roster,
  role: BattleRole.defense,
  castle: placed(design),
);

void expectFitsOn(Castle castle, Rect map, String name) {
  final footprint = castle.footprint;

  expect(footprint.left, greaterThan(map.left), reason: name);
  expect(footprint.right, lessThan(map.right), reason: name);
  expect(footprint.top, greaterThan(map.top), reason: name);
  expect(footprint.bottom, lessThan(map.bottom), reason: name);
}

Offset spotOf(DeploymentState state, FieldUnit unit) =>
    unit.position ?? state.unitById(unit.carrierId!)!.position!;

void main() {
  setUp(() => currentCampaign = 1);
  tearDown(() => currentCampaign = 1);

  group('every castle keeps to the general rules', () {
    test('at least three walls enclose the base', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        expect(design.wallCount, greaterThanOrEqualTo(3), reason: name);
        expect(design.wallCount % 4, 0, reason: '$name is made of rings');
        for (final ring in placed(design).rings) {
          expect(ring.wallBands, hasLength(4), reason: name);
        }
      }
    });

    test('between one and three stairways, never none and never four', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        expect(
          design.stairwayCount,
          inInclusiveRange(fewestStairways, mostStairways),
          reason: name,
        );
      }
    });

    test('every way in has a gate', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        expect(design.gateCount, greaterThanOrEqualTo(1), reason: name);
        for (var i = 0; i < design.rings.length; i++) {
          expect(
            design.rings[i].gates,
            isNotEmpty,
            reason: '$name ring $i has no gate',
          );
        }
      }
    });

    test('every stairway is built inside its wall, not outside', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        final castle = placed(design);
        for (final ring in castle.rings) {
          for (final stairway in ring.stairways) {
            expect(
              ring.interior.contains(stairway.rect.center),
              isTrue,
              reason: '$name: a stairway is not inside its ring',
            );
            expect(
              stairway.reachableFromOutside,
              isFalse,
              reason: '$name: stairways are reached through the interior',
            );
          }
        }
      }
    });

    test(
      'every gate fills the thickness of its wall, clear of the corners',
      () {
        for (final (design, campaign) in everyCastle) {
          currentCampaign = campaign;
          final name = design.name;
          final castle = placed(design);
          for (final ring in castle.rings) {
            for (final gate in ring.gates) {
              final wall = ring.wallOn(gate.side);
              expect(
                wall.contains(gate.rect.center),
                isTrue,
                reason: '$name: a gate is not in its wall',
              );
              if (gate.side.isUpright) {
                expect(gate.rect.top, greaterThan(ring.footprint.top));
                expect(gate.rect.bottom, lessThan(ring.footprint.bottom));
              } else {
                expect(gate.rect.left, greaterThan(ring.footprint.left));
                expect(gate.rect.right, lessThan(ring.footprint.right));
              }
            }
          }
        }
      },
    );

    test('a castle stands at the defender end of the map, inside it', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        final castle = placed(design);
        final map = BattleField.whole;

        expect(map.contains(castle.footprint.topLeft), isTrue, reason: name);
        expect(
          castle.footprint.right,
          lessThanOrEqualTo(map.right),
          reason: name,
        );
        expect(
          castle.footprint.left,
          greaterThan(BattleField.attackerZone.right),
          reason: '$name must not reach into the attacker zone',
        );
      }
    });
  });

  group('the player castle', () {
    const design = playerCastleDesign;

    test('one wall ring, one gate, two stairways', () {
      expect(design.rings, hasLength(1));
      expect(design.wallCount, 4);
      expect(design.gateCount, 1);
      expect(design.stairwayCount, 2);
    });

    test('its gate faces the attacker', () {
      expect(design.rings.single.gates.single.side, CastleSide.west);
    });

    test('its two stairways are on opposite sides', () {
      final sides = design.rings.single.stairways
          .map((stairway) => stairway.side)
          .toList();
      expect(sides, hasLength(2));
      expect(sides.toSet(), hasLength(2), reason: 'not the same side twice');
      const facing = <CastleSide, CastleSide>{
        CastleSide.north: CastleSide.south,
        CastleSide.south: CastleSide.north,
        CastleSide.west: CastleSide.east,
        CastleSide.east: CastleSide.west,
      };
      expect(facing[sides.first], sides.last);
    });
  });

  group("the player's castle is the same size in every campaign", () {
    test('it fits on all three maps, with ground left round it', () {
      for (final campaign in <int>[1, 2, 3]) {
        final map = mapOf(campaign);

        expectFitsOn(
          playerCastleDesign.placeIn(map),
          map,
          'campaign $campaign',
        );
      }
    });

    test('its share of the map shrinks as the maps grow', () {
      final shares = <double>[
        for (final campaign in <int>[1, 2, 3])
          playerCastleDesign.areaFractionOf(mapSizeFor(campaign)),
      ];

      expect(shares.first, greaterThan(shares[1]));
      expect(shares[1], greaterThan(shares.last));
    });
  });

  group('the enemy castles', () {
    test('campaign 1 is the smallest: one ring, 1 gate, 1 stairway', () {
      expect(campaignOneCastle.rings, hasLength(1));
      expect(campaignOneCastle.gateCount, 1);
      expect(campaignOneCastle.stairwayCount, 1);
    });

    test('campaign 2 is middling: one ring, 1 gate, 2 stairways', () {
      expect(campaignTwoCastle.rings, hasLength(1));
      expect(campaignTwoCastle.gateCount, 1);
      expect(campaignTwoCastle.stairwayCount, 2);
    });

    test('campaign 3 is the largest, and grows with each campaign', () {
      expect(campaignTwoCastle.area, greaterThan(campaignOneCastle.area));
      expect(campaignThreeCastle.area, greaterThan(campaignTwoCastle.area));
    });

    test('each one covers its share of the map', () {
      enemyCastleAreaBands.forEach((campaign, band) {
        final design = enemyCastleFor(campaign);
        final share = design.areaFractionOf(mapSizeFor(campaign));
        expect(
          share,
          inInclusiveRange(band.$1, band.$2),
          reason:
              '${design.name} covers '
              '${(share * 100).toStringAsFixed(1)}% of the map',
        );
      });
    });

    test('campaign 3 never passes 41% of its map', () {
      expect(
        campaignThreeCastle.areaFractionOf(mapSizeFor(3)),
        lessThanOrEqualTo(0.41),
      );
      expect(
        campaignThreeCastle.areaFractionOf(mapSizeFor(3)),
        greaterThan(0.39),
      );
    });

    test('each one fits on its own map, with ground left round it', () {
      for (final campaign in enemyCastleAreaBands.keys) {
        final design = enemyCastleFor(campaign);
        final map = mapOf(campaign);
        final castle = design.placeIn(map);

        expectFitsOn(castle, map, design.name);
      }
    });

    test('the campaign table covers all three, and falls back safely', () {
      expect(enemyCastleFor(1), campaignOneCastle);
      expect(enemyCastleFor(2), campaignTwoCastle);
      expect(enemyCastleFor(3), campaignThreeCastle);
      expect(enemyCastleFor(99), campaignOneCastle);
    });
  });

  group("campaign 3's two wall layers", () {
    late Castle castle;

    setUp(() => castle = placed(campaignThreeCastle));

    test('there really are two separate rings', () {
      expect(castle.rings, hasLength(2));
      expect(castle.wallCount, 8);
      expect(castle.outerRing.footprint, castle.footprint);
      expect(castle.innerRing.footprint, isNot(castle.footprint));
    });

    test(
      'the inner ring sits inside the outer one, with a bailey round it',
      () {
        final bailey = castle.outerRing.interior;
        final inner = castle.innerRing.footprint;

        expect(bailey.contains(inner.topLeft), isTrue);
        expect(inner.right, lessThan(bailey.right));
        expect(inner.bottom, lessThan(bailey.bottom));
        expect(inner.left, greaterThan(bailey.left));
        expect(inner.top, greaterThan(bailey.top));

        expect(inner.left - bailey.left, greaterThan(100));
      },
    );

    test('the outer ring carries 2 gates and all 3 stairways', () {
      expect(castle.outerRing.gates, hasLength(2));
      expect(castle.outerRing.stairways, hasLength(3));
      expect(
        castle.outerRing.gates.map((gate) => gate.side).toSet(),
        <CastleSide>{CastleSide.west, CastleSide.south},
      );
    });

    test('the inner ring has 1 gate and no stairways of its own', () {
      expect(castle.innerRing.gates, hasLength(1));
      expect(castle.innerRing.gates.single.side, CastleSide.west);
      expect(castle.innerRing.stairways, isEmpty);
    });

    test('the way in runs outer gate, across the bailey, then inner gate', () {
      final outerGate = castle.outerRing.gateOn(CastleSide.west)!;
      final innerGate = castle.innerRing.gateOn(CastleSide.west)!;

      expect(innerGate.rect.left, greaterThan(outerGate.rect.right));
      expect(castle.courtyard.left, greaterThanOrEqualTo(innerGate.rect.right));
    });

    test('the courtyard is the ground inside the inner ring', () {
      expect(castle.courtyard, castle.innerRing.interior);
      expect(
        castle.outerRing.interior.contains(castle.courtyard.center),
        isTrue,
      );
    });
  });

  group('the default formation works in all four castles', () {
    test('Archers stand on the front wall, the rest behind the gate', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        final castle = placed(design);
        final state = defenderIn(
          design,
          roster: <UnitType, int>{UnitType.archer: wallArcherCapacity + 2},
        );
        final frontWall = castle.outerRing.wallOn(CastleSide.west);
        final archers = state.deployed.toList();

        final onWall = archers
            .where((unit) => unit.position!.dx == frontWall.center.dx)
            .toList();
        final behindGate = archers
            .where((unit) => unit.position!.dx != frontWall.center.dx)
            .toList();

        expect(onWall, hasLength(wallArcherCapacity), reason: name);
        expect(behindGate, hasLength(2), reason: name);
        for (final archer in behindGate) {
          expect(
            archer.position!.dx,
            greaterThan(frontWall.right),
            reason: '$name: behind the gate, not in it',
          );
          expect(
            archer.position!.dy,
            inInclusiveRange(
              castle.frontGate.rect.top,
              castle.frontGate.rect.bottom,
            ),
            reason: '$name: level with the gate',
          );
        }
      }
    });

    test('Infantry, Cavalry and Onagers wait in the courtyard', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        final castle = placed(design);
        final state = defenderIn(
          design,
          roster: <UnitType, int>{
            UnitType.infantry: 2,
            UnitType.cavalry: 1,
            UnitType.onager: 1,
          },
        );

        for (final unit in state.deployed) {
          final at = unit.position!;
          expect(
            at.dx,
            inInclusiveRange(castle.courtyard.left, castle.courtyard.right),
            reason: name,
          );
          expect(
            at.dy,
            inInclusiveRange(castle.courtyard.top, castle.courtyard.bottom),
            reason: name,
          );
        }
      }
    });

    test('nobody is left outside their own castle', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        final state = defenderIn(design);

        expect(state.deployed, isNotEmpty, reason: name);
        for (final unit in state.deployed) {
          final at = spotOf(state, unit);
          expect(
            state.canDeployAt(at),
            isTrue,
            reason: '$name: ${unit.type.displayName} at $at is outside',
          );
          expect(
            BattleField.isNeutral(at, castle: state.castle),
            isFalse,
            reason: '$name: on neutral ground',
          );
        }
      }
    });

    test('the Default button puts everyone back inside the castle', () {
      for (final (design, campaign) in everyCastle) {
        currentCampaign = campaign;
        final name = design.name;
        final state = defenderIn(design);
        state.place(state.deployed.first, const Offset(30, 60));

        state.resetToDefault();

        for (final unit in state.deployed) {
          expect(state.canDeployAt(spotOf(state, unit)), isTrue, reason: name);
        }
      }
    });
  });
}
