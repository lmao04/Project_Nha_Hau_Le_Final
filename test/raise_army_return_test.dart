import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/raise_army_screen.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/army_action_button.dart';
import 'package:nha_hau_le/widgets/army_return_button.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'raise_army_helpers.dart';
import 'test_helpers.dart';

Future<void> pressDeviceBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<GameState> pumpFromTheBase(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  final gameState = GameState()..addGold(5000);
  await tester.pumpWidget(MaterialApp(home: BaseScreen(gameState: gameState)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  await tester.tap(find.widgetWithText(GameButton, GameStrings.raiseArmy.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));

  expect(find.byType(RaiseArmyScreen), findsOneWidget);
  return gameState;
}

Future<GameState> pumpOverAPlainScreen(WidgetTester tester) async {
  await useLandscapeScreen(tester);
  final gameState = GameState()..addGold(5000);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(
                context,
              ).push(RaiseArmyScreen.route(gameState: gameState)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  expect(find.byType(RaiseArmyScreen), findsOneWidget);
  return gameState;
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentLanguage = GameLanguage.vietnamese;
  });

  tearDown(() => currentLanguage = GameLanguage.vietnamese);

  group('the three buttons in one row', () {
    testWidgets('Reset, Return and Purchase, in that order, left to right', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      final reset = tester.getCenter(find.text(GameStrings.reset.text)).dx;
      final back = tester.getCenter(find.byType(ArmyReturnButton)).dx;
      final purchase = tester
          .getCenter(find.text(GameStrings.purchase.text))
          .dx;

      expect(reset, lessThan(back));
      expect(back, lessThan(purchase));
    });

    testWidgets('they are evenly spaced', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      final buttons = <Rect>[
        tester.getRect(
          find.widgetWithText(ArmyActionButton, GameStrings.reset.text),
        ),
        tester.getRect(find.byType(ArmyReturnButton)),
        tester.getRect(
          find.widgetWithText(ArmyActionButton, GameStrings.purchase.text),
        ),
      ];

      final gaps = <double>[
        buttons[1].left - buttons[0].right,
        buttons[2].left - buttons[1].right,
      ];
      expect(gaps.first, closeTo(gaps.last, 1));
      expect(gaps.first, greaterThan(0), reason: 'they do not touch');
    });

    testWidgets('the row is centred and no wider than its share of the '
        'screen', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      final screen = tester.getSize(find.byType(RaiseArmyScreen));
      final reset = tester.getRect(
        find.widgetWithText(ArmyActionButton, GameStrings.reset.text),
      );
      final purchase = tester.getRect(
        find.widgetWithText(ArmyActionButton, GameStrings.purchase.text),
      );

      final used = purchase.right - reset.left;
      expect(
        used,
        lessThanOrEqualTo(screen.width * raiseArmyButtonRowWidthFraction),
      );
      expect((reset.left - (screen.width - purchase.right)).abs(), lessThan(2));
    });

    testWidgets('and they really are close together, not at the far corners', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      final screen = tester.getSize(find.byType(RaiseArmyScreen));
      final reset = tester.getRect(
        find.widgetWithText(ArmyActionButton, GameStrings.reset.text),
      );
      expect(reset.left, greaterThan(screen.width * 0.15));
    });
  });

  group('the Return button', () {
    testWidgets('it is an icon and no writing', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      expect(find.byType(ArmyReturnButton), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ArmyReturnButton),
          matching: find.byIcon(Icons.arrow_back),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ArmyReturnButton),
          matching: find.byType(Text),
        ),
        findsNothing,
        reason: 'no words on it',
      );
    });

    testWidgets('its red is darker and greyer than Reset\'s', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      final mine = ArmyReturnButton.returnColour;
      final reset = ArmyActionButton.resetColour;
      expect(mine.r, greaterThan(mine.g));
      expect(mine.r, greaterThan(mine.b));
      expect(
        mine.computeLuminance(),
        lessThan(reset.computeLuminance()),
        reason: 'darker',
      );
      double spread(Color c) =>
          <double>[c.r, c.g, c.b].reduce((a, b) => a > b ? a : b) -
          <double>[c.r, c.g, c.b].reduce((a, b) => a < b ? a : b);
      expect(spread(mine), lessThan(spread(reset)), reason: 'greyer');
    });

    testWidgets('tapping it goes back to the base', (tester) async {
      await pumpFromTheBase(tester);

      await tester.tap(find.byType(ArmyReturnButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RaiseArmyScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });

    testWidgets('which is exactly what the back gesture does', (tester) async {
      await pumpFromTheBase(tester);

      await pressDeviceBack(tester);

      expect(find.byType(RaiseArmyScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });

    testWidgets('and a tray full of unbought units is thrown away, as it is '
        'by the gesture', (tester) async {
      final gameState = await pumpOverAPlainScreen(tester);
      await dragIntoTray(tester, UnitType.infantry);
      expect(
        find.text(
          GameStrings.reservedCount.fill(<Object?>[priceOf(UnitType.infantry)]),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byType(ArmyReturnButton));
      await tester.pumpAndSettle();

      expect(find.byType(RaiseArmyScreen), findsNothing);
      expect(find.text('open'), findsOneWidget, reason: 'back where it came');
      expect(gameState.gold, 5000, reason: 'nothing was paid for');
      expect(gameState.totalUnits, 0);
    });
  });

  testWidgets('the row still fits a small landscape phone', (tester) async {
    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(home: RaiseArmyScreen(gameState: GameState()..addGold(900))),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ArmyActionButton), findsNWidgets(2));
    expect(find.byType(ArmyReturnButton), findsOneWidget);
  });
}
