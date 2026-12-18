import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/unit_look.dart';

class _HealthBarOnly extends CustomPainter {
  const _HealthBarOnly(this.fraction);

  final double fraction;

  @override
  void paint(Canvas canvas, Size size) => UnitLook.drawHealthBar(
    canvas,
    centre: Offset(size.width / 2, size.height / 2),
    fraction: fraction,
  );

  @override
  bool shouldRepaint(_HealthBarOnly oldDelegate) =>
      oldDelegate.fraction != fraction;
}

Future<void> pumpBar(WidgetTester tester, double fraction) async {
  await tester.pumpWidget(
    Center(
      child: CustomPaint(
        size: const Size(100, 100),
        painter: _HealthBarOnly(fraction),
      ),
    ),
  );
}

Rect get wholeBar => Rect.fromLTWH(
  50 - UnitLook.healthBarWidth / 2,
  50 - UnitLook.radius - UnitLook.healthBarGap - UnitLook.healthBarHeight,
  UnitLook.healthBarWidth,
  UnitLook.healthBarHeight,
);

Rect barLeftOver(double fraction) => Rect.fromLTWH(
  wholeBar.left,
  wholeBar.top,
  UnitLook.healthBarWidth * fraction,
  UnitLook.healthBarHeight,
);

void main() {
  testWidgets('a unit at full health has no bar at all', (tester) async {
    await pumpBar(tester, 1);

    expect(find.byType(CustomPaint), paintsNothing);
  });

  testWidgets('a hurt unit gets a bar showing what is left', (tester) async {
    await pumpBar(tester, 0.5);

    expect(
      find.byType(CustomPaint),
      paints
        ..rect(rect: wholeBar, color: UnitLook.healthLostColour)
        ..rect(rect: barLeftOver(0.5), color: UnitLook.healthLeftColour),
    );
  });

  testWidgets('a nearly beaten unit gets a red bar', (tester) async {
    await pumpBar(tester, 0.2);

    expect(
      find.byType(CustomPaint),
      paints
        ..rect(rect: wholeBar, color: UnitLook.healthLostColour)
        ..rect(rect: barLeftOver(0.2), color: UnitLook.healthLowColour),
    );
  });

  testWidgets('the bar turns red right at the low mark', (tester) async {
    await pumpBar(tester, UnitLook.healthLowFraction);
    expect(
      find.byType(CustomPaint),
      paints
        ..rect(color: UnitLook.healthLostColour)
        ..rect(color: UnitLook.healthLowColour),
    );

    await pumpBar(tester, UnitLook.healthLowFraction + 0.01);
    expect(
      find.byType(CustomPaint),
      paints
        ..rect(color: UnitLook.healthLostColour)
        ..rect(color: UnitLook.healthLeftColour),
    );
  });

  testWidgets('a unit on its last legs shows an empty bar', (tester) async {
    await pumpBar(tester, 0);

    expect(
      find.byType(CustomPaint),
      paints..rect(rect: wholeBar, color: UnitLook.healthLostColour),
    );
    expect(find.byType(CustomPaint), paintsExactlyCountTimes(#drawRect, 1));
  });
}
