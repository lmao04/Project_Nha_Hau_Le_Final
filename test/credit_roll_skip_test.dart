import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/screens/credit_roll_screen.dart';
import 'package:nha_hau_le/screens/game_over_screen.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

Future<void> pumpTheRoll(WidgetTester tester, {Object tag = 'once'}) async {
  await useLandscapeScreen(tester);
  await tester.pumpWidget(
    MaterialApp(key: ValueKey<Object>(tag), home: const CreditRollScreen()),
  );
  await tester.pump();
  expect(find.byType(CreditRollScreen), findsOneWidget);
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentLanguage = GameLanguage.vietnamese;
  });

  tearDown(() => currentLanguage = GameLanguage.vietnamese);

  test('the hold is three seconds', () {
    expect(creditSkipHold, const Duration(seconds: 3));
    expect(CreditRollScreen.holdToSkip, creditSkipHold);
  });

  testWidgets('a three-second hold skips to the Game Over screen', (
    tester,
  ) async {
    await pumpTheRoll(tester);

    final hold = await tester.startGesture(const Offset(500, 200));
    await tester.pump(CreditRollScreen.holdToSkip);
    await hold.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(CreditRollScreen), findsNothing);
    expect(
      find.byType(GameOverScreen),
      findsOneWidget,
      reason: 'where the end of the roll goes anyway',
    );
  });

  testWidgets('and it skips long before the roll would have finished', (
    tester,
  ) async {
    expect(
      CreditRollScreen.holdToSkip,
      lessThan(CreditRollScreen.rollSeconds),
      reason: 'otherwise there is nothing to skip',
    );
    await pumpTheRoll(tester);

    final hold = await tester.startGesture(const Offset(500, 200));
    await tester.pump(CreditRollScreen.holdToSkip);
    await hold.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(GameOverScreen), findsOneWidget);
  });

  testWidgets('letting go early does not skip it', (tester) async {
    await pumpTheRoll(tester);

    final hold = await tester.startGesture(const Offset(500, 200));
    await tester.pump(const Duration(milliseconds: 2500));
    await hold.up();
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(CreditRollScreen), findsOneWidget);
    expect(find.byType(GameOverScreen), findsNothing);
  });

  testWidgets('and neither does a quick tap', (tester) async {
    await pumpTheRoll(tester);

    await tester.tap(find.byType(CreditRollScreen));
    await tester.pump(const Duration(seconds: 2));

    expect(find.byType(CreditRollScreen), findsOneWidget);
  });

  testWidgets('three short holds in a row do not add up to a skip', (
    tester,
  ) async {
    await pumpTheRoll(tester);

    for (var i = 0; i < 3; i++) {
      final hold = await tester.startGesture(const Offset(500, 200));
      await tester.pump(const Duration(milliseconds: 1500));
      await hold.up();
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      find.byType(CreditRollScreen),
      findsOneWidget,
      reason: 'each hold starts again from nothing',
    );
  });

  testWidgets('a hold anywhere on the screen counts', (tester) async {
    for (final spot in <Offset>[
      const Offset(10, 10),
      const Offset(900, 400),
      const Offset(480, 225),
    ]) {
      await pumpTheRoll(tester, tag: spot);

      final hold = await tester.startGesture(spot);
      await tester.pump(CreditRollScreen.holdToSkip);
      await hold.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(GameOverScreen), findsOneWidget, reason: '$spot');
    }
  });

  testWidgets('nothing on screen says anything about it', (tester) async {
    for (final language in GameLanguage.values) {
      currentLanguage = language;
      await pumpTheRoll(tester, tag: language);

      final texts = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byType(CreditRollScreen),
              matching: find.byType(Text),
            ),
          )
          .map((text) => text.data)
          .toList();
      expect(texts, <String?>[
        GameStrings.creditStory.text,
        GameStrings.creditDesigner.text,
        GameStrings.creditDeveloper.text,
        GameStrings.creditThanks.text,
        GameStrings.creditThanksForPlaying.text,
      ], reason: '$language');
    }
  });
}
