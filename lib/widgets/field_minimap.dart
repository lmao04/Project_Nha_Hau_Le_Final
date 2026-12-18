import 'package:flutter/material.dart';

import '../battle/battle_field.dart';
import '../game/field_camera.dart';

class MinimapDot {
  const MinimapDot({required this.at, required this.colour});

  final Offset at;

  final Color colour;
}

class FieldMinimap extends StatelessWidget {
  const FieldMinimap({required this.camera, required this.dots, super.key});

  final FieldCamera camera;

  final List<MinimapDot> dots;

  static const double width = 180;

  static const Color borderColour = Color(0xFF6E7C8C);
  static const Color groundColour = Color(0xFF2A3A30);
  static const Color attackerZoneColour = Color(0xFF3E5F41);
  static const Color castleColour = Color(0xFF8A8A91);
  static const Color lookingAtColour = Color(0xFFEDE3CC);

  static const Color playerDotColour = Color(0xFF8ED6A0);
  static const Color enemyDotColour = Color(0xFFD63A3A);

  double get height => width * camera.view.height / camera.view.width;

  Offset fieldPointOf(Offset onMinimap) {
    final across = camera.view.width / width;
    return Offset(
      camera.view.left + onMinimap.dx * across,
      camera.view.top + onMinimap.dy * across,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: camera,
      builder: (context, _) => GestureDetector(
        onTapUp: (details) =>
            camera.lookAt(fieldPointOf(details.localPosition)),
        child: Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: groundColour,
            border: Border.all(color: borderColour),
            borderRadius: BorderRadius.circular(4),
          ),
          child: CustomPaint(
            painter: _MinimapPainter(camera: camera, dots: dots),
          ),
        ),
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  _MinimapPainter({required this.camera, required this.dots});

  final FieldCamera camera;
  final List<MinimapDot> dots;

  static const double dotRadius = 1.6;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / camera.view.width;

    Offset onMap(Offset onField) => Offset(
      (onField.dx - camera.view.left) * scale,
      (onField.dy - camera.view.top) * scale,
    );
    Rect rectOnMap(Rect onField) =>
        Rect.fromPoints(onMap(onField.topLeft), onMap(onField.bottomRight));

    canvas.drawRect(
      rectOnMap(BattleField.attackerZone),
      Paint()..color = FieldMinimap.attackerZoneColour,
    );

    final stone = Paint()
      ..color = FieldMinimap.castleColour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final ring in BattleField.defenderCastle.rings) {
      canvas.drawRect(rectOnMap(ring.footprint), stone);
    }

    for (final dot in dots) {
      canvas.drawCircle(onMap(dot.at), dotRadius, Paint()..color = dot.colour);
    }

    canvas.drawRect(
      rectOnMap(camera.visible).deflate(0.5),
      Paint()
        ..color = FieldMinimap.lookingAtColour
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_MinimapPainter oldDelegate) =>
      oldDelegate.camera.visible != camera.visible || oldDelegate.dots != dots;
}
