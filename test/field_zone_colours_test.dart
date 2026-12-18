import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/game/battle_game.dart';
import 'package:nha_hau_le/game/castle_look.dart';
import 'package:nha_hau_le/game/deployment_game.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/field_backdrop.dart';
import 'package:nha_hau_le/game/field_camera.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

class _BackdropOnly extends CustomPainter {
  const _BackdropOnly(this.backdrop);

  final FieldBackdrop backdrop;

  @override
  void paint(Canvas canvas, Size size) => backdrop.render(canvas);

  @override
  bool shouldRepaint(_BackdropOnly oldDelegate) => true;
}

Future<void> pumpBackdrop(WidgetTester tester, {BattleRole? zonesFor}) {
  return tester.pumpWidget(
    Center(
      child: CustomPaint(
        size: const Size(1200, 400),
        painter: _BackdropOnly(FieldBackdrop(deploymentZonesFor: zonesFor)),
      ),
    ),
  );
}

FieldBackdrop backdropOfDeployment(WidgetTester tester) => tester
    .widget<GameWidget<DeploymentGame>>(find.byType(GameWidget<DeploymentGame>))
    .game!
    .world
    .children
    .whereType<FieldBackdrop>()
    .single;

FieldBackdrop backdropOfBattle(WidgetTester tester) => tester
    .widget<GameWidget<BattleGame>>(find.byType(GameWidget<BattleGame>))
    .game!
    .world
    .children
    .whereType<FieldBackdrop>()
    .single;

