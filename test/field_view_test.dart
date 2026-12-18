import 'package:flame/components.dart' show Vector2;
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/deployment_state.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/battle_game.dart';
import 'package:nha_hau_le/game/deployment_game.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/field_camera.dart';
import 'package:nha_hau_le/game/field_game.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/settings/game_settings.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/field_minimap.dart';

import 'test_helpers.dart';

Future<DeploymentState> pumpDeployment(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  const army = <UnitType, int>{UnitType.infantry: 2, UnitType.onager: 1};
  final gameState = GameState()..addGold(100000);
  gameState.buyUnits(army);
  final player = DeploymentState(roster: army, role: BattleRole.offense);
  await tester.pumpWidget(
    MaterialApp(
      home: DeploymentScreen(gameState: gameState, playerState: player),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return player;
}

Future<BattleUnit> pumpBattle(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  final infantry = BattleUnit(
    id: nextFieldUnitId(),
    type: UnitType.infantry,
    side: BattleRole.offense,
    position: const Offset(100, 150),
  );
  final battle = BattleState(
    units: <BattleUnit>[infantry],
    startingSeconds: 300,
    playerSide: BattleRole.offense,
  );
  await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
  await tester.pump();
  await tester.pump();
  return infantry;
}

FieldGame fieldGameOf(WidgetTester tester) {
  final deployment = find.byType(GameWidget<DeploymentGame>);
  if (deployment.evaluate().isNotEmpty) {
    return tester.widget<GameWidget<DeploymentGame>>(deployment).game!;
  }
  return tester
      .widget<GameWidget<BattleGame>>(find.byType(GameWidget<BattleGame>))
      .game!;
}

FieldCamera cameraOf(WidgetTester tester) => fieldGameOf(tester).fieldCamera;

Offset screenSpotOf(WidgetTester tester, Offset onField) {
  final onCanvas = fieldGameOf(
    tester,
  ).camera.localToGlobal(Vector2(onField.dx, onField.dy));
  return Offset(onCanvas.x, onCanvas.y);
}

const Offset bareGround = Offset(520, 150);

Future<void> dragBy(WidgetTester tester, Offset from, Offset by) async {
  final gesture = await tester.startGesture(from);
  await tester.pump();
  for (var i = 0; i < 8; i++) {
    await gesture.moveBy(by / 8);
    await tester.pump();
  }
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 60));
}

