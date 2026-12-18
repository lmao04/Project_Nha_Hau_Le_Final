import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/battle/castle_parts.dart';
import 'package:nha_hau_le/game/castle_look.dart';

const CastlePart westWall = CastlePart.wall(ring: 0, side: CastleSide.west);
const CastlePart westGate = CastlePart.gate(ring: 0, side: CastleSide.west);

CastleParts freshCastle() => CastleParts(BattleField.defenderCastle);

class _WallOnly extends CustomPainter {
  const _WallOnly(this.stage);

  final CastleDamageStage stage;

  @override
  void paint(Canvas canvas, Size size) => CastleLook.drawWall(
    canvas,
    stone: Rect.fromLTWH(0, 0, 14, 100),
    side: CastleSide.west,
    stage: stage,
  );

  @override
  bool shouldRepaint(_WallOnly oldDelegate) => oldDelegate.stage != stage;
}

class _GateOnly extends CustomPainter {
  const _GateOnly(this.stage);

  final CastleDamageStage stage;

  @override
  void paint(Canvas canvas, Size size) => CastleLook.drawGate(
    canvas,
    timber: gateRect,
    side: CastleSide.west,
    stage: stage,
  );

  @override
  bool shouldRepaint(_GateOnly oldDelegate) => oldDelegate.stage != stage;
}

const Rect gateRect = Rect.fromLTWH(0, 0, 14, 40);

Future<void> pumpWall(WidgetTester tester, CastleDamageStage stage) =>
    tester.pumpWidget(
      Center(
        child: CustomPaint(
          size: const Size(14, 100),
          painter: _WallOnly(stage),
        ),
      ),
    );

Future<void> pumpGate(WidgetTester tester, CastleDamageStage stage) =>
    tester.pumpWidget(
      Center(
        child: CustomPaint(size: const Size(14, 40), painter: _GateOnly(stage)),
      ),
    );

