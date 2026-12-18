import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/day_transition_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/unit_detail_dialog.dart';
import 'package:nha_hau_le/widgets/view_army_dialog.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

Future<GameState> pumpBase(
  WidgetTester tester, {
  Map<UnitType, int> buy = const <UnitType, int>{},
}) async {
  await useLandscapeScreen(tester);
  final gameState = GameState()..addGold(20000);
  if (buy.isNotEmpty) {
    gameState.buyUnits(buy);
  }

  await tester.pumpWidget(MaterialApp(home: BaseScreen(gameState: gameState)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return gameState;
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
  });

  group('the View Army button', () {
    testWidgets('it is hidden while the player owns nothing', (tester) async {
      await pumpBase(tester);

      expect(find.text(GameStrings.viewArmy.text), findsNothing);
    });

    testWidgets('it appears once the player owns a unit', (tester) async {
      await pumpBase(tester, buy: <UnitType, int>{UnitType.infantry: 1});

      expect(find.text(GameStrings.viewArmy.text), findsOneWidget);
    });

    testWidgets('it appears the moment an army is bought', (tester) async {
      final gameState = await pumpBase(tester);
      expect(find.text(GameStrings.viewArmy.text), findsNothing);

      gameState.buyUnits(<UnitType, int>{UnitType.ladder: 1});
      await tester.pump();

      expect(find.text(GameStrings.viewArmy.text), findsOneWidget);
    });

    testWidgets('it sits above the four action buttons', (tester) async {
      await pumpBase(tester, buy: <UnitType, int>{UnitType.infantry: 1});

      final viewArmyY = tester
          .getCenter(find.text(GameStrings.viewArmy.text))
          .dy;
      final raiseArmyY = tester
          .getCenter(find.text(GameStrings.raiseArmy.text))
          .dy;

      expect(viewArmyY, lessThan(raiseArmyY));
    });
  });

  group('the View Army tray', () {
    test('its panel and writing match the unit popup: 60% and 90%', () {
      expect(ViewArmyDialog.panelOpacity, UnitDetailDialog.panelOpacity);
      expect(ViewArmyDialog.textOpacity, UnitDetailDialog.textOpacity);
      expect(ViewArmyDialog.panelOpacity, 0.6);
      expect(ViewArmyDialog.textOpacity, 0.9);
    });

    testWidgets('it lists quantity, name and health for each group', (
      tester,
    ) async {
      await pumpBase(
        tester,
        buy: <UnitType, int>{UnitType.infantry: 3, UnitType.onager: 1},
      );

      await tester.tap(find.text(GameStrings.viewArmy.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final tray = find.byType(ViewArmyDialog);
      expect(tray, findsOneWidget);
      expect(
        find.descendant(of: tray, matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tray,
          matching: find.text(UnitType.infantry.displayName),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tray, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tray,
          matching: find.text(UnitType.onager.displayName),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tray, matching: find.text('100%')),
        findsNWidgets(2),
      );
      expect(
        find.descendant(
          of: tray,
          matching: find.byType(LinearProgressIndicator),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('the quantity is to the left of the name', (tester) async {
      await pumpBase(tester, buy: <UnitType, int>{UnitType.cavalry: 2});

      await tester.tap(find.text(GameStrings.viewArmy.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final tray = find.byType(ViewArmyDialog);
      final quantityX = tester
          .getCenter(find.descendant(of: tray, matching: find.text('2')))
          .dx;
      final nameX = tester
          .getCenter(
            find.descendant(
              of: tray,
              matching: find.text(UnitType.cavalry.displayName),
            ),
          )
          .dx;

      expect(quantityX, lessThan(nameX));
    });

    testWidgets('same unit at different health shows as separate lines', (
      tester,
    ) async {
      await useLandscapeScreen(tester);

      await tester.pumpWidget(
        const MaterialApp(
          home: ViewArmyDialog(
            army: <ArmyGroup>[
              ArmyGroup(unit: UnitType.infantry, quantity: 1),
              ArmyGroup(
                unit: UnitType.infantry,
                quantity: 1,
                healthPercent: 50,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(UnitType.infantry.displayName), findsNWidgets(2));
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('50%'), findsOneWidget);
    });

    testWidgets('a health bar matches its percentage', (tester) async {
      await useLandscapeScreen(tester);

      await tester.pumpWidget(
        const MaterialApp(
          home: ViewArmyDialog(
            army: <ArmyGroup>[
              ArmyGroup(unit: UnitType.archer, quantity: 1, healthPercent: 40),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bar = tester.widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator),
      );
      expect(bar.value, closeTo(0.4, 0.001));
    });

    testWidgets('the bar changes colour as health drops', (tester) async {
      expect(ViewArmyDialog.healthColour(100), ViewArmyDialog.healthyColour);
      expect(ViewArmyDialog.healthColour(50), ViewArmyDialog.hurtColour);
      expect(ViewArmyDialog.healthColour(10), ViewArmyDialog.criticalColour);
    });
  });

  group('the army lasts through the game', () {
    testWidgets('it survives End Turn and is still listed afterwards', (
      tester,
    ) async {
      final gameState = await pumpBase(
        tester,
        buy: <UnitType, int>{UnitType.infantry: 2},
      );

      await tester.tap(find.text(GameStrings.endTurn.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(DayTransitionScreen.visibleFor);
      await tester.pump(const Duration(milliseconds: 300));

      expect(gameState.day, 2);
      expect(gameState.countOf(UnitType.infantry), 2);
      expect(find.text(GameStrings.viewArmy.text), findsOneWidget);

      await tester.tap(find.text(GameStrings.viewArmy.text));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final tray = find.byType(ViewArmyDialog);
      expect(
        find.descendant(
          of: tray,
          matching: find.text(UnitType.infantry.displayName),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: tray, matching: find.text('2')),
        findsOneWidget,
      );
    });
  });
}
