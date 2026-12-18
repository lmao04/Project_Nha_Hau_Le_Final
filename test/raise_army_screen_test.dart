import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_facts.dart';
import 'package:nha_hau_le/screens/raise_army_screen.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/army_action_button.dart';
import 'package:nha_hau_le/widgets/owned_army_row.dart';
import 'package:nha_hau_le/widgets/unit_card.dart';
import 'package:nha_hau_le/widgets/unit_detail_dialog.dart';

import 'raise_army_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

void main() {
  group('RaiseArmyScreen layout', () {
    testWidgets('the top row has one card per unit, in order', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      final cards = tester.widgetList<UnitCard>(find.byType(UnitCard));
      expect(
        cards.map((card) => card.unit).toList(),
        UnitType.values,
        reason: 'all five units, in the order from the design',
      );
    });

    testWidgets('each card shows its name and its price from the config', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      for (final unit in UnitType.values) {
        expect(
          find.descendant(
            of: cardFor(unit),
            matching: find.text(unit.displayName),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: cardFor(unit),
            matching: find.text(
              GameStrings.goldAmount.fill(<Object?>[priceOf(unit)]),
            ),
          ),
          findsOneWidget,
          reason: '${unit.displayName} should show its config price',
        );
      }
    });

    testWidgets('the Owned Army row is there, labelled and empty', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      expect(find.byType(OwnedArmyRow), findsOneWidget);
      expect(find.text(GameStrings.ownedArmy.text), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(OwnedArmyRow),
          matching: find.byType(UnitCard),
        ),
        findsNothing,
      );
    });

    testWidgets('the Owned Army row takes cards dropped into it', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      expect(
        find.descendant(
          of: find.byType(OwnedArmyRow),
          matching: find.byType(DragTarget<UnitType>),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Reset is red on the left, Purchase is green on the right', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      final buttons = tester
          .widgetList<ArmyActionButton>(find.byType(ArmyActionButton))
          .toList();
      expect(buttons, hasLength(2));

      expect(buttons.first.label, GameStrings.reset.text);
      expect(buttons.first.colour, ArmyActionButton.resetColour);
      expect(buttons.last.label, GameStrings.purchase.text);
      expect(buttons.last.colour, ArmyActionButton.purchaseColour);

      final resetX = tester.getCenter(find.text(GameStrings.reset.text)).dx;
      final purchaseX = tester
          .getCenter(find.text(GameStrings.purchase.text))
          .dx;
      expect(resetX, lessThan(purchaseX));
    });

    testWidgets('the layout fits a small landscape phone without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1600, 720);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final gameState = GameState();
      gameState.addGold(1000);

      await tester.pumpWidget(
        MaterialApp(home: RaiseArmyScreen(gameState: gameState)),
      );
      await tester.pumpAndSettle();

      expect(find.byType(UnitCard), findsNWidgets(5));
      expect(find.text(GameStrings.ownedArmy.text), findsOneWidget);
      expect(find.byType(ArmyActionButton), findsNWidgets(2));
    });

    testWidgets('the screen shows the gold the player has', (tester) async {
      await pumpRaiseArmy(tester, gold: 1700);

      expect(
        find.text(GameStrings.goldOwned.fill(<Object?>[1700])),
        findsOneWidget,
      );
    });
  });

  group('RaiseArmyScreen card popup', () {
    testWidgets('tapping a card shows its title, price and bullets', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      for (final unit in UnitType.values) {
        await tester.tap(cardFor(unit));
        await tester.pumpAndSettle();

        final dialog = find.byType(UnitDetailDialog);
        expect(dialog, findsOneWidget);
        expect(
          find.descendant(of: dialog, matching: find.text(unit.displayName)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: dialog,
            matching: find.text(
              GameStrings.goldAmount.fill(<Object?>[priceOf(unit)]),
            ),
          ),
          findsOneWidget,
        );
        for (final bullet in bulletPointsFor(unit)) {
          expect(
            find.descendant(of: dialog, matching: find.text('• $bullet')),
            findsOneWidget,
            reason: '${unit.displayName} should list "$bullet"',
          );
        }

        Navigator.of(tester.element(dialog)).pop();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('the popup is 60% opaque with 90% opaque writing', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      await tester.tap(cardFor(UnitType.infantry));
      await tester.pumpAndSettle();

      final dialog = tester.widget<Dialog>(
        find.descendant(
          of: find.byType(UnitDetailDialog),
          matching: find.byType(Dialog),
        ),
      );
      expect(dialog.backgroundColor!.a, closeTo(0.6, 0.01));

      final title = tester.widget<Text>(
        find.descendant(
          of: find.byType(UnitDetailDialog),
          matching: find.text(UnitType.infantry.displayName),
        ),
      );
      expect(title.style!.color!.a, closeTo(0.9, 0.01));
    });

    testWidgets('a card the player cannot afford still opens its popup', (
      tester,
    ) async {
      await pumpRaiseArmy(tester);

      await tester.tap(cardFor(UnitType.onager));
      await tester.pumpAndSettle();

      expect(find.byType(UnitDetailDialog), findsOneWidget);
      expect(
        find.text(GameStrings.goldAmount.fill(<Object?>[2000])),
        findsWidgets,
      );
    });
  });

  group('RaiseArmyScreen affordability', () {
    testWidgets('with no gold every card is struck through', (tester) async {
      await pumpRaiseArmy(tester);

      expect(find.byType(UnaffordableStrike), findsNWidgets(5));
    });

    testWidgets('with plenty of gold no card is struck through', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      expect(find.byType(UnaffordableStrike), findsNothing);
    });

    testWidgets('1000 gold strikes out only Cavalry and Onager', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 1000);

      for (final unit in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.ladder,
      ]) {
        expect(
          find.descendant(
            of: cardFor(unit),
            matching: find.byType(UnaffordableStrike),
          ),
          findsNothing,
          reason: '${unit.displayName} costs 1000 or less',
        );
      }
      for (final unit in <UnitType>[UnitType.cavalry, UnitType.onager]) {
        expect(
          find.descendant(
            of: cardFor(unit),
            matching: find.byType(UnaffordableStrike),
          ),
          findsOneWidget,
          reason: '${unit.displayName} costs more than 1000',
        );
      }
    });

    testWidgets('an unaffordable card is struck through, not greyed out', (
      tester,
    ) async {
      await pumpRaiseArmy(tester);
      final card = cardFor(UnitType.onager);

      expect(
        find.descendant(of: card, matching: find.byType(UnaffordableStrike)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card, matching: find.byType(Opacity)),
        findsNothing,
        reason: 'greying out is exactly what the design rules out',
      );
      expect(
        find.descendant(of: card, matching: find.byType(ColorFiltered)),
        findsNothing,
      );
      final name = tester.widget<Text>(
        find.descendant(
          of: card,
          matching: find.text(UnitType.onager.displayName),
        ),
      );
      expect(name.style!.color, UnitCard.nameColour);
    });

    testWidgets('earning gold clears the strikethrough', (tester) async {
      final gameState = await pumpRaiseArmy(tester);
      expect(find.byType(UnaffordableStrike), findsNWidgets(5));

      gameState.addGold(2000);
      await tester.pumpAndSettle();

      expect(find.byType(UnaffordableStrike), findsNothing);
    });
  });
}
