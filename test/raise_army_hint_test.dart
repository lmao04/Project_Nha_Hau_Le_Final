import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/owned_army_row.dart';

import 'raise_army_helpers.dart';

Text textWidget(WidgetTester tester, String words) =>
    tester.widget<Text>(find.text(words));

double brightnessOf(Color colour) => colour.computeLuminance();

double colourfulnessOf(Color colour) {
  final channels = <double>[colour.r, colour.g, colour.b];
  return channels.reduce((a, b) => a > b ? a : b) -
      channels.reduce((a, b) => a < b ? a : b);
}

void main() {
  group('1. it is there, in both languages', () {
    testWidgets('in English', (tester) async {
      currentLanguage = GameLanguage.english;
      await pumpRaiseArmy(tester);

      expect(find.text('Owned Army:'), findsOneWidget);
      expect(find.text('Drag from top to bottom'), findsOneWidget);
    });

    testWidgets('in Vietnamese', (tester) async {
      currentLanguage = GameLanguage.vietnamese;
      await pumpRaiseArmy(tester);

      expect(find.text('Quân đội hiện có:'), findsOneWidget);
      expect(find.text('Kéo từ trên xuống dưới'), findsOneWidget);
    });

    testWidgets('the row knows both of them', (tester) async {
      currentLanguage = GameLanguage.vietnamese;
      await pumpRaiseArmy(tester);

      expect(OwnedArmyRow.label, GameStrings.ownedArmy.text);
      expect(OwnedArmyRow.hint, GameStrings.dragFromTopToBottom.text);
    });
  });

  group('2. it sits after the label, on the same line', () {
    testWidgets('to the right of it, not under it', (tester) async {
      currentLanguage = GameLanguage.english;
      await pumpRaiseArmy(tester);

      final label = tester.getRect(find.text(OwnedArmyRow.label));
      final hint = tester.getRect(find.text(OwnedArmyRow.hint));

      expect(hint.left, greaterThan(label.right), reason: 'after the label');
      expect(
        hint.center.dy,
        closeTo(label.center.dy, 4),
        reason: 'on the same line',
      );
    });

    testWidgets('and above the tray it is talking about', (tester) async {
      currentLanguage = GameLanguage.english;
      await pumpRaiseArmy(tester);

      final hint = tester.getRect(find.text(OwnedArmyRow.hint));
      final tray = tester.getRect(find.byType(DragTarget<UnitType>));

      expect(hint.bottom, lessThanOrEqualTo(tray.top + 1));
    });

    testWidgets('it fits the smallest landscape phone, in Vietnamese', (
      tester,
    ) async {
      currentLanguage = GameLanguage.vietnamese;
      tester.view.physicalSize = const Size(1600, 720);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SizedBox());
      await pumpRaiseArmy(tester);

      expect(find.text(OwnedArmyRow.hint), findsOneWidget);
    });
  });

  group('3. it is italic, and dimmer than the label', () {
    testWidgets('italic, where the label is not', (tester) async {
      currentLanguage = GameLanguage.english;
      await pumpRaiseArmy(tester);

      expect(
        textWidget(tester, OwnedArmyRow.hint).style?.fontStyle,
        FontStyle.italic,
      );
      expect(
        textWidget(tester, OwnedArmyRow.label).style?.fontStyle,
        isNot(FontStyle.italic),
      );
    });

    testWidgets('smaller than the label, and not bold', (tester) async {
      currentLanguage = GameLanguage.english;
      await pumpRaiseArmy(tester);

      final hint = textWidget(tester, OwnedArmyRow.hint).style!;
      final label = textWidget(tester, OwnedArmyRow.label).style!;

      expect(hint.fontSize, ownedArmyHintTextSize);
      expect(hint.fontSize, lessThan(label.fontSize!));
      expect(hint.fontWeight, isNot(FontWeight.bold));
    });

    testWidgets('the colour on screen is the dimmer grey', (tester) async {
      currentLanguage = GameLanguage.english;
      await pumpRaiseArmy(tester);

      expect(
        textWidget(tester, OwnedArmyRow.hint).style?.color,
        OwnedArmyRow.hintColour,
      );
      expect(
        textWidget(tester, OwnedArmyRow.label).style?.color,
        OwnedArmyRow.labelColour,
      );
    });

    test('that grey is darker AND greyer than the label cream', () {
      expect(
        brightnessOf(OwnedArmyRow.hintColour),
        lessThan(brightnessOf(OwnedArmyRow.labelColour)),
        reason: 'dimmer',
      );
      expect(
        colourfulnessOf(OwnedArmyRow.hintColour),
        lessThan(colourfulnessOf(OwnedArmyRow.labelColour)),
        reason: 'greyer',
      );
    });

    test('and it is still readable on the dark panel behind it', () {
      const background = Color(0xFF0E141B);
      final contrast =
          (brightnessOf(OwnedArmyRow.hintColour) + 0.05) /
          (brightnessOf(background) + 0.05);

      expect(
        contrast,
        greaterThan(4.5),
        reason: 'passes the usual 4.5:1 readability bar for small writing',
      );
    });
  });

  group('4. the tray itself still works', () {
    testWidgets('the label, the hint and the tray are all in one block', (
      tester,
    ) async {
      currentLanguage = GameLanguage.english;
      await pumpRaiseArmy(tester);

      expect(
        find.descendant(
          of: find.byType(OwnedArmyRow),
          matching: find.text(OwnedArmyRow.hint),
        ),
        findsOneWidget,
      );
      expect(find.byType(OwnedArmyRow), findsOneWidget);
    });
  });
}
