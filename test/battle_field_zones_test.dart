import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_layouts.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';

const double originalWidth = 760;
const double originalHeight = 248;

const Map<int, (double, double)> wantedStretch = <int, (double, double)>{
  1: (1.5, 1.0),
  2: (2.0, 1.2),
  3: (2.2, 1.5),
};

const Map<int, (double, double)> wantedSize = <int, (double, double)>{
  1: (1140, 248),
  2: (1520, 297.6),
  3: (1672, 372),
};

const double drawingAreaHeight = 450;

void main() {
  setUp(() => currentCampaign = 1);
  tearDown(() => currentCampaign = 1);

  group('the map size', () {
    test('they all start from the same original map', () {
      expect(originalMapSize.width, originalWidth);
      expect(originalMapSize.height, originalHeight);
    });

    test('campaign 1 is one and a half times as wide, and no taller', () {
      final map = mapSizeFor(1);

      expect(mapStretchFor(1).width, 1.5);
      expect(mapStretchFor(1).height, 1.0);
      expect(map.width, 1.5 * originalWidth);
      expect(map.width, 1140);
      expect(map.height, originalHeight, reason: 'exactly as it was');
    });

    test('each campaign stretches the original map by its own two numbers', () {
      wantedStretch.forEach((campaign, wanted) {
        final stretch = mapStretchFor(campaign);

        expect(stretch.width, wanted.$1, reason: 'campaign $campaign width');
        expect(stretch.height, wanted.$2, reason: 'campaign $campaign height');
      });
    });

    test('which gives each campaign its own size, in game pixels', () {
      wantedSize.forEach((campaign, wanted) {
        final map = mapSizeFor(campaign);

        expect(
          map.width,
          closeTo(wanted.$1, 0.0001),
          reason: 'campaign $campaign',
        );
        expect(
          map.height,
          closeTo(wanted.$2, 0.0001),
          reason: 'campaign $campaign',
        );
        expect(map.width, originalWidth * mapStretchFor(campaign).width);
        expect(map.height, originalHeight * mapStretchFor(campaign).height);
      });
    });

    test('the maps grow as the campaigns go on, both ways', () {
      final widths = <double>[for (var c = 1; c <= 3; c++) mapSizeFor(c).width];
      final heights = <double>[
        for (var c = 1; c <= 3; c++) mapSizeFor(c).height,
      ];

      expect(widths, orderedEquals(<double>[...widths]..sort()));
      expect(heights, orderedEquals(<double>[...heights]..sort()));
      expect(widths.first, lessThan(widths.last));
      expect(heights.first, lessThan(heights.last));
    });

    test('all three are distinct, so no campaign borrows another map', () {
      final sizes = <String>{
        for (var c = 1; c <= 3; c++)
          '${mapSizeFor(c).width}x${mapSizeFor(c).height}',
      };

      expect(sizes, hasLength(3));
    });

    test('every campaign map fits inside the drawing area', () {
      for (var campaign = 1; campaign <= 3; campaign++) {
        expect(
          BattleField.top + mapSizeFor(campaign).height,
          lessThanOrEqualTo(drawingAreaHeight),
          reason: "campaign $campaign's map is too tall to be drawn",
        );
      }
    });

    test('the field itself is that size, starting where it always did', () {
      expect(BattleField.left, 20);
      expect(BattleField.top, 52);
      expect(BattleField.whole.width, 1140);
      expect(BattleField.whole.height, 248);
      expect(BattleField.right, 1160);
      expect(BattleField.bottom, 300);
    });

    test('every campaign has a map, and an unknown one falls back', () {
      for (final campaign in <int>[1, 2, 3]) {
        expect(mapSizeFor(campaign).width, greaterThan(0));
        expect(mapSizeFor(campaign).height, greaterThan(0));
      }
      expect(mapSizeFor(99).width, mapSizeFor(1).width);
      expect(mapSizeFor(99).height, mapSizeFor(1).height);
      expect(defaultMapStretch.width, mapStretchFor(1).width);
    });

    test('the map follows the campaign it is asked about', () {
      for (final campaign in <int>[1, 2, 3]) {
        currentCampaign = campaign;
        expect(BattleField.whole.width, mapSizeFor(campaign).width);
        expect(BattleField.whole.height, mapSizeFor(campaign).height);
      }
    });
  });

  group("the attacker's deployment zone", () {
    test('it is exactly one fifth of the map width', () {
      final map = BattleField.whole;
      final zone = BattleField.attackerZone;

      expect(attackerZoneFraction, 1 / 5);
      expect(zone.width, map.width / 5);
      expect(zone.width, 228);
    });

    test('it sits at the attacker own end, the full height of the map', () {
      final map = BattleField.whole;
      final zone = BattleField.attackerZone;

      expect(zone.left, map.left);
      expect(zone.top, map.top);
      expect(zone.bottom, map.bottom);
      expect(zone.right, lessThan(map.center.dx));
    });

    test('it stays one fifth in every campaign', () {
      for (final campaign in <int>[1, 2, 3]) {
        currentCampaign = campaign;
        expect(
          BattleField.attackerZone.width,
          closeTo(BattleField.whole.width / 5, 0.0001),
          reason: 'campaign $campaign',
        );
      }
    });

    test('the two zones are opposite each other, and never touch', () {
      for (final campaign in <int>[1, 2, 3]) {
        currentCampaign = campaign;
        expect(
          BattleField.attackerZone.right,
          lessThan(BattleField.defenderZone.left),
          reason: 'campaign $campaign',
        );
      }
    });
  });

  group("the defender's deployment zone is their whole castle", () {
    test('it is the castle footprint, not one fifth of the map', () {
      expect(BattleField.defenderZone, BattleField.defenderCastle.footprint);
      expect(
        BattleField.defenderZone.width,
        isNot(BattleField.attackerZone.width),
      );
    });

    test('the walls themselves count, so defenders can stand on them', () {
      for (final design in allCastleDesigns) {
        final castle = design.placeIn(BattleField.whole);
        for (final ring in castle.rings) {
          for (final side in CastleSide.values) {
            final wall = ring.wallOn(side);
            expect(
              BattleField.canDeploy(
                BattleRole.defense,
                wall.center,
                castle: castle,
              ),
              isTrue,
              reason: '${design.name}: the ${side.name} wall',
            );
          }
        }
      }
    });

    test('the courtyard, the bailey and the stairways all count', () {
      final castle = campaignThreeCastle.placeIn(BattleField.whole);
      final bailey = Offset(
        castle.outerRing.interior.left + 20,
        castle.outerRing.interior.center.dy,
      );

      for (final spot in <Offset>[
        castle.courtyard.center,
        bailey,
        castle.outerRing.stairways.first.centre,
        castle.frontGate.centre,
      ]) {
        expect(
          BattleField.canDeploy(BattleRole.defense, spot, castle: castle),
          isTrue,
          reason: '$spot',
        );
      }
    });

    test('the ground outside the castle does not count', () {
      final castle = BattleField.defenderCastle;

      for (final spot in <Offset>[
        Offset(castle.footprint.left - 10, castle.footprint.center.dy),
        Offset(castle.footprint.center.dx, castle.footprint.top - 10),
        Offset(castle.footprint.center.dx, castle.footprint.bottom + 10),
      ]) {
        expect(
          BattleField.canDeploy(BattleRole.defense, spot),
          isFalse,
          reason: '$spot is outside the walls',
        );
      }
    });
  });

  group('the neutral territory between them', () {
    test('it exists, and it is the ground between zone and castle', () {
      final between = Offset(
        (BattleField.attackerZone.right + BattleField.defenderZone.left) / 2,
        BattleField.whole.center.dy,
      );

      expect(BattleField.isNeutral(between), isTrue);
      expect(BattleField.canDeploy(BattleRole.offense, between), isFalse);
      expect(BattleField.canDeploy(BattleRole.defense, between), isFalse);
    });

    test('the ground above and below the castle is neutral too', () {
      final castle = BattleField.defenderCastle;

      expect(
        BattleField.isNeutral(
          Offset(castle.footprint.center.dx, BattleField.top + 2),
        ),
        isTrue,
      );
      expect(
        BattleField.isNeutral(
          Offset(castle.footprint.center.dx, BattleField.bottom - 2),
        ),
        isTrue,
      );
    });

    test('neither zone is neutral', () {
      expect(BattleField.isNeutral(BattleField.attackerZone.center), isFalse);
      expect(BattleField.isNeutral(BattleField.defenderZone.center), isFalse);
    });

    group('no unit can be deployed there', () {
      test('the attacker is pulled back to their own zone', () {
        final state = DeploymentState(
          roster: <UnitType, int>{UnitType.infantry: 1},
          role: BattleRole.offense,
        );
        final unit = state.units.single;
        final neutral = Offset(
          BattleField.attackerZone.right + 100,
          BattleField.whole.center.dy,
        );

        expect(state.canDeployAt(neutral), isFalse);
        state.place(unit, neutral);

        expect(BattleField.isNeutral(unit.position!), isFalse);
        expect(state.canDeployAt(unit.position!), isTrue);
        expect(unit.position!.dx, BattleField.attackerZone.right);
      });

      test('the attacker cannot reach into the castle either', () {
        final state = DeploymentState(
          roster: <UnitType, int>{UnitType.infantry: 1},
          role: BattleRole.offense,
        );
        final unit = state.units.single;

        state.place(unit, BattleField.defenderCastle.courtyard.center);

        expect(BattleField.defenderCastle.holds(unit.position!), isFalse);
        expect(unit.position!.dx, BattleField.attackerZone.right);
      });

      test('the defender is pulled back inside their castle', () {
        final state = DeploymentState(
          roster: <UnitType, int>{UnitType.infantry: 1},
          role: BattleRole.defense,
        );
        final unit = state.units.single;
        final neutral = Offset(
          BattleField.defenderZone.left - 100,
          BattleField.whole.center.dy,
        );

        expect(state.canDeployAt(neutral), isFalse);
        state.place(unit, neutral);

        expect(state.castle.holds(unit.position!), isTrue);
        expect(unit.position!.dx, BattleField.defenderZone.left);
      });

      test('the defender cannot reach into the attacker zone either', () {
        final state = DeploymentState(
          roster: <UnitType, int>{UnitType.infantry: 1},
          role: BattleRole.defense,
        );
        final unit = state.units.single;

        state.place(unit, BattleField.attackerZone.center);

        expect(
          BattleField.canDeploy(BattleRole.offense, unit.position!),
          isFalse,
        );
        expect(state.castle.holds(unit.position!), isTrue);
      });

      test('the default formation never puts anyone there', () {
        for (final campaign in <int>[1, 2, 3]) {
          currentCampaign = campaign;
          final attackers = DeploymentState(
            roster: <UnitType, int>{
              UnitType.infantry: 4,
              UnitType.archer: 3,
              UnitType.cavalry: 2,
              UnitType.onager: 2,
              UnitType.ladder: 2,
            },
            role: BattleRole.offense,
          );
          final defenders = DeploymentState(
            roster: placeholderEnemyRoster,
            role: BattleRole.defense,
          );

          for (final state in <DeploymentState>[attackers, defenders]) {
            expect(state.deployed, isNotEmpty);
            for (final unit in state.deployed) {
              final at =
                  unit.position ?? state.unitById(unit.carrierId!)!.position!;
              expect(
                BattleField.isNeutral(at, castle: state.castle),
                isFalse,
                reason: 'campaign $campaign: ${unit.type.displayName} at $at',
              );
              expect(state.canDeployAt(at), isTrue);
            }
          }
        }
      });
    });
  });
}
