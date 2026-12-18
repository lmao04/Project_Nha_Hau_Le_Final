import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/battle_unit_token.dart';
import 'package:nha_hau_le/game/battle_game.dart';
import 'package:nha_hau_le/game/field_camera.dart';
import 'package:nha_hau_le/game/field_touches.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/widgets/pause_button.dart';

import 'test_helpers.dart';

BattleUnit playerUnit(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.offense,
  position: at,
);

BattleUnit enemyUnit(UnitType type, Offset at) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: at,
);

Future<BattleState> pumpBattle(
  WidgetTester tester,
  List<BattleUnit> units,
) async {
  await useLandscapeScreen(tester);
  final battle = BattleState(
    units: units,
    startingSeconds: 300,
    playerSide: BattleRole.offense,
    campaign: campaignWithoutReactionDelay,
    random: const FixedRandom(doubleValue: 1),
  );
  await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
  await tester.pump();
  await tester.pump();
  return battle;
}

BattleGame gameOf(WidgetTester tester) => tester
    .widget<GameWidget<BattleGame>>(find.byType(GameWidget<BattleGame>))
    .game!;

FieldCamera cameraOf(WidgetTester tester) => gameOf(tester).fieldCamera;

FieldTouches touchesOf(WidgetTester tester) => gameOf(tester).touches;

Offset screenSpotOf(WidgetTester tester, Offset onField) {
  final onCanvas = gameOf(
    tester,
  ).camera.localToGlobal(Vector2(onField.dx, onField.dy));
  return Offset(onCanvas.x, onCanvas.y);
}

Future<void> dragFromTo(
  WidgetTester tester,
  Offset from,
  Offset to, {
  int pointer = 1,
  int steps = 8,
}) async {
  final gesture = await tester.startGesture(from, pointer: pointer);
  await tester.pump();
  for (var i = 1; i <= steps; i++) {
    await gesture.moveTo(from + (to - from) * (i / steps));
    await tester.pump();
  }
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 60));
}

const Offset bareGround = Offset(300, 110);

PlayerUnitToken tokenFor(WidgetTester tester, BattleUnit unit) => gameOf(tester)
    .world
    .children
    .whereType<PlayerUnitToken>()
    .firstWhere((token) => token.unit.id == unit.id);

