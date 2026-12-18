import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/text/game_strings.dart';

Iterable<String> get everyVietnamese =>
    GameStrings.byKey.values.map((text) => text.vi);

Iterable<String> get everyEnglish =>
    GameStrings.byKey.values.map((text) => text.en);

List<String> keysHolding(String word) => GameStrings.byKey.entries
    .where((entry) => entry.value.vi.contains(word))
    .map((entry) => entry.key)
    .toList();

void main() {
  group('1. "Kiếm vàng" became "Săn vàng"', () {
    test('the base screen button', () {
      expect(GameStrings.earnGold.vi, 'Săn vàng');
      expect(
        GameStrings.earnGold.en,
        'Earn Gold',
        reason: 'English is as it was',
      );
    });

    test('the Day panel line, which names the same feature', () {
      expect(GameStrings.earnGoldLeft.vi, 'Săn vàng: còn {0}');
    });

    test('the "none left today" message', () {
      expect(GameStrings.noEarnGoldAttemptsLeft.vi, contains('săn vàng'));
    });

    test('the Debug Mode gold option, which names it too', () {
      expect(GameStrings.debugShowEarnGoldTotal.vi, contains('săn vàng'));
    });

    test('and NO string anywhere still says it', () {
      expect(keysHolding('Kiếm vàng'), isEmpty);
      expect(keysHolding('kiếm vàng'), isEmpty);
    });
  });

  group('2. the "Bệ hạ" in the gold summary is gone', () {
    test('the sentence lost the pronoun and kept its sense', () {
      expect(GameStrings.youEarnedGold.vi, 'Đã thu được {0} vàng!');
      expect(GameStrings.youEarnedGold.vi, isNot(contains('Bệ hạ')));
      expect(
        GameStrings.youEarnedGold.vi,
        contains('{0}'),
        reason: 'the amount still goes in',
      );
      expect(GameStrings.youEarnedGold.en, 'You earned {0} gold!');
    });

    test('the other "Bệ hạ" lines were deliberately left alone', () {
      expect(keysHolding('Bệ hạ').toSet(), <String>{
        'enemyIsAttacking',
        'proceedWithOffensive',
      });
    });
  });

  group('3. "Căn cứ" became "Đô thành"', () {
    test('each of the seven lines that said it', () {
      expect(GameStrings.returnToTheBase.vi, 'Trở về đô thành');
      expect(
        GameStrings.youAreHoldingTheBase.vi,
        'Ta đang giữ đô thành: {0}s trong {1}s',
      );
      expect(
        GameStrings.enemyIsHoldingTheBase.vi,
        'Địch đang giữ đô thành: {0}s trong {1}s',
      );
      expect(
        GameStrings.baseHasFallen.vi,
        'Đô thành đã thất thủ. Chiến dịch thất bại.',
      );
      expect(GameStrings.returnToBase.vi, 'Về đô thành');
      expect(GameStrings.theBaseWasCaptured.vi, 'Đô thành đã bị chiếm.');
      expect(GameStrings.returningToYourBase.vi, 'Đang trở về đô thành...');
    });

    test('and NO string anywhere still says it, in either case', () {
      expect(keysHolding('Căn cứ'), isEmpty);
      expect(keysHolding('căn cứ'), isEmpty);
    });

    test('the English "base" lines are untouched', () {
      expect(GameStrings.returnToBase.en, 'Return to base');
      expect(GameStrings.theBaseWasCaptured.en, 'The base was captured.');
    });
  });

  group('4. the credit roll says "Lập trình"', () {
    test('the developer line', () {
      expect(GameStrings.creditDeveloper.vi, 'Lập trình - Kao Hớn Tinh');
      expect(GameStrings.creditDeveloper.en, 'Developer - Kao Hớn Tinh');
    });

    test('and NO string anywhere still says "Phát triển"', () {
      expect(keysHolding('Phát triển'), isEmpty);
      expect(keysHolding('phát triển'), isEmpty);
    });

    test('the designer line beside it is unchanged', () {
      expect(GameStrings.creditDesigner.vi, 'Thiết kế - Kao Hớn Tinh');
    });
  });

  group('5. the Debug Mode options were shortened', () {
    test('the test battle, both languages', () {
      expect(GameStrings.debugStartTestBattle.vi, 'Đánh thử');
      expect(GameStrings.debugStartTestBattle.en, 'Debug battle');
    });

    test('the heal option, both languages', () {
      expect(GameStrings.debugHealAllUnits.vi, 'Hồi phục quân');
      expect(GameStrings.debugHealAllUnits.en, 'Heal units');
    });

    test('Credits is the same word in both', () {
      expect(GameStrings.debugCredits.vi, 'Credits');
      expect(GameStrings.debugCredits.en, 'Credits');
    });

    test('the old longer labels are gone', () {
      expect(keysHolding('Bắt đầu trận đánh thử'), isEmpty);
      expect(keysHolding('Hồi phục toàn bộ quân'), isEmpty);
      expect(keysHolding('Phần ghi công'), isEmpty);
      expect(everyEnglish, isNot(contains('Start a test debug battle')));
      expect(everyEnglish, isNot(contains('Fully heal all units')));
    });

    test('the Gold info option keeps its English, as asked', () {
      expect(GameStrings.debugGoldInfo.en, 'Gold info');
    });
  });

  group('6. the new Raise Army hint', () {
    test('it is in both languages', () {
      expect(GameStrings.dragFromTopToBottom.en, 'Drag from top to bottom');
      expect(GameStrings.dragFromTopToBottom.vi, 'Kéo từ trên xuống dưới');
    });

    test('it is registered, so the missing-key test covers it', () {
      expect(GameStrings.byKey['dragFromTopToBottom'], isNotNull);
    });
  });

  group('7. nothing was emptied by accident', () {
    test('every string still says something in both languages', () {
      for (final entry in GameStrings.byKey.entries) {
        expect(entry.value.vi.trim(), isNotEmpty, reason: entry.key);
        expect(entry.value.en.trim(), isNotEmpty, reason: entry.key);
      }
    });

    test('no Vietnamese string was left with an English word by mistake', () {
      expect(
        everyVietnamese.where((vi) => vi == 'Credits').length,
        1,
        reason: 'only debugCredits',
      );
    });
  });
}
