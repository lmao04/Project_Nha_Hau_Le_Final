import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/settings/debug_pin.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/debug_pin_dialog.dart';

const String dummyPin = '1234';
const String dummySalt = 'dummysalt';
const String dummyHash =
    'e71e3f03643472e64b1fafafe3a1261519888d91968d86a8f64e43209fb52687';

Future<bool> openDialog(WidgetTester tester) async {
  var unlocked = false;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => ElevatedButton(
          onPressed: () async {
            unlocked = await DebugPinDialog.show(
              context: context,
              salt: dummySalt,
              expectedHash: dummyHash,
            );
          },
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return unlocked;
}

void main() {
  tearDown(() => currentLanguage = GameLanguage.vietnamese);

  group('the checker', () {
    test('the made-up PIN passes against its own hash', () {
      expect(
        isCorrectPin(dummyPin, salt: dummySalt, expectedHash: dummyHash),
        isTrue,
      );
    });

    test('and a wrong PIN fails against it', () {
      for (final wrong in <String>['0000', '1235', '4321', '9999']) {
        expect(
          isCorrectPin(wrong, salt: dummySalt, expectedHash: dummyHash),
          isFalse,
          reason: wrong,
        );
      }
    });

    test('anything that is not four digits is refused outright', () {
      for (final wrong in <String>['', '1', '123', '12345']) {
        expect(
          isCorrectPin(wrong, salt: dummySalt, expectedHash: dummyHash),
          isFalse,
          reason: '"$wrong"',
        );
      }
    });

    test('the salt is what makes the hash, so a different salt fails', () {
      expect(
        isCorrectPin(dummyPin, salt: 'anothersalt', expectedHash: dummyHash),
        isFalse,
      );
    });

    test('hashing is repeatable and is a SHA-256', () {
      final once = hashOfPin(dummyPin, salt: dummySalt);
      expect(once, hashOfPin(dummyPin, salt: dummySalt));
      expect(once, dummyHash);
      expect(once, hasLength(64));
      expect(once, matches(RegExp(r'^[0-9a-f]{64}$')));
    });
  });

  group("the game's own stored pair", () {
    test('it is a salt and a SHA-256, not a PIN', () {
      expect(pinSalt, isNotEmpty);
      expect(pinHash, hasLength(64));
      expect(pinHash, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(pinLength, 4);
    });

    test('and nothing that is not four digits gets past it', () {
      for (final wrong in <String>['', '1', '123', '12345', 'abcd']) {
        expect(isCorrectPin(wrong), isFalse, reason: '"$wrong"');
      }
    });
  });

  group('the popup', () {
    testWidgets('it is a plain Android dialog with one line and Cancel', (
      tester,
    ) async {
      await openDialog(tester);

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.text(GameStrings.pleaseEnterYourBirthday.text),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(TextButton, GameStrings.cancel.text),
        findsOneWidget,
      );
    });

    testWidgets(
      'the digits are shown, not hidden, and the keyboard is numeric',
      (tester) async {
        await openDialog(tester);

        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.obscureText, isFalse, reason: 'shown, not hidden');
        expect(field.keyboardType, TextInputType.number);
        expect(
          field.autofocus,
          isTrue,
          reason: 'the keyboard slides up itself',
        );
        expect(field.maxLength, pinLength);
      },
    );

    testWidgets('the made-up PIN closes it and answers true', (tester) async {
      var unlocked = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                unlocked = await DebugPinDialog.show(
                  context: context,
                  salt: dummySalt,
                  expectedHash: dummyHash,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), dummyPin);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(unlocked, isTrue);
    });

    testWidgets('a wrong PIN clears the boxes and keeps it open', (
      tester,
    ) async {
      await openDialog(tester);

      await tester.enterText(find.byType(TextField), '4321');
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget, reason: 'still open');
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, isEmpty, reason: 'the boxes were wiped');

      await tester.enterText(find.byType(TextField), dummyPin);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('Cancel closes it and answers false', (tester) async {
      var unlocked = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                unlocked = await DebugPinDialog.show(
                  context: context,
                  salt: dummySalt,
                  expectedHash: dummyHash,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(TextButton, GameStrings.cancel.text),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(unlocked, isFalse);
    });
  });
}
