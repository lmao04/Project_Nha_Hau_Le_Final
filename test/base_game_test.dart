import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/base_game.dart';
import 'package:nha_hau_le/game/game_area.dart';

import 'test_helpers.dart';

void main() {
  group('BaseGame', () {
    testWidgets('builds the base out of simple shapes, with no image files', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final game = BaseGame();

      await tester.pumpWidget(GameWidget<BaseGame>(game: game));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final shapes = game.world.children;
      expect(
        shapes.whereType<RectangleComponent>(),
        isNotEmpty,
        reason: 'the walls, towers and keep are rectangles',
      );
      expect(
        shapes.whereType<CircleComponent>(),
        isNotEmpty,
        reason: 'the gold coins are circles',
      );
    });

    testWidgets('always shows the same 800 x 450 area on any screen', (
      tester,
    ) async {
      await useLandscapeScreen(tester);
      final game = BaseGame();

      await tester.pumpWidget(GameWidget<BaseGame>(game: game));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final visible = game.camera.visibleWorldRect;
      expect(visible.width, closeTo(gameWidth, 0.01));
      expect(visible.height, closeTo(gameHeight, 0.01));

      expect(game.camera.viewfinder.anchor, Anchor.topLeft);
      expect(visible.left, closeTo(0, 0.01));
      expect(visible.top, closeTo(0, 0.01));
    });

    test('paints a night sky behind the base', () {
      expect(BaseGame().backgroundColor(), const Color(0xFF1B2838));
    });
  });
}
