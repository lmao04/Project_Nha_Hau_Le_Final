import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/widgets/hold_to_skip.dart';

void main() {
  Future<List<int>> pumpHold(WidgetTester tester) async {
    final skips = <int>[0];
    await tester.pumpWidget(
      MaterialApp(
        home: HoldToSkip(
          onSkip: () => skips[0]++,
          child: const ColoredBox(color: Color(0xFF123456)),
        ),
      ),
    );
    return skips;
  }

  test('three seconds, and the number is shared with the credits', () {
    expect(creditSkipHold, const Duration(seconds: 3));
  });

  testWidgets('a finger held for the whole time skips', (tester) async {
    final skips = await pumpHold(tester);

    final finger = await tester.startGesture(const Offset(200, 200));
    await tester.pump(creditSkipHold + const Duration(milliseconds: 20));

    expect(skips[0], 1);
    await finger.up();
  });

  testWidgets('letting go early does not', (tester) async {
    final skips = await pumpHold(tester);

    final finger = await tester.startGesture(const Offset(200, 200));
    await tester.pump(creditSkipHold - const Duration(seconds: 1));
    await finger.up();
    await tester.pump(const Duration(seconds: 5));

    expect(skips[0], 0, reason: 'two seconds is not three');
  });

  testWidgets('a touch taken away by the system does not either', (
    tester,
  ) async {
    final skips = await pumpHold(tester);

    final finger = await tester.startGesture(const Offset(200, 200));
    await tester.pump(const Duration(seconds: 1));
    await finger.cancel();
    await tester.pump(const Duration(seconds: 5));

    expect(skips[0], 0);
  });

  testWidgets('it skips once per hold, not once a second', (tester) async {
    final skips = await pumpHold(tester);

    final finger = await tester.startGesture(const Offset(200, 200));
    await tester.pump(creditSkipHold + const Duration(seconds: 10));
    await finger.up();

    expect(skips[0], 1);
  });

  testWidgets('it shows nothing at all', (tester) async {
    await pumpHold(tester);

    expect(find.byType(Text), findsNothing);
    expect(
      tester.widget<HoldToSkip>(find.byType(HoldToSkip)).child,
      isA<ColoredBox>(),
      reason: 'nothing is drawn over the screen it wraps',
    );
  });

  testWidgets('nothing fires after the widget has gone', (tester) async {
    final skips = await pumpHold(tester);

    final finger = await tester.startGesture(const Offset(200, 200));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 10));
    await finger.up();

    expect(skips[0], 0, reason: 'the timer went with the widget');
  });
}
