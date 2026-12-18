import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../battle/battle_config.dart';
import '../battle/battle_field.dart';
import '../battle/castle_design.dart';
import '../battle/castle_parts.dart';
import 'castle_look.dart';

class FieldBackdrop extends PositionComponent {
  FieldBackdrop({this.castleParts, this.deploymentZonesFor})
    : super(priority: -1);

  final CastleParts? castleParts;

  final BattleRole? deploymentZonesFor;

  bool get showsZones => deploymentZonesFor != null;

  static const Color skyColour = Color(0xFF15202B);

  static const Color groundColour = Color(0xFF333F38);

  static const Color playerZoneColour = Color(0xFF2B4360);

  static const Color enemyZoneColour = Color(0xFF50302F);

  static const Color outlineColour = Color(0xFF5E7268);

  @override
  void render(Canvas canvas) {
    final map = BattleField.whole;
    final attackerZone = BattleField.attackerZone;

    canvas.drawRect(map, Paint()..color = groundColour);

    final outline = Paint()
      ..color = outlineColour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    if (showsZones) {
      canvas.drawRect(
        attackerZone,
        Paint()..color = colourOfZone(BattleRole.offense),
      );
      canvas.drawLine(
        Offset(attackerZone.right, map.top),
        Offset(attackerZone.right, map.bottom),
        outline,
      );
    }

    canvas.drawRect(map, outline);

    _renderCastle(canvas, BattleField.defenderCastle);
  }

  Color colourOfZone(BattleRole side) =>
      side == deploymentZonesFor ? playerZoneColour : enemyZoneColour;

  void _renderCastle(Canvas canvas, Castle castle) {
    canvas.drawRect(
      castle.footprint,
      Paint()
        ..color = showsZones
            ? colourOfZone(BattleRole.defense)
            : CastleLook.groundColour,
    );

    for (var ring = 0; ring < castle.rings.length; ring++) {
      _renderRing(canvas, castle.rings[ring], ring);
    }

    _renderKeep(canvas, castle.courtyard);
  }

  void _renderRing(Canvas canvas, CastleRing ring, int ringNumber) {
    for (final side in CastleSide.values) {
      CastleLook.drawWall(
        canvas,
        stone: ring.wallOn(side),
        side: side,
        stage: _stageOf(CastlePart.wall(ring: ringNumber, side: side)),
      );
    }

    for (final gate in ring.gates) {
      CastleLook.drawGate(
        canvas,
        timber: gate.rect,
        side: gate.side,
        stage: _stageOf(CastlePart.gate(ring: ringNumber, side: gate.side)),
      );
    }

    for (final stairway in ring.stairways) {
      CastleLook.drawStairway(
        canvas,
        steps: stairway.rect,
        side: stairway.side,
      );
    }
  }

  CastleDamageStage _stageOf(CastlePart part) =>
      castleParts?.stageOf(part) ?? CastleDamageStage.whole;

  void _renderKeep(Canvas canvas, Rect yard) {
    const width = 20.0;
    const halfHeight = 34.0;
    canvas.drawRect(
      Rect.fromLTRB(
        yard.right - width - 4,
        yard.center.dy - halfHeight,
        yard.right - 4,
        yard.center.dy + halfHeight,
      ),
      Paint()..color = CastleLook.stoneColour,
    );
  }
}