Future<Offset> dragUnitTowards(
  WidgetTester tester,
  BattleUnit unit,
  Offset towards,
) async {
  final token = tokenFor(tester, unit);
  final from = screenSpotOf(tester, unit.position);
  final to = screenSpotOf(tester, towards);
  final gesture = await tester.startGesture(from, pointer: 1);
  await tester.pump();
  for (var i = 1; i <= 8; i++) {
    await gesture.moveTo(from + (to - from) * (i / 8));
    await tester.pump();
  }
  final letGoOver = token.dragTo;
  await gesture.up();
  await tester.pump(const Duration(milliseconds: 60));
  return letGoOver ?? unit.position;
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
  });

  group('1. a drag from a unit is a move order to where it ends', () {
    testWidgets('the unit is given the spot the finger let go of', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(700, 150)),
      ]);
      expect(foot.hasOrder, isFalse);
      final startedAt = foot.position;

      final letGoOver = await dragUnitTowards(
        tester,
        foot,
        const Offset(320, 150),
      );

      expect(foot.hasOrder, isTrue, reason: 'the drag gave it an order');
      expect(foot.orderedTo, isNotNull);
      expect((foot.orderedTo! - letGoOver).distance, lessThan(1));
      expect(letGoOver.dx, greaterThan(startedAt.dx + BattleField.unitRadius));
    });

    testWidgets('and the unit really walks there', (tester) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);

      final letGoOver = await dragUnitTowards(
        tester,
        foot,
        const Offset(320, 150),
      );
      for (var i = 0; i < 80; i++) {
        battle.tick(0.1);
      }

      expect((foot.position - letGoOver).distance, lessThan(unitSpeed * 0.2));
    });

    testWidgets('the drag also picks the unit out, so the player can see it', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);
      expect(battle.selectedUnit, isNull);

      await dragFromTo(
        tester,
        screenSpotOf(tester, foot.position),
        screenSpotOf(tester, const Offset(320, 150)),
      );

      expect(battle.selectedUnit?.id, foot.id);
    });

    testWidgets('a unit already picked stays picked, it is not let go of', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);
      battle.select(foot);
      expect(battle.selectedUnit?.id, foot.id);

      await dragFromTo(
        tester,
        screenSpotOf(tester, foot.position),
        screenSpotOf(tester, const Offset(320, 150)),
      );

      expect(battle.selectedUnit?.id, foot.id);
      expect(foot.hasOrder, isTrue);
    });

    testWidgets('an ENEMY unit cannot be dragged', (tester) async {
      final enemy = enemyUnit(UnitType.archer, const Offset(700, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        playerUnit(UnitType.infantry, const Offset(200, 150)),
        enemy,
      ]);

      await dragFromTo(
        tester,
        screenSpotOf(tester, enemy.position),
        screenSpotOf(tester, const Offset(600, 150)),
      );

      expect(enemy.hasOrder, isFalse);
      expect(battle.selectedUnit, isNull);
    });
  });

  group('2. it works while the battle is paused, like every other order', () {
    testWidgets('a paused drag gives the order, and nothing moves yet', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);
      await tester.tap(find.byType(PauseButton));
      await tester.pump();
      expect(battle.isPaused, isTrue);
      final stoodAt = foot.position;

      await dragFromTo(
        tester,
        screenSpotOf(tester, foot.position),
        screenSpotOf(tester, const Offset(320, 150)),
      );
      await tester.pump(const Duration(seconds: 2));

      expect(foot.hasOrder, isTrue, reason: 'the order was taken');
      expect(foot.position, stoodAt, reason: 'but nothing walks while paused');

      await tester.tap(find.byType(PauseButton));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        battle.tick(0.1);
      }
      expect(foot.position, isNot(stoodAt));
    });
  });

  group('3. the existing controls still win', () {
    testWidgets('a tap on a unit still only picks it, with no order', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);

      await tester.tapAt(screenSpotOf(tester, foot.position));
      await tester.pump(const Duration(milliseconds: 60));

      expect(battle.selectedUnit?.id, foot.id);
      expect(foot.hasOrder, isFalse, reason: 'a tap is not an order');

      await tester.tapAt(screenSpotOf(tester, foot.position));
      await tester.pump(const Duration(milliseconds: 60));
      expect(battle.selectedUnit, isNull);
    });

    testWidgets('a tap on the ground is still the move order it always was', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);
      battle.select(foot);

      await tester.tapAt(screenSpotOf(tester, bareGround));
      await tester.pump(const Duration(milliseconds: 60));

      expect(foot.hasOrder, isTrue);
    });

    testWidgets('a drag on bare ground still pans the view, not a unit', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);
      final camera = cameraOf(tester);
      camera.zoomTo(camera.maxZoom);
      await tester.pump();
      final lookedAt = camera.centre;

      await dragFromTo(
        tester,
        screenSpotOf(tester, bareGround),
        screenSpotOf(tester, bareGround) - const Offset(160, 0),
      );

      expect(camera.centre, isNot(lookedAt), reason: 'the view moved');
      expect(foot.hasOrder, isFalse, reason: 'and no unit was ordered');
    });

    testWidgets('a second finger drops the unit drag and the view wins', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);
      final camera = cameraOf(tester);
      camera.zoomTo(camera.maxZoom);
      await tester.pump();
      final lookedAt = camera.centre;

      final onUnit = await tester.startGesture(
        screenSpotOf(tester, foot.position),
        pointer: 1,
      );
      await tester.pump();
      final onGround = await tester.startGesture(
        screenSpotOf(tester, bareGround),
        pointer: 2,
      );
      await tester.pump();
      for (var i = 0; i < 5; i++) {
        await onUnit.moveBy(const Offset(-14, 0));
        await onGround.moveBy(const Offset(-14, 0));
        await tester.pump();
      }
      expect(touchesOf(tester).isMoreThanOne, isTrue);
      await onUnit.up();
      await onGround.up();
      await tester.pump(const Duration(milliseconds: 60));

      expect(camera.centre, isNot(lookedAt), reason: 'the view moved');
      expect(
        foot.hasOrder,
        isFalse,
        reason: 'the half-made drag order was dropped',
      );
      expect(touchesOf(tester).count, 0, reason: 'both fingers accounted for');
    });

    testWidgets('two fingers on bare ground still pinch to zoom', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);
      final camera = cameraOf(tester);
      final middle = screenSpotOf(tester, bareGround);
      final zoomBefore = camera.zoom;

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
      await first.up();
      await second.up();
      await tester.pump(const Duration(milliseconds: 60));

      expect(camera.zoom, greaterThan(zoomBefore));
      expect(foot.hasOrder, isFalse);
    });

    testWidgets('a drag too short to mean anything is left as a tap', (
      tester,
    ) async {
      final foot = playerUnit(UnitType.infantry, const Offset(200, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        foot,
        enemyUnit(UnitType.archer, const Offset(900, 150)),
      ]);

      await dragFromTo(
        tester,
        screenSpotOf(tester, foot.position),
        screenSpotOf(tester, foot.position) + const Offset(4, 0),
      );

      expect(
        foot.hasOrder,
        isFalse,
        reason: 'under the least drag distance, so no order',
      );
      expect(battle.selectedUnit?.id, foot.id);
    });
  });

  group('4. the finger tally', () {
    test('it counts fingers and forgets them again', () {
      final touches = FieldTouches();
      expect(touches.count, 0);
      expect(touches.isMoreThanOne, isFalse);

      touches.press(1);
      expect(touches.count, 1);
      expect(touches.isMoreThanOne, isFalse);

      touches.press(2);
      expect(touches.isMoreThanOne, isTrue);

      touches.lift(1);
      expect(touches.count, 1);
      expect(touches.isMoreThanOne, isFalse);

      touches.clear();
      expect(touches.count, 0);
    });

    test('pressing the same finger twice is still one finger', () {
      final touches = FieldTouches()
        ..press(7)
        ..press(7);
      expect(touches.count, 1);
    });
  });
}
