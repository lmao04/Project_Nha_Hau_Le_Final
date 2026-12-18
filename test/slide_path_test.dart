import 'dart:math';

import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/earn_gold_game.dart';
import 'package:nha_hau_le/game/gold_target.dart';
import 'package:nha_hau_le/game/slide_path.dart';

double walkedLength(SlidePath path) {
  var total = 0.0;
  for (var i = 1; i < path.points.length; i++) {
    total += path.points[i].distanceTo(path.points[i - 1]);
  }
  return total;
}

double angleGapDegrees(double a, double b) {
  var gap = (a - b) % (2 * pi);
  if (gap > pi) {
    gap -= 2 * pi;
  }
  return gap.abs() * 180 / pi;
}

List<SlidePath> allSixteenPaths({bool bendClockwise = true}) => <SlidePath>[
  for (final direction in SlideDirection.values)
    for (final shape in SlideShape.values)
      SlidePath(
        direction: direction,
        shape: shape,
        bendClockwise: bendClockwise,
      ),
];

void main() {
  group('SlidePath shape', () {
    test('there are exactly 16: 8 directions, straight or curved', () {
      expect(SlideDirection.values, hasLength(8));
      expect(SlideShape.values, hasLength(2));
      expect(allSixteenPaths(), hasLength(16));
    });

    test('every path is 315 long, which is 1.5x Stage 2s 210 bar', () {
      const oldBarLength = 210.0;
      expect(SlidePath.length, closeTo(oldBarLength * 1.5, 0.001));

      for (final path in allSixteenPaths()) {
        expect(
          walkedLength(path),
          closeTo(SlidePath.length, 0.5),
          reason: '${path.label} should be the same length as the rest',
        );
      }
    });

    test('a curved path is the same length as a straight one', () {
      final straight = SlidePath(
        direction: SlideDirection.east,
        shape: SlideShape.straight,
      );
      final curved = SlidePath(
        direction: SlideDirection.east,
        shape: SlideShape.curved,
      );

      expect(walkedLength(curved), closeTo(walkedLength(straight), 0.5));
    });
  });

  group('SlidePath direction', () {
    test('a straight path ends exactly where its direction points', () {
      for (final direction in SlideDirection.values) {
        final path = SlidePath(
          direction: direction,
          shape: SlideShape.straight,
        );
        final expected =
            Vector2(cos(direction.angle), sin(direction.angle)) *
            SlidePath.length;

        expect(
          path.points.last.distanceTo(expected),
          lessThan(0.5),
          reason: '${direction.label} should run dead straight',
        );
        expect(
          angleGapDegrees(path.endAngle, direction.angle),
          lessThan(0.001),
        );
      }
    });

    test('a curved path finishes 45 degrees round, on a neighbour', () {
      for (final direction in SlideDirection.values) {
        for (final clockwise in <bool>[true, false]) {
          final path = SlidePath(
            direction: direction,
            shape: SlideShape.curved,
            bendClockwise: clockwise,
          );

          expect(
            angleGapDegrees(path.endAngle, direction.angle),
            closeTo(45, 0.001),
            reason: '${path.label} should turn one step, no more',
          );
          expect(
            angleGapDegrees(path.endAngle, path.neighbour.angle),
            lessThan(0.001),
            reason: '${path.label} should end on its neighbour',
          );
        }
      }
    });

    test('a curve bends towards the neighbour on the side it was given', () {
      final clockwise = SlidePath(
        direction: SlideDirection.east,
        shape: SlideShape.curved,
        bendClockwise: true,
      );
      final anticlockwise = SlidePath(
        direction: SlideDirection.east,
        shape: SlideShape.curved,
        bendClockwise: false,
      );

      expect(clockwise.neighbour, SlideDirection.southEast);
      expect(anticlockwise.neighbour, SlideDirection.northEast);
      expect(clockwise.label, 'E curving to SE');
      expect(anticlockwise.label, 'E curving to NE');
    });

    test('the neighbour wraps round the compass', () {
      expect(
        SlidePath(
          direction: SlideDirection.northWest,
          shape: SlideShape.curved,
          bendClockwise: false,
        ).neighbour,
        SlideDirection.west,
      );
      expect(
        SlidePath(
          direction: SlideDirection.north,
          shape: SlideShape.curved,
          bendClockwise: false,
        ).neighbour,
        SlideDirection.northWest,
      );
    });
  });

  group('SlidePath checkpoints', () {
    test('there are four, spread along the path, ending at the tip', () {
      for (final path in allSixteenPaths()) {
        expect(path.checkpoints, hasLength(4));
        expect(path.checkpoints.last, path.points.last);
      }
    });

    test('a swipe 45 degrees off course misses the first checkpoint', () {
      final path = SlidePath(
        direction: SlideDirection.east,
        shape: SlideShape.straight,
      );
      final firstCheckpoint = path.checkpoints.first;
      final wrongWay =
          Vector2(cos(-pi / 4), sin(-pi / 4)) * firstCheckpoint.length;

      expect(
        wrongWay.distanceTo(firstCheckpoint),
        greaterThan(SlideTarget.tolerance),
        reason: 'a 45 degree error has to be rejected',
      );
    });

    test('a straight swipe misses the last checkpoint of a curved path', () {
      final straight = SlidePath(
        direction: SlideDirection.east,
        shape: SlideShape.straight,
      );
      final curved = SlidePath(
        direction: SlideDirection.east,
        shape: SlideShape.curved,
      );

      expect(
        straight.points.last.distanceTo(curved.checkpoints.last),
        greaterThan(SlideTarget.tolerance),
      );
    });
  });

  group('SlidePath fits the screen', () {
    test('every path fits inside the minigame play area', () {
      const areaWidth = EarnGoldGame.areaRight - EarnGoldGame.areaLeft;
      const areaHeight = EarnGoldGame.areaBottom - EarnGoldGame.areaTop;

      for (final clockwise in <bool>[true, false]) {
        for (final path in allSixteenPaths(bendClockwise: clockwise)) {
          final width = path.bounds.width + SlideTarget.padding * 2;
          final height =
              path.bounds.height +
              SlideTarget.padding * 2 +
              GoldTarget.timerBarHeight;

          expect(
            width,
            lessThanOrEqualTo(areaWidth),
            reason: '${path.label} is too wide for the play area',
          );
          expect(
            height,
            lessThanOrEqualTo(areaHeight),
            reason: '${path.label} is too tall for the play area',
          );
        }
      }
    });
  });

  group('SlidePath.random', () {
    test('turns up all 16 over many rolls', () {
      final random = Random();
      final seen = <String>{};

      for (var i = 0; i < 4000; i++) {
        final path = SlidePath.random(random);
        seen.add('${path.direction.name}-${path.shape.name}');
      }

      expect(
        seen,
        hasLength(16),
        reason: 'all eight directions, straight and curved',
      );
    });

    test('rolls both bend sides for the curved ones', () {
      final random = Random();
      final sides = <bool>{};

      for (var i = 0; i < 4000; i++) {
        final path = SlidePath.random(random);
        if (path.shape == SlideShape.curved) {
          sides.add(path.bendClockwise);
        }
      }

      expect(sides, hasLength(2));
    });
  });
}