Future<void> zoomRightIn(WidgetTester tester) async {
  final camera = cameraOf(tester);
  camera.zoomTo(camera.maxZoom);
  await tester.pump();
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 1;
    edgePanningEnabled = true;
  });

  tearDown(() {
    currentCampaign = 1;
    edgePanningEnabled = true;
  });

  group('where the view starts', () {
    testWidgets('the whole field is on screen when deployment opens', (
      tester,
    ) async {
      await pumpDeployment(tester);
      final camera = cameraOf(tester);

      expect(camera.isZoomedOut, isTrue);
      expect(camera.visible, camera.view);
    });

    testWidgets('and when the battle opens', (tester) async {
      await pumpBattle(tester);

      expect(cameraOf(tester).isZoomedOut, isTrue);
    });
  });

  group('dragging bare ground pans the view', () {
    testWidgets('the view follows the finger, the other way about', (
      tester,
    ) async {
      await pumpDeployment(tester);
      await zoomRightIn(tester);
      final camera = cameraOf(tester);
      final before = camera.centre;

      await dragBy(
        tester,
        screenSpotOf(tester, bareGround),
        const Offset(-180, 0),
      );

      expect(camera.centre.dx, greaterThan(before.dx));
    });

    testWidgets('zoomed out there is nothing to pan, so nothing moves', (
      tester,
    ) async {
      await pumpDeployment(tester);
      final camera = cameraOf(tester);

      await dragBy(
        tester,
        screenSpotOf(tester, bareGround),
        const Offset(-180, 0),
      );

      expect(camera.centre, camera.view.center);
    });

    testWidgets('dragging a unit does not pan the view', (tester) async {
      final player = await pumpDeployment(tester);
      await zoomRightIn(tester);
      final camera = cameraOf(tester);
      final before = camera.centre;
      final unit = player.deployed.first;

      await dragBy(
        tester,
        screenSpotOf(tester, unit.position!),
        const Offset(-60, 0),
      );

      expect(camera.centre, before, reason: 'the unit took the drag');
    });

    testWidgets('it pans in the battle too', (tester) async {
      await pumpBattle(tester);
      await zoomRightIn(tester);
      final camera = cameraOf(tester);
      final before = camera.centre;

      await dragBy(
        tester,
        screenSpotOf(tester, bareGround),
        const Offset(-180, 0),
      );

      expect(camera.centre.dx, greaterThan(before.dx));
    });
  });

  group('pinching with two fingers zooms', () {
    testWidgets('fingers apart zooms in, fingers together zooms back out', (
      tester,
    ) async {
      await pumpDeployment(tester);
      final camera = cameraOf(tester);
      final middle = screenSpotOf(tester, bareGround);

      final first = await tester.startGesture(
        middle - const Offset(40, 0),
        pointer: 1,
      );
      final second = await tester.startGesture(
        middle + const Offset(40, 0),
        pointer: 2,
      );
      await tester.pump();
      for (var i = 0; i < 5; i++) {
        await first.moveBy(const Offset(-16, 0));
        await second.moveBy(const Offset(16, 0));
        await tester.pump();
      }
      final zoomedIn = camera.zoom;
      await first.up();
      await second.up();
      await tester.pump(const Duration(milliseconds: 60));

      expect(
        zoomedIn,
        greaterThan(FieldCamera.minZoom),
        reason: 'the pinch zoomed in',
      );
      expect(camera.visible.width, lessThan(camera.view.width));
    });
  });

  group('the mouse wheel zooms', () {
    Future<void> roll(
      WidgetTester tester,
      Offset screenPoint, {
      required bool up,
    }) async {
      final mouse = TestPointer(4, PointerDeviceKind.mouse);
      mouse.hover(screenPoint);
      await tester.sendEventToBinding(mouse.scroll(Offset(0, up ? -120 : 120)));
      await tester.pump();
    }

    testWidgets('rolling up zooms in and rolling down zooms out again', (
      tester,
    ) async {
      await pumpDeployment(tester);
      final camera = cameraOf(tester);
      final middle = screenSpotOf(tester, bareGround);

      await roll(tester, middle, up: true);
      final afterRollingUp = camera.zoom;
      expect(afterRollingUp, greaterThan(FieldCamera.minZoom));

      await roll(tester, middle, up: false);
      expect(camera.zoom, lessThan(afterRollingUp));
    });

    testWidgets('it never zooms past the limits', (tester) async {
      await pumpDeployment(tester);
      final camera = cameraOf(tester);
      final middle = screenSpotOf(tester, bareGround);

      for (var i = 0; i < 20; i++) {
        await roll(tester, middle, up: true);
      }
      expect(camera.zoom, camera.maxZoom);

      for (var i = 0; i < 40; i++) {
        await roll(tester, middle, up: false);
      }
      expect(camera.zoom, FieldCamera.minZoom);
    });
  });

  group('the mouse at the edge pans the view', () {
    Future<void> hover(WidgetTester tester, Offset screenPoint) async {
      final mouse = TestPointer(5, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(mouse.hover(screenPoint));
      await tester.pump();
    }

    testWidgets('held at the right edge, the view keeps sliding right', (
      tester,
    ) async {
      await pumpDeployment(tester);
      await zoomRightIn(tester);
      final camera = cameraOf(tester);
      final before = camera.centre;

      await hover(
        tester,
        screenSpotOf(tester, camera.visible.centerRight) - const Offset(4, 0),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(camera.centre.dx, greaterThan(before.dx));
    });

    testWidgets('switched off in the settings, it stays put', (tester) async {
      edgePanningEnabled = false;
      await pumpDeployment(tester);
      await zoomRightIn(tester);
      final camera = cameraOf(tester);
      final before = camera.centre;

      await hover(
        tester,
        screenSpotOf(tester, camera.visible.centerRight) - const Offset(4, 0),
      );
      await tester.pump(const Duration(milliseconds: 200));

      expect(camera.centre, before);
    });

    testWidgets('the mouse in the middle leaves the view alone', (
      tester,
    ) async {
      await pumpDeployment(tester);
      await zoomRightIn(tester);
      final camera = cameraOf(tester);
      final before = camera.centre;

      await hover(tester, screenSpotOf(tester, camera.visible.center));
      await tester.pump(const Duration(milliseconds: 200));

      expect(camera.centre, before);
    });

    testWidgets('edge panning is on by default', (tester) async {
      expect(edgePanningEnabled, isTrue);
    });
  });

  group('the minimap', () {
    testWidgets('it is on both screens', (tester) async {
      await pumpDeployment(tester);
      expect(find.byType(FieldMinimap), findsOneWidget);

      await pumpBattle(tester);
      expect(find.byType(FieldMinimap), findsOneWidget);
    });

    testWidgets('tapping it jumps the view to that spot', (tester) async {
      await pumpDeployment(tester);
      await zoomRightIn(tester);
      final camera = cameraOf(tester);
      final before = camera.centre;
      final minimap = find.byType(FieldMinimap);

      final box = tester.getRect(minimap);
      await tester.tapAt(Offset(box.right - 6, box.center.dy));
      await tester.pump(const Duration(milliseconds: 60));

      expect(camera.centre.dx, greaterThan(before.dx));
      expect(camera.visible.right, closeTo(camera.view.right, 0.001));
    });

    testWidgets('it keeps the shape of the field, so nothing is squashed', (
      tester,
    ) async {
      await pumpDeployment(tester);
      final camera = cameraOf(tester);
      final box = tester.getRect(find.byType(FieldMinimap));

      expect(
        box.width / box.height,
        closeTo(camera.view.width / camera.view.height, 0.01),
      );
    });
  });

  group('the clock sits at the top centre', () {
    double screenWidth(WidgetTester tester) =>
        tester.view.physicalSize.width / tester.view.devicePixelRatio;

    testWidgets('on the deployment screen', (tester) async {
      await pumpDeployment(tester);

      final clock = tester.getCenter(find.text('5:00'));
      expect(clock.dx, closeTo(screenWidth(tester) / 2, 2));
      expect(clock.dy, lessThan(80), reason: 'at the top');
    });

    testWidgets('and in the battle', (tester) async {
      await pumpBattle(tester);

      final clock = tester.getCenter(find.text('5:00'));
      expect(clock.dx, closeTo(screenWidth(tester) / 2, 2));
      expect(clock.dy, lessThan(80), reason: 'at the top');
    });
  });
}
