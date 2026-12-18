import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';

import '../settings/game_settings.dart';
import '../battle/battle_config.dart';
import '../battle/castle_parts.dart';
import 'field_backdrop.dart';
import 'field_camera.dart';
import 'field_ground.dart';
import 'field_touches.dart';

abstract class FieldGame extends FlameGame with ScrollDetector {
  FieldGame({required this.fieldCamera})
    : super(
        camera: CameraComponent.withFixedResolution(
          width: fieldCamera.view.width,
          height: fieldCamera.view.height,
        ),
      );

  final FieldCamera fieldCamera;

  void onFieldTapped(Offset point);

  @override
  Color backgroundColor() => FieldBackdrop.skyColour;

  CastleParts? get castlePartsToDraw => null;

  FieldTouches? get fieldTouches => null;

  BattleRole? get deploymentZonesFor => null;

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.center;

    world.add(
      FieldGround(
        fieldCamera: fieldCamera,
        onTapField: onFieldTapped,
        touches: fieldTouches,
      ),
    );
    world.add(
      FieldBackdrop(
        castleParts: castlePartsToDraw,
        deploymentZonesFor: deploymentZonesFor,
      ),
    );
    _pointCameraAtTheView();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _pointCameraAtTheView();
  }

  @override
  void onScroll(PointerScrollInfo info) {
    final up = info.scrollDelta.global.y < 0;
    final at = camera.globalToLocal(info.eventPosition.global);
    fieldCamera.zoomBy(
      up ? zoomPerWheelNotch : -zoomPerWheelNotch,
      around: Offset(at.x, at.y),
    );
  }

  void _pointCameraAtTheView() {
    camera.viewfinder.zoom = fieldCamera.zoom;
    camera.viewfinder.position = Vector2(
      fieldCamera.centre.dx,
      fieldCamera.centre.dy,
    );
  }
}
