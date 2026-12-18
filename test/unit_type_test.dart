import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_facts.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/text/game_strings.dart';

const List<UnitType> troops = <UnitType>[
  UnitType.infantry,
  UnitType.archer,
  UnitType.cavalry,
];

const List<UnitType> equipment = <UnitType>[UnitType.ladder, UnitType.onager];

void inBothLanguages(void Function(GameLanguage language) body) {
  final was = currentLanguage;
  try {
    for (final language in GameLanguage.values) {
      currentLanguage = language;
      body(language);
    }
  } finally {
    currentLanguage = was;
  }
}

void main() {
  tearDown(() => currentLanguage = GameLanguage.vietnamese);

  group('UnitType', () {
    test('the five units are named as the design asks, in English', () {
      currentLanguage = GameLanguage.english;
      expect(UnitType.values.map((unit) => unit.displayName).toList(), <String>[
        UnitType.infantry.displayName,
        UnitType.archer.displayName,
        UnitType.cavalry.displayName,
        UnitType.ladder.displayName,
        UnitType.onager.displayName,
      ]);
    });

    test('and every one of them has a Vietnamese name of its own', () {
      currentLanguage = GameLanguage.vietnamese;
      final vietnamese = UnitType.values
          .map((unit) => unit.displayName)
          .toList();
      currentLanguage = GameLanguage.english;
      final english = UnitType.values.map((unit) => unit.displayName).toList();

      for (var i = 0; i < UnitType.values.length; i++) {
        expect(vietnamese[i], isNotEmpty);
        expect(
          vietnamese[i],
          isNot(english[i]),
          reason: '${UnitType.values[i]} is not translated',
        );
      }
    });
  });

  group('the Ladder rule', () {
    test('only Infantry and Archers carry a Ladder', () {
      inBothLanguages((language) {
        expect(UnitType.infantry.ladderNote, GameStrings.canCarryALadder.text);
        expect(UnitType.archer.ladderNote, GameStrings.canCarryALadder.text);
      });
    });

    test('Cavalry cannot', () {
      inBothLanguages((language) {
        expect(
          UnitType.cavalry.ladderNote,
          GameStrings.cannotCarryALadder.text,
        );
      });
    });

    test('a Ladder and an Onager do not carry Ladders themselves', () {
      inBothLanguages((language) {
        expect(
          UnitType.ladder.ladderNote,
          GameStrings.doesNotCarryLadders.text,
        );
        expect(
          UnitType.onager.ladderNote,
          GameStrings.doesNotCarryLadders.text,
        );
      });
    });

    test('the rule itself agrees with what every card says', () {
      expect(
        UnitType.values.where((unit) => unit.canCarryLadder).toList(),
        <UnitType>[UnitType.infantry, UnitType.archer],
      );
      inBothLanguages((language) {
        for (final unit in UnitType.values) {
          expect(
            unit.ladderNote == GameStrings.canCarryALadder.text,
            unit.canCarryLadder,
            reason: '${unit.name} in ${language.code}',
          );
        }
      });
    });
  });

  group('the damage bullet', () {
    test('each troop shows the numbers from the config, in English', () {
      currentLanguage = GameLanguage.english;
      expect(
        bulletPointsFor(UnitType.infantry).first,
        'Strong vs Cavalry (1.35x damage)',
      );
      expect(
        bulletPointsFor(UnitType.archer).first,
        'Strong vs Infantry (1.5x damage)',
      );
      expect(
        bulletPointsFor(UnitType.cavalry).first,
        'Strong vs Archer (1.5x damage)',
      );
    });

    test('the bullet really is built from the config, not typed in', () {
      inBothLanguages((language) {
        for (final unit in troops) {
          final damage = damageMultipliersFor(unit)!;
          expect(
            bulletPointsFor(unit).first,
            GameStrings.strongVersus.fill(<Object?>[
              damage.against.displayName,
              formatMultiplier(damage.dealt),
            ]),
          );
        }
      });
    });

    test('a Ladder and an Onager have no damage bullet at all', () {
      currentLanguage = GameLanguage.english;
      for (final unit in equipment) {
        expect(damageMultipliersFor(unit), isNull);
        for (final bullet in bulletPointsFor(unit)) {
          expect(
            bullet.contains(RegExp(r'[0-9]')),
            isFalse,
            reason: '"$bullet" should stay a general description',
          );
          expect(bullet.toLowerCase().contains('damage'), isFalse);
        }
      }
    });

    test('multipliers print the way a player reads them', () {
      expect(formatMultiplier(1.35), '1.35');
      expect(formatMultiplier(1.5), '1.5');
      expect(formatMultiplier(0.68), '0.68');
      expect(formatMultiplier(1), '1');
    });
  });

  group('bullet points', () {
    test('troops get three bullets, equipment gets two', () {
      inBothLanguages((language) {
        for (final unit in troops) {
          expect(bulletPointsFor(unit), hasLength(3), reason: unit.name);
        }
        for (final unit in equipment) {
          expect(bulletPointsFor(unit), hasLength(2), reason: unit.name);
        }
      });
    });

    test('the order is damage, then ladder, then role', () {
      inBothLanguages((language) {
        for (final unit in troops) {
          final damage = damageMultipliersFor(unit)!;
          final bullets = bulletPointsFor(unit);
          expect(
            bullets[0],
            GameStrings.strongVersus.fill(<Object?>[
              damage.against.displayName,
              formatMultiplier(damage.dealt),
            ]),
          );
          expect(bullets[1], unit.ladderNote);
          expect(bullets[2], unit.roleNote);
        }
        for (final unit in equipment) {
          expect(bulletPointsFor(unit).first, unit.ladderNote);
          expect(bulletPointsFor(unit).last, unit.roleNote);
        }
      });
    });

    test('they really are only a few words each, in either language', () {
      inBothLanguages((language) {
        for (final unit in UnitType.values) {
          for (final bullet in bulletPointsFor(unit)) {
            expect(
              bullet.split(' '),
              hasLength(lessThanOrEqualTo(5)),
              reason: '"$bullet" is too wordy for a card bullet',
            );
            expect(bullet.length, lessThanOrEqualTo(34), reason: bullet);
          }
        }
      });
    });

    test('they are not sentences', () {
      inBothLanguages((language) {
        for (final unit in UnitType.values) {
          for (final bullet in bulletPointsFor(unit)) {
            expect(bullet.endsWith('.'), isFalse, reason: bullet);
            expect(bullet.contains(','), isFalse, reason: bullet);
          }
        }
      });
    });
  });
}
