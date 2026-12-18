import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/screens/raise_army_screen.dart';
import 'package:nha_hau_le/widgets/owned_army_row.dart';
import 'package:nha_hau_le/widgets/purchase_confirm_dialog.dart';
import 'package:nha_hau_le/widgets/unit_card.dart';
import 'package:nha_hau_le/widgets/unit_detail_dialog.dart';

import 'raise_army_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

Finder strikeOn(UnitType unit) => find.descendant(
  of: cardFor(unit),
  matching: find.byType(UnaffordableStrike),
);

void main() {
  group('dragging into Owned Army', () {
    testWidgets('a dragged card lands in the tray', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      await dragIntoTray(tester, UnitType.infantry);

      expect(
        find.descendant(
          of: find.byType(OwnedArmyRow),
          matching: find.text(
            GameStrings.unitTimesQuantity.fill(<Object?>[
              UnitType.infantry.displayName,
              1,
            ]),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('dragging the same unit again raises its quantity', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 5000);

      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.infantry);

      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.infantry.displayName,
            3,
          ]),
        ),
        findsOneWidget,
      );
    });

    testWidgets('different units get a tile each', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.ladder);

      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.infantry.displayName,
            1,
          ]),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.ladder.displayName,
            1,
          ]),
        ),
        findsOneWidget,
      );
    });

    testWidgets('dragging reserves gold but does not spend any', (
      tester,
    ) async {
      final gameState = await pumpRaiseArmy(tester, gold: 5000);

      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.onager);

      expect(gameState.gold, 5000, reason: 'nothing is paid for until Confirm');
      expect(
        find.text(GameStrings.reservedCount.fill(<Object?>[3000])),
        findsOneWidget,
      );
      expect(gameState.hasArmy, isFalse);
    });
  });

  group('reserved gold changes what can be afforded', () {
    testWidgets('a card flips to struck through part way through', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 2500);
      expect(strikeOn(UnitType.infantry), findsNothing);

      await dragIntoTray(tester, UnitType.infantry);
      expect(
        strikeOn(UnitType.infantry),
        findsNothing,
        reason: '1500 gold is still free',
      );

      await dragIntoTray(tester, UnitType.infantry);
      expect(
        strikeOn(UnitType.infantry),
        findsOneWidget,
        reason: 'only 500 gold is left, so no third Infantry',
      );
    });

    testWidgets('reserving gold strikes out the dearer units first', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 2200);
      expect(find.byType(UnaffordableStrike), findsNothing);

      await dragIntoTray(tester, UnitType.ladder);

      expect(strikeOn(UnitType.onager), findsOneWidget);
      expect(strikeOn(UnitType.cavalry), findsNothing);
      expect(strikeOn(UnitType.infantry), findsNothing);
    });

    testWidgets('a card that cannot be afforded cannot be dragged', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 1000);
      expect(strikeOn(UnitType.onager), findsOneWidget);

      await dragIntoTray(tester, UnitType.onager);

      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.onager.displayName,
            1,
          ]),
        ),
        findsNothing,
        reason: 'a struck-out card must not reach the tray',
      );
    });
  });

  group('Reset', () {
    testWidgets('it empties the tray and frees the gold again', (tester) async {
      final gameState = await pumpRaiseArmy(tester, gold: 2500);
      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.infantry);
      expect(strikeOn(UnitType.infantry), findsOneWidget);

      await tester.tap(find.text(GameStrings.reset.text));
      await tester.pumpAndSettle();

      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.infantry.displayName,
            2,
          ]),
        ),
        findsNothing,
      );
      expect(find.byType(UnaffordableStrike), findsNothing);
      expect(find.textContaining('Reserved:'), findsNothing);
      expect(gameState.gold, 2500, reason: 'no gold was ever spent');
    });
  });

  group('Purchase button', () {
    testWidgets('it is switched off while the tray is empty', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      expect(purchaseButton(tester).onPressed, isNull);

      await tester.tap(find.text(GameStrings.purchase.text));
      await tester.pumpAndSettle();
      expect(find.byType(PurchaseConfirmDialog), findsNothing);
    });

    testWidgets('it switches on once something is in the tray', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);

      await dragIntoTray(tester, UnitType.infantry);

      expect(purchaseButton(tester).onPressed, isNotNull);
    });

    testWidgets('Reset switches it off again', (tester) async {
      await pumpRaiseArmy(tester, gold: 5000);
      await dragIntoTray(tester, UnitType.infantry);

      await tester.tap(find.text(GameStrings.reset.text));
      await tester.pumpAndSettle();

      expect(purchaseButton(tester).onPressed, isNull);
    });
  });

  group('the confirmation popup', () {
    test('its panel and writing match the unit popup: 60% and 90%', () {
      expect(PurchaseConfirmDialog.panelOpacity, UnitDetailDialog.panelOpacity);
      expect(PurchaseConfirmDialog.textOpacity, UnitDetailDialog.textOpacity);
      expect(PurchaseConfirmDialog.panelOpacity, 0.6);
      expect(PurchaseConfirmDialog.textOpacity, 0.9);
    });

    testWidgets('it lists quantities on the left, with the total gold', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 6000);
      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.onager);

      await tester.tap(find.text(GameStrings.purchase.text));
      await tester.pumpAndSettle();

      final popup = find.byType(PurchaseConfirmDialog);
      expect(popup, findsOneWidget);
      expect(
        find.descendant(of: popup, matching: find.text('3')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: popup,
          matching: find.text(UnitType.infantry.displayName),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: popup, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: popup,
          matching: find.text(UnitType.onager.displayName),
        ),
        findsOneWidget,
      );
      expect(
        find.text(GameStrings.totalGold.fill(<Object?>[5000])),
        findsOneWidget,
      );
    });

    testWidgets('the quantity really is to the left of the name', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 6000);
      await dragIntoTray(tester, UnitType.cavalry);
      await tester.tap(find.text(GameStrings.purchase.text));
      await tester.pumpAndSettle();

      final popup = find.byType(PurchaseConfirmDialog);
      final quantityX = tester
          .getCenter(find.descendant(of: popup, matching: find.text('1')))
          .dx;
      final nameX = tester
          .getCenter(
            find.descendant(
              of: popup,
              matching: find.text(UnitType.cavalry.displayName),
            ),
          )
          .dx;

      expect(quantityX, lessThan(nameX));
    });

    testWidgets('the total matches the price config', (tester) async {
      await pumpRaiseArmy(tester, gold: 6000);
      await dragIntoTray(tester, UnitType.archer);
      await dragIntoTray(tester, UnitType.ladder);

      await tester.tap(find.text(GameStrings.purchase.text));
      await tester.pumpAndSettle();

      final expected = priceOf(UnitType.archer) + priceOf(UnitType.ladder);
      expect(
        find.text(GameStrings.totalGold.fill(<Object?>[expected])),
        findsOneWidget,
      );
    });
  });

  group('Cancel', () {
    testWidgets('it closes the popup and keeps the tray as it was', (
      tester,
    ) async {
      final gameState = await pumpRaiseArmy(tester, gold: 6000);
      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.infantry);
      await tester.tap(find.text(GameStrings.purchase.text));
      await tester.pumpAndSettle();

      await tester.tap(find.text(GameStrings.cancel.text));
      await tester.pumpAndSettle();

      expect(find.byType(PurchaseConfirmDialog), findsNothing);
      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.infantry.displayName,
            2,
          ]),
        ),
        findsOneWidget,
        reason: 'nothing lost',
      );
      expect(gameState.gold, 6000, reason: 'and no gold taken');
      expect(gameState.hasArmy, isFalse);
      expect(purchaseButton(tester).onPressed, isNotNull);
    });
  });

  group('Confirm', () {
    testWidgets('it pays, adds to the army, and empties the tray', (
      tester,
    ) async {
      final gameState = await pumpRaiseArmy(tester, gold: 6000);
      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.infantry);
      await dragIntoTray(tester, UnitType.onager);
      await tester.tap(find.text(GameStrings.purchase.text));
      await tester.pumpAndSettle();

      await tester.tap(find.text(GameStrings.confirm.text));
      await tester.pumpAndSettle();

      expect(gameState.gold, 6000 - (2 * 1000 + 2000));
      expect(gameState.countOf(UnitType.infantry), 2);
      expect(gameState.countOf(UnitType.onager), 1);
      expect(find.byType(PurchaseConfirmDialog), findsNothing);
      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.infantry.displayName,
            2,
          ]),
        ),
        findsNothing,
      );
      expect(find.textContaining('Reserved:'), findsNothing);
      expect(purchaseButton(tester).onPressed, isNull);
      expect(find.text(GameStrings.ownedArmy.text), findsOneWidget);
    });

    testWidgets('the gold shown on screen drops to what is left', (
      tester,
    ) async {
      await pumpRaiseArmy(tester, gold: 2000);
      await dragIntoTray(tester, UnitType.ladder);
      await tester.tap(find.text(GameStrings.purchase.text));
      await tester.pumpAndSettle();

      await tester.tap(find.text(GameStrings.confirm.text));
      await tester.pumpAndSettle();

      expect(
        find.text(GameStrings.goldOwned.fill(<Object?>[1400])),
        findsOneWidget,
      );
    });

    testWidgets('buying twice adds up in the army', (tester) async {
      final gameState = await pumpRaiseArmy(tester, gold: 5000);

      for (var round = 0; round < 2; round++) {
        await dragIntoTray(tester, UnitType.archer);
        await tester.tap(find.text(GameStrings.purchase.text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(GameStrings.confirm.text));
        await tester.pumpAndSettle();
      }

      expect(gameState.countOf(UnitType.archer), 2);
      expect(gameState.gold, 3000);
      expect(gameState.army, hasLength(1), reason: 'one group, same health');
    });
  });

  group('the tray is temporary', () {
    testWidgets('leaving without buying throws the selection away', (
      tester,
    ) async {
      final gameState = await pumpRaiseArmy(tester, gold: 5000);
      await dragIntoTray(tester, UnitType.infantry);
      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.infantry.displayName,
            1,
          ]),
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(home: RaiseArmyScreen(gameState: gameState)),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          GameStrings.unitTimesQuantity.fill(<Object?>[
            UnitType.infantry.displayName,
            1,
          ]),
        ),
        findsNothing,
      );
      expect(gameState.gold, 5000);
    });
  });
}
