import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/debug_battle.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';

import 'test_helpers.dart';

Future<void> pumpScreen(WidgetTester tester, BattleState battle) async {
  await useLandscapeScreen(tester);
  await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
  await tester.pump();
  await tester.pump();
}

Future<void> wipeOutThePlayer(WidgetTester tester, BattleState battle) async {
  for (var second = 0; second < 90 && !battle.isOver; second++) {
    for (final unit in battle.units) {
      if (unit.side == battle.playerSide) {
        unit.health = 0;
      }
    }
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentLanguage = GameLanguage.vietnamese;
  });

  tearDown(() => currentLanguage = GameLanguage.vietnamese);

  group('the credit roll thanks the full name', () {
    test('both languages say Nguyễn Quốc Thái', () {
      for (final text in [
        GameStrings.creditThanks.vi,
        GameStrings.creditThanks.en,
      ]) {
        expect(text, contains('Nguyễn Quốc Thái'));
      }
    });

    test('the short name is nowhere in the strings file', () {
      for (final entry in GameStrings.byKey.entries) {
        for (final text in [entry.value.vi, entry.value.en]) {
          expect(
            text.contains('Quốc Thái') && !text.contains('Nguyễn Quốc Thái'),
            isFalse,
            reason: '${entry.key} still has the short name',
          );
        }
      }
    });
  });

  group('which line the rule shows', () {
    test('losing every unit of our own says so, in both languages', () {
      for (final language in GameLanguage.values) {
        currentLanguage = language;
        expect(
          BattleEndReason.armyDestroyed.messageFor(playerWon: false),
          GameStrings.allOurUnitsDestroyed.text,
        );
        expect(
          BattleEndReason.armyDestroyed.messageFor(playerWon: false),
          isNot(GameStrings.everyEnemyDestroyed.text),
        );
      }
    });

    test('winning by the same rule keeps the original line', () {
      for (final language in GameLanguage.values) {
        currentLanguage = language;
        expect(
          BattleEndReason.armyDestroyed.messageFor(playerWon: true),
          GameStrings.everyEnemyDestroyed.text,
        );
      }
    });

    test('the other two reasons read the same either way', () {
      expect(
        BattleEndReason.baseCaptured.messageFor(playerWon: false),
        GameStrings.theBaseWasCaptured.text,
      );
      expect(
        BattleEndReason.baseCaptured.messageFor(playerWon: true),
        GameStrings.theBaseWasCaptured.text,
      );
      expect(
        BattleEndReason.timeRanOut.messageFor(playerWon: false),
        GameStrings.timeRanOut.text,
      );
      expect(
        BattleEndReason.timeRanOut.messageFor(playerWon: true),
        GameStrings.timeRanOut.text,
      );
      expect(BattleEndReason.none.messageFor(playerWon: false), '');
    });

    test('both battle-result lines end in a full stop', () {
      for (final line in [
        GameStrings.everyEnemyDestroyed,
        GameStrings.allOurUnitsDestroyed,
        GameStrings.theBaseWasCaptured,
        GameStrings.timeRanOut,
      ]) {
        expect(line.vi, endsWith('.'));
        expect(line.en, endsWith('.'));
      }
    });
  });

  group('what the defeat panel really shows', () {
    testWidgets('the panel itself, in both languages', (tester) async {
      for (final language in GameLanguage.values) {
        currentLanguage = language;
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey<GameLanguage>(language),
            home: BattleResultPanel(
              playerWon: false,
              reason: BattleEndReason.armyDestroyed,
              onLeaveBattle: () {},
            ),
          ),
        );

        expect(
          find.text(GameStrings.allOurUnitsDestroyed.text),
          findsOneWidget,
        );
        expect(find.text(GameStrings.everyEnemyDestroyed.text), findsNothing);
      }
    });

    testWidgets('a real battle lost with units on the field', (tester) async {
      final battle = BattleState(
        units: <BattleUnit>[
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.infantry,
            side: BattleRole.offense,
            position: const Offset(100, 150),
          ),
        ],
        startingSeconds: 2,
        playerSide: BattleRole.offense,
        campaign: 1,
      );
      await pumpScreen(tester, battle);

      await tester.pump(const Duration(seconds: 2));

      expect(battle.endReason, BattleEndReason.timeRanOut);
      expect(find.text(GameStrings.timeRanOut.text), findsOneWidget);
      expect(find.text(GameStrings.allOurUnitsDestroyed.text), findsNothing);
    });

    testWidgets('a real battle lost by losing every unit', (tester) async {
      final battle = BattleState(
        units: <BattleUnit>[
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.infantry,
            side: BattleRole.offense,
            position: const Offset(100, 150),
          ),
        ],
        startingSeconds: 300,
        playerSide: BattleRole.offense,
        campaign: 1,
      );
      await pumpScreen(tester, battle);

      await wipeOutThePlayer(tester, battle);

      expect(battle.isOver, isTrue);
      expect(battle.playerWon, isFalse);
      expect(battle.endReason, BattleEndReason.armyDestroyed);
      expect(find.text(GameStrings.allOurUnitsDestroyed.text), findsOneWidget);
      expect(find.text(GameStrings.everyEnemyDestroyed.text), findsNothing);
    });

    testWidgets('the Debug Mode test battle shows it too', (tester) async {
      final battle = buildDebugBattle();
      await pumpScreen(tester, battle);

      await wipeOutThePlayer(tester, battle);

      expect(battle.endReason, BattleEndReason.armyDestroyed);
      expect(battle.playerWon, isFalse);
      expect(find.text(GameStrings.allOurUnitsDestroyed.text), findsOneWidget);
      expect(find.text(GameStrings.everyEnemyDestroyed.text), findsNothing);
    });
  });
}
