import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/text/game_strings.dart';

String get sourceOfGameStrings =>
    File('lib/text/game_strings.dart').readAsStringSync();

const Set<String> sameInBothLanguages = <String>{
  'gameTitle',
  'unitTimesQuantity',
  'whereAndHealth',
  'earnedOfTarget',
  'debugTag',
  'debugCredits',
};

void main() {
  tearDown(() => currentLanguage = GameLanguage.vietnamese);

  group('every key has both languages', () {
    test('neither version is ever empty', () {
      expect(GameStrings.byKey, isNotEmpty);
      for (final entry in GameStrings.byKey.entries) {
        expect(
          entry.value.vi.trim(),
          isNotEmpty,
          reason: '${entry.key} has no Vietnamese',
        );
        expect(
          entry.value.en.trim(),
          isNotEmpty,
          reason: '${entry.key} has no English',
        );
      }
    });

    test('and the two are really translated, not copied', () {
      for (final entry in GameStrings.byKey.entries) {
        if (sameInBothLanguages.contains(entry.key)) {
          continue;
        }
        expect(
          entry.value.vi,
          isNot(entry.value.en),
          reason:
              '${entry.key} is the same in both languages. If that is right, '
              'add it to sameInBothLanguages and say why.',
        );
      }
    });

    test('a hole in one language is a hole in the other', () {
      final hole = RegExp(r'\{(\d+)\}');
      for (final entry in GameStrings.byKey.entries) {
        final inVietnamese = hole
            .allMatches(entry.value.vi)
            .map((m) => m.group(1))
            .toSet();
        final inEnglish = hole
            .allMatches(entry.value.en)
            .map((m) => m.group(1))
            .toSet();
        expect(
          inVietnamese,
          inEnglish,
          reason: '${entry.key} fills different holes in each language',
        );
      }
    });
  });

  group('every key is listed', () {
    test('byKey holds every GameText field in the file', () {
      final source = sourceOfGameStrings;
      final fields = RegExp(
        r'static const GameText (\w+) =',
      ).allMatches(source).map((m) => m.group(1)!).toSet();

      expect(fields, isNotEmpty, reason: 'the file was not read');
      expect(
        fields.difference(GameStrings.byKey.keys.toSet()),
        isEmpty,
        reason: 'these keys exist but are missing from GameStrings.byKey',
      );
      expect(
        GameStrings.byKey.keys.toSet().difference(fields),
        isEmpty,
        reason: 'these are in byKey but are not fields any more',
      );
    });

    test('no key is listed twice', () {
      final names = RegExp(
        r'static const GameText (\w+) =',
      ).allMatches(sourceOfGameStrings).map((m) => m.group(1)!).toList();
      expect(names.length, names.toSet().length);
    });
  });

  group('reading a string', () {
    test('Vietnamese is the default', () {
      expect(currentLanguage, GameLanguage.vietnamese);
      expect(GameStrings.launchAttack.text, GameStrings.launchAttack.vi);
    });

    test('and the language decides what .text answers', () {
      currentLanguage = GameLanguage.english;
      expect(GameStrings.launchAttack.text, GameStrings.launchAttack.en);
      currentLanguage = GameLanguage.vietnamese;
      expect(GameStrings.launchAttack.text, GameStrings.launchAttack.vi);
    });

    test('a string can be asked for in a named language', () {
      expect(GameStrings.settings.inLanguage(GameLanguage.english), 'Settings');
      expect(
        GameStrings.settings.inLanguage(GameLanguage.vietnamese),
        'Cài đặt',
      );
    });

    test('the holes are filled in order', () {
      currentLanguage = GameLanguage.english;
      expect(
        GameStrings.onTheField.fill(<Object?>[3, 12]),
        'On the field: 3 / 12',
      );
      expect(GameStrings.dayNumber.fill(<Object?>[7]), 'Day 7');
    });

    test('a language knows its own name and its saved code', () {
      expect(GameLanguage.vietnamese.ownName, 'Tiếng Việt');
      expect(GameLanguage.english.ownName, 'English');
      expect(GameLanguage.vietnamese.code, 'vi');
      expect(GameLanguage.english.code, 'en');
      expect(GameLanguage.fromCode('vi'), GameLanguage.vietnamese);
      expect(GameLanguage.fromCode('en'), GameLanguage.english);
      expect(GameLanguage.fromCode('klingon'), isNull);
    });
  });
}
