import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/effect_look.dart';

class _EffectOnly extends CustomPainter {
  const _EffectOnly(this.draw);

  final void Function(Canvas canvas) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas);

  @override
  bool shouldRepaint(_EffectOnly oldDelegate) => true;
}

Future<void> pumpEffect(
  WidgetTester tester,
  void Function(Canvas canvas) draw,
) => tester.pumpWidget(
  Center(
    child: CustomPaint(size: const Size(200, 200), painter: _EffectOnly(draw)),
  ),
);

const Offset from = Offset(20, 100);
const Offset to = Offset(180, 100);

void main() {
  group('the scuffle cloud', () {
    testWidgets('it is a puff of blobs with clash marks in it', (tester) async {
      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawCloud(canvas, const Offset(100, 100), 0),
      );

      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 4));
      expect(
        find.byType(CustomPaint),
        paints..circle(color: EffectLook.cloudColour),
      );
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 2));
      expect(
        find.byType(CustomPaint),
        paints..line(color: EffectLook.clashColour),
      );
    });

    testWidgets('it moves as the clock goes on', (tester) async {
      PaintPattern restingSize() => paints
        ..circle()
        ..circle()
        ..circle()
        ..circle(radius: EffectLook.cloudRadius);

      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawCloud(canvas, const Offset(100, 100), 0),
      );
      expect(find.byType(CustomPaint), restingSize());

      await pumpEffect(
        tester,
        (canvas) =>
            EffectLook.drawCloud(canvas, const Offset(100, 100), 1 / 12),
      );

      expect(find.byType(CustomPaint), isNot(restingSize()));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 4));
      expect(EffectLook.cloudPuffsPerSecond, greaterThan(0));
    });

    testWidgets('it is drawn where it is told, between the fighters', (
      tester,
    ) async {
      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawCloud(canvas, const Offset(60, 140), 0),
      );

      expect(
        find.byType(CustomPaint),
        paints
          ..circle()
          ..circle()
          ..circle()
          ..circle(x: 60, y: 140, color: EffectLook.cloudEdgeColour),
      );
    });
  });

  group('the arrows', () {
    testWidgets('two of them: a main one and a smaller one behind', (
      tester,
    ) async {
      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawArrows(canvas, from, to, 0.5),
      );

      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 2));
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawPath, 2));
      expect(
        find.byType(CustomPaint),
        paints
          ..line(color: EffectLook.arrowTrailColour)
          ..path(color: EffectLook.arrowTrailColour)
          ..line(color: EffectLook.arrowColour)
          ..path(color: EffectLook.arrowColour),
      );
      expect(EffectLook.arrowTrailScale, lessThan(1));
    });

    testWidgets('at the very start only the main one is there', (tester) async {
      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawArrows(canvas, from, to, 0),
      );

      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 1));
      expect(
        find.byType(CustomPaint),
        paints..line(color: EffectLook.arrowColour),
      );
    });

    testWidgets('they travel from the thrower towards the target', (
      tester,
    ) async {
      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawArrows(canvas, from, to, 0),
      );
      expect(
        find.byType(CustomPaint),
        paints
          ..save()
          ..translate(x: from.dx, y: from.dy),
      );

      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawArrows(canvas, from, to, 1),
      );
      expect(
        find.byType(CustomPaint),
        paints
          ..save()
          ..translate()
          ..rotate()
          ..line()
          ..path()
          ..restore()
          ..save()
          ..translate(x: to.dx, y: to.dy),
      );
    });
  });

  group("the Onager's stone", () {
    testWidgets('one grey round stone', (tester) async {
      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawStone(canvas, from, to, 0.5),
      );

      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawCircle, 2));
      expect(
        find.byType(CustomPaint),
        paints
          ..circle(
            radius: EffectLook.stoneRadius,
            color: EffectLook.stoneColour,
          )
          ..circle(color: EffectLook.stoneShadeColour),
      );
      expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawLine, 0));
    });

    testWidgets('it starts at the Onager and ends at the target', (
      tester,
    ) async {
      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawStone(canvas, from, to, 0),
      );
      expect(find.byType(CustomPaint), paints..circle(x: from.dx, y: from.dy));

      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawStone(canvas, from, to, 1),
      );
      expect(find.byType(CustomPaint), paints..circle(x: to.dx, y: to.dy));
    });

    testWidgets('it is lobbed, so it rises on the way', (tester) async {
      await pumpEffect(
        tester,
        (canvas) => EffectLook.drawStone(canvas, from, to, 0.5),
      );

      expect(
        find.byType(CustomPaint),
        paints..circle(x: 100, y: 100 - EffectLook.stoneArcHeight),
      );

      expect(
        EffectLook.stoneArcHeight,
        greaterThan(0),
        reason: 'a flat arc is not a lob',
      );
      expect(
        find.byType(CustomPaint),
        isNot(paints..circle(x: 100, y: 100)),
        reason: 'it rises off the straight line, it does not fly along it',
      );
    });
  });
}