void main() {
  group('7a. which stage a part is in', () {
    test('the thresholds are 51-100, 6-50 and 0-5 per cent', () {
      expect(castleStageFor(1.0), CastleDamageStage.whole);
      expect(castleStageFor(0.51), CastleDamageStage.whole);
      expect(castleStageFor(0.50), CastleDamageStage.damaged);
      expect(castleStageFor(0.06), CastleDamageStage.damaged);
      expect(castleStageFor(0.05), CastleDamageStage.ruined);
      expect(castleStageFor(0.0), CastleDamageStage.ruined);
    });

    test('a wall counts its five hits into the three stages', () {
      final parts = freshCastle();

      expect(parts.stageOf(westWall), CastleDamageStage.whole);
      parts.hitWall(westWall);
      expect(parts.strengthLeftOf(westWall), 0.8);
      expect(parts.stageOf(westWall), CastleDamageStage.whole);
      parts.hitWall(westWall);
      expect(parts.strengthLeftOf(westWall), 0.6);
      expect(parts.stageOf(westWall), CastleDamageStage.whole);

      parts.hitWall(westWall);
      expect(parts.strengthLeftOf(westWall), 0.4);
      expect(parts.stageOf(westWall), CastleDamageStage.damaged);
      parts.hitWall(westWall);
      expect(parts.strengthLeftOf(westWall), closeTo(0.2, 0.0001));
      expect(parts.stageOf(westWall), CastleDamageStage.damaged);

      expect(parts.hitWall(westWall), isTrue);
      expect(parts.strengthLeftOf(westWall), 0);
      expect(parts.stageOf(westWall), CastleDamageStage.ruined);
    });

    test('a gate turns its 1100 health into the three stages', () {
      final parts = freshCastle();
      expect(parts.stageOf(westGate), CastleDamageStage.whole);

      parts.damageGate(westGate, gateHealth * 0.49);
      expect(parts.stageOf(westGate), CastleDamageStage.whole);

      parts.damageGate(westGate, gateHealth * 0.01);
      expect(parts.strengthLeftOf(westGate), closeTo(0.5, 0.0001));
      expect(parts.stageOf(westGate), CastleDamageStage.damaged);

      parts.damageGate(westGate, gateHealth * 0.45);
      expect(parts.stageOf(westGate), CastleDamageStage.ruined);
      expect(parts.isDestroyed(westGate), isFalse);
      expect(parts.isPassableFor(westGate, BattleRole.offense), isFalse);

      parts.damageGate(westGate, gateHealth);
      expect(parts.stageOf(westGate), CastleDamageStage.ruined);
      expect(parts.isDestroyed(westGate), isTrue);
    });

    test('the stage follows the damage live, with no bar on the field', () {
      final battle = BattleState(
        units: <BattleUnit>[],
        startingSeconds: 600,
        playerSide: BattleRole.offense,
      );

      expect(battle.castleParts.stageOf(westWall), CastleDamageStage.whole);
      battle.castleParts.hitWall(westWall);
      battle.castleParts.hitWall(westWall);
      battle.castleParts.hitWall(westWall);
      expect(battle.castleParts.stageOf(westWall), CastleDamageStage.damaged);
      battle.destroyCastlePart(westWall);
      expect(battle.castleParts.stageOf(westWall), CastleDamageStage.ruined);
    });
  });

  group('7b. what a wall actually paints', () {
    testWidgets('whole: nothing but stone', (tester) async {
      await pumpWall(tester, CastleDamageStage.whole);

      expect(
        find.byType(CustomPaint),
        paints..rect(color: CastleLook.stoneColour),
      );
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawRect, 1));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 0));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 0));
    });

    testWidgets('damaged: cracks, missing pieces and fire', (tester) async {
      await pumpWall(tester, CastleDamageStage.damaged);

      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawRect, 3));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 4));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 4));
      expect(
        find.byType(CustomPaint),
        paints
          ..circle(color: CastleLook.emberColour)
          ..circle(color: CastleLook.flameColour),
      );
    });

    testWidgets('ruined: the fire is out and there is a hole in it', (
      tester,
    ) async {
      await pumpWall(tester, CastleDamageStage.ruined);

      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 4));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 2));
      expect(
        find.byType(CustomPaint),
        paints..circle(color: CastleLook.charColour),
      );

      const stone = Rect.fromLTWH(0, 0, 14, 100);
      const share = CastleLook.ruinedWallGapShare;
      final gap = Rect.fromLTRB(
        stone.left,
        stone.height * (1 - share) / 2,
        stone.right,
        stone.height * (1 + share) / 2,
      );
      expect(
        find.byType(CustomPaint),
        paints
          ..rect(color: CastleLook.stoneColour)
          ..rect(color: CastleLook.crackColour)
          ..rect(color: CastleLook.crackColour)
          ..rect(rect: gap, color: CastleLook.groundColour),
      );
      expect(gap.height, greaterThan(stone.height / 2));
    });
  });

  group('7c. what a gate actually paints', () {
    testWidgets('whole: nothing but timber', (tester) async {
      await pumpGate(tester, CastleDamageStage.whole);

      expect(
        find.byType(CustomPaint),
        paints..rect(rect: gateRect, color: CastleLook.timberColour),
      );
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawRect, 1));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 0));
    });

    testWidgets('damaged: timber with cracks and fire in it', (tester) async {
      await pumpGate(tester, CastleDamageStage.damaged);

      expect(
        find.byType(CustomPaint),
        paints..rect(rect: gateRect, color: CastleLook.timberColour),
      );
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 4));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 4));
    });

    testWidgets('ruined: broken wide open, with no timber left', (
      tester,
    ) async {
      await pumpGate(tester, CastleDamageStage.ruined);

      expect(
        find.byType(CustomPaint),
        paints..rect(rect: gateRect, color: CastleLook.groundColour),
      );
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawRect, 3));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 2));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 0));
    });
  });
}