void expectNoneOfTheseColours(WidgetTester tester, List<Color> banned) {
  expect(
    find.byType(CustomPaint),
    paints..everything((Symbol method, List<dynamic> arguments) {
      for (final argument in arguments) {
        if (argument is Paint) {
          expect(
            banned,
            isNot(contains(argument.color)),
            reason: '$method painted with ${argument.color}',
          );
        }
      }
      return true;
    }),
  );
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('the three colours themselves', () {
    test('they are all different from one another', () {
      final colours = <Color>{
        FieldBackdrop.groundColour,
        FieldBackdrop.playerZoneColour,
        FieldBackdrop.enemyZoneColour,
      };

      expect(colours, hasLength(3), reason: 'no two zones look the same');
      expect(colours, isNot(contains(CastleLook.groundColour)));
    });

    test('the player gets the blue one, whichever side they command', () {
      final attacking = FieldBackdrop(deploymentZonesFor: BattleRole.offense);
      expect(
        attacking.colourOfZone(BattleRole.offense),
        FieldBackdrop.playerZoneColour,
      );
      expect(
        attacking.colourOfZone(BattleRole.defense),
        FieldBackdrop.enemyZoneColour,
      );

      final defending = FieldBackdrop(deploymentZonesFor: BattleRole.defense);
      expect(
        defending.colourOfZone(BattleRole.defense),
        FieldBackdrop.playerZoneColour,
      );
      expect(
        defending.colourOfZone(BattleRole.offense),
        FieldBackdrop.enemyZoneColour,
      );
    });

    test('showsZones is what the two phases differ by', () {
      expect(
        FieldBackdrop(deploymentZonesFor: BattleRole.offense).showsZones,
        isTrue,
      );
      expect(FieldBackdrop().showsZones, isFalse);
    });
  });

  group('1. all three zones are coloured while deploying', () {
    testWidgets('the ground, the player zone and the enemy zone are painted', (
      tester,
    ) async {
      await pumpBackdrop(tester, zonesFor: BattleRole.offense);

      expect(
        find.byType(CustomPaint),
        paints
          ..rect(rect: BattleField.whole, color: FieldBackdrop.groundColour)
          ..rect(
            rect: BattleField.zoneFor(BattleRole.offense),
            color: FieldBackdrop.playerZoneColour,
          )
          ..line(color: FieldBackdrop.outlineColour)
          ..rect(
            rect: BattleField.whole,
            color: FieldBackdrop.outlineColour,
            style: PaintingStyle.stroke,
          )
          ..rect(
            rect: BattleField.zoneFor(BattleRole.defense),
            color: FieldBackdrop.enemyZoneColour,
          ),
      );
    });

    testWidgets('the enemy zone is exactly the castle they deploy in', (
      tester,
    ) async {
      expect(
        BattleField.zoneFor(BattleRole.defense),
        BattleField.defenderCastle.footprint,
      );

      await pumpBackdrop(tester, zonesFor: BattleRole.offense);

      expectNoneOfTheseColours(tester, <Color>[CastleLook.groundColour]);
    });

    testWidgets('the line marking where the player zone ends is drawn', (
      tester,
    ) async {
      await pumpBackdrop(tester, zonesFor: BattleRole.offense);

      expect(
        find.byType(CustomPaint),
        paints
          ..rect(color: FieldBackdrop.groundColour)
          ..rect(color: FieldBackdrop.playerZoneColour)
          ..line(color: FieldBackdrop.outlineColour),
      );
    });
  });

  group('2. the colours all go the moment the battle starts', () {
    testWidgets('the whole field is one natural colour', (tester) async {
      await pumpBackdrop(tester);

      expect(
        find.byType(CustomPaint),
        paints
          ..rect(rect: BattleField.whole, color: FieldBackdrop.groundColour)
          ..rect(
            rect: BattleField.whole,
            color: FieldBackdrop.outlineColour,
            style: PaintingStyle.stroke,
          )
          ..rect(
            rect: BattleField.defenderCastle.footprint,
            color: CastleLook.groundColour,
          ),
      );
    });

    testWidgets('neither zone colour is painted anywhere at all', (
      tester,
    ) async {
      await pumpBackdrop(tester);

      expectNoneOfTheseColours(tester, <Color>[
        FieldBackdrop.playerZoneColour,
        FieldBackdrop.enemyZoneColour,
      ]);
    });

    testWidgets('the zone line goes with the colours', (tester) async {
      await pumpBackdrop(tester);

      expect(
        find.byType(CustomPaint),
        isNot(paints..line(color: FieldBackdrop.outlineColour)),
      );
      expect(
        find.byType(CustomPaint),
        paints
          ..rect(color: FieldBackdrop.groundColour)
          ..rect(
            rect: BattleField.whole,
            color: FieldBackdrop.outlineColour,
            style: PaintingStyle.stroke,
          ),
      );
    });
  });

  group('the two screens ask for the right one', () {
    testWidgets('the deployment screen colours the zones in', (tester) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 2});

      await tester.pumpWidget(
        MaterialApp(home: DeploymentScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final backdrop = backdropOfDeployment(tester);
      expect(backdrop.showsZones, isTrue);
      expect(backdrop.deploymentZonesFor, BattleRole.offense);
    });

    testWidgets('and the battle does not, from the first frame', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final gameState = GameState()..addGold(100000);
      gameState.buyUnits(<UnitType, int>{UnitType.infantry: 2});

      await tester.pumpWidget(
        MaterialApp(home: DeploymentScreen(gameState: gameState)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(backdropOfDeployment(tester).showsZones, isTrue);

      await tester.tap(find.text(GameStrings.startBattle.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(BattleScreen), findsOneWidget);
      final backdrop = backdropOfBattle(tester);
      expect(backdrop.showsZones, isFalse);
      expect(backdrop.deploymentZonesFor, isNull);
    });

    testWidgets('a deployment game built by hand follows its player side', (
      tester,
    ) async {
      final player = DeploymentState(
        roster: const <UnitType, int>{UnitType.infantry: 1},
        role: BattleRole.offense,
      );
      final enemy = DeploymentState(
        roster: const <UnitType, int>{UnitType.archer: 1},
        role: BattleRole.defense,
      );
      final game = DeploymentGame(
        player: player,
        enemy: enemy,
        fieldCamera: FieldCamera.forTheField(),
      );
      addTearDown(player.dispose);
      addTearDown(enemy.dispose);

      expect(game.deploymentZonesFor, BattleRole.offense);
    });
  });
}
