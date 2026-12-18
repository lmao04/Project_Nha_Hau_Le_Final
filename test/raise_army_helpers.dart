import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/screens/raise_army_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/army_action_button.dart';
import 'package:nha_hau_le/widgets/owned_army_row.dart';
import 'package:nha_hau_le/widgets/unit_card.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

Future<GameState> pumpRaiseArmy(WidgetTester tester, {int gold = 0}) async {
  await useLandscapeScreen(tester);
  final gameState = GameState();
  if (gold > 0) {
    gameState.addGold(gold);
  }

  await tester.pumpWidget(
    MaterialApp(home: RaiseArmyScreen(gameState: gameState)),
  );
  await tester.pumpAndSettle();
  return gameState;
}

Finder cardFor(UnitType unit) => find.byWidgetPredicate(
  (widget) => widget is UnitCard && widget.unit == unit,
);

Future<void> dragIntoTray(WidgetTester tester, UnitType unit) async {
  final gesture = await tester.startGesture(tester.getCenter(cardFor(unit)));
  await tester.pump(const Duration(milliseconds: 100));
  await gesture.moveBy(const Offset(0, 40));
  await tester.pump();
  await gesture.moveTo(tester.getCenter(find.byType(OwnedArmyRow)));
  await tester.pump();
  await gesture.up();
  await tester.pumpAndSettle();
}

ArmyActionButton purchaseButton(WidgetTester tester) => tester
    .widgetList<ArmyActionButton>(find.byType(ArmyActionButton))
    .firstWhere((button) => button.label == GameStrings.purchase.text);
