import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/confirm_choice_buttons.dart';
import 'package:nha_hau_le/widgets/launch_attack_dialog.dart';

final List<bool> answers = <bool>[];

void useBigPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void useSmallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 720);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> pumpPopup(
  WidgetTester tester, {
  int playerUnits = 2,
  Map<UnitType, int> enemyRoster = placeholderEnemyRoster,
}) async {
  answers.clear();
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              answers.add(
                await LaunchAttackDialog.show(
                  context: context,
                  playerUnits: playerUnits,
                  enemyRoster: enemyRoster,
                ),
              );
            },
            child: const Text('open it'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open it'));
  await tester.pumpAndSettle();
}

Rect messageBox(WidgetTester tester) => tester.getRect(find.byType(Scrollbar));

Rect buttonBox(WidgetTester tester) =>
    tester.getRect(find.byType(ConfirmChoiceButtons));

Rect popupBox(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: find.byType(ConfirmChoiceButtons),
        matching: find.byType(SizedBox),
      )
      .first,
);

const Map<UnitType, int> everyUnitType = <UnitType, int>{
  UnitType.infantry: 9,
  UnitType.archer: 9,
  UnitType.cavalry: 9,
  UnitType.ladder: 9,
  UnitType.onager: 9,
};

void main() {
  group('1. the scrollbar', () {
    testWidgets('there is one, and it never fades away', (tester) async {
      useBigPhone(tester);
      await pumpPopup(tester);

      final bar = tester.widget<Scrollbar>(find.byType(Scrollbar));

      expect(bar.thumbVisibility, isTrue, reason: 'always on show');
      expect(bar.thickness, LaunchAttackDialog.scrollbarThickness);
    });

    testWidgets('it scrolls the message, and the message alone', (
      tester,
    ) async {
      useBigPhone(tester);
      await pumpPopup(tester);

      expect(find.byType(Scrollable), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Scrollable),
          matching: find.byType(ConfirmChoiceButtons),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(Scrollable),
          matching: find.text(LaunchAttackDialog.question),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the message really does have more below the fold', (
      tester,
    ) async {
      useSmallPhone(tester);
      await pumpPopup(tester, enemyRoster: everyUnitType);

      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;

      expect(
        position.maxScrollExtent,
        greaterThan(0),
        reason: 'there is something to scroll to, which is why the bar shows',
      );
    });
  });

  group('2. the buttons sit under the message, outside it', () {
    testWidgets('on a big phone', (tester) async {
      useBigPhone(tester);
      await pumpPopup(tester);

      final message = messageBox(tester);
      final buttons = buttonBox(tester);
      final popup = popupBox(tester);

      expect(buttons.top, greaterThanOrEqualTo(message.bottom - 0.5));
      expect(
        popup.contains(buttons.center),
        isTrue,
        reason: 'still inside the panel',
      );
      expect(buttons.bottom, lessThanOrEqualTo(popup.bottom + 0.5));
    });

    testWidgets('and on the smallest landscape phone', (tester) async {
      useSmallPhone(tester);
      await pumpPopup(tester, enemyRoster: everyUnitType);

      final message = messageBox(tester);
      final buttons = buttonBox(tester);
      final popup = popupBox(tester);

      expect(buttons.top, greaterThanOrEqualTo(message.bottom - 0.5));
      expect(popup.contains(buttons.center), isTrue);
      expect(
        message.height,
        greaterThan(0),
        reason: 'the message was not squeezed to nothing',
      );
    });

    testWidgets('both buttons are on screen without scrolling anything', (
      tester,
    ) async {
      useSmallPhone(tester);
      await pumpPopup(tester, enemyRoster: everyUnitType);

      final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
      final whole = Rect.fromLTWH(0, 0, screen.width, screen.height);

      for (final icon in <IconData>[Icons.close, Icons.check]) {
        final box = tester.getRect(find.byIcon(icon));
        expect(
          whole.contains(box.center),
          isTrue,
          reason: '$icon is on screen',
        );
      }
    });
  });

  group('3. scrolling the message leaves the buttons alone', () {
    testWidgets('they do not move, and still work afterwards', (tester) async {
      useSmallPhone(tester);
      await pumpPopup(tester, enemyRoster: everyUnitType);

      final before = buttonBox(tester);

      await tester.drag(find.byType(Scrollable), const Offset(0, -400));
      await tester.pumpAndSettle();

      expect(buttonBox(tester), before, reason: 'pinned where they were');
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
        reason: 'the message really did scroll',
      );

      await tester.tap(find.byIcon(Icons.check));
      await tester.pumpAndSettle();
      expect(answers, <bool>[true]);
    });

    testWidgets('Cancel works from the top of the message', (tester) async {
      useSmallPhone(tester);
      await pumpPopup(tester, enemyRoster: everyUnitType);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      expect(answers, <bool>[false]);
      expect(find.byType(LaunchAttackDialog), findsNothing);
    });
  });

  group('4. nothing else about the popup changed', () {
    testWidgets('the wording, the roster and the total are all still there', (
      tester,
    ) async {
      useBigPhone(tester);
      await pumpPopup(tester, playerUnits: 2);

      expect(find.text(LaunchAttackDialog.lowerArmyMessage), findsOneWidget);
      expect(find.text(LaunchAttackDialog.question), findsOneWidget);
      expect(
        find.text(GameStrings.totalEnemyUnits.fill(<Object?>[12])),
        findsOneWidget,
      );
      expect(find.text(UnitType.archer.displayName), findsOneWidget);
    });

    testWidgets('it is still half the screen, centred', (tester) async {
      useBigPhone(tester);
      await pumpPopup(tester);

      final popup = popupBox(tester);

      expect(
        popup.width,
        closeTo(960 * LaunchAttackDialog.screenFraction, 0.5),
      );
      expect(
        popup.height,
        closeTo(540 * LaunchAttackDialog.screenFraction, 0.5),
      );
      expect(popup.center.dx, closeTo(960 / 2, 0.5));
      expect(popup.center.dy, closeTo(540 / 2, 0.5));
    });
  });
}
