import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'game_area.dart';

class BaseGame extends FlameGame {
  BaseGame()
    : super(
        camera: CameraComponent.withFixedResolution(
          width: gameWidth,
          height: gameHeight,
        ),
      );

  static const String hudOverlay = 'baseHud';

  static const Color _skyColour = Color(0xFF1B2838);
  static const Color _groundColour = Color(0xFF3E5F41);
  static const Color _wallColour = Color(0xFF6E6E73);
  static const Color _keepColour = Color(0xFF8A8A91);
  static const Color _bannerColour = Color(0xFFB33A3A);
  static const Color _poleColour = Color(0xFF41414A);
  static const Color _goldColour = Color(0xFFE0B330);

  @override
  Color backgroundColor() => _skyColour;

  @override
  Future<void> onLoad() async {
    camera.viewfinder.anchor = Anchor.topLeft;

    world.addAll([
      _block(
        x: 0,
        y: 330,
        width: gameWidth,
        height: 120,
        colour: _groundColour,
      ),

      _block(x: 140, y: 250, width: 180, height: 80, colour: _wallColour),
      _block(x: 480, y: 250, width: 180, height: 80, colour: _wallColour),

      _block(x: 110, y: 205, width: 62, height: 125, colour: _keepColour),
      _block(x: 628, y: 205, width: 62, height: 125, colour: _keepColour),

      _block(x: 330, y: 150, width: 140, height: 180, colour: _keepColour),
      _block(x: 314, y: 132, width: 172, height: 26, colour: _bannerColour),

      _block(x: 397, y: 74, width: 6, height: 58, colour: _poleColour),
      _block(x: 403, y: 78, width: 46, height: 30, colour: _bannerColour),

      _coin(x: 578, y: 382, radius: 16),
      _coin(x: 606, y: 390, radius: 12),
      _coin(x: 592, y: 362, radius: 10),
    ]);
  }

  RectangleComponent _block({
    required double x,
    required double y,
    required double width,
    required double height,
    required Color colour,
  }) {
    return RectangleComponent(
      position: Vector2(x, y),
      size: Vector2(width, height),
      paint: Paint()..color = colour,
    );
  }

  CircleComponent _coin({
    required double x,
    required double y,
    required double radius,
  }) {
    return CircleComponent(
      radius: radius,
      position: Vector2(x, y),
      anchor: Anchor.center,
      paint: Paint()..color = _goldColour,
    );
  }
}
