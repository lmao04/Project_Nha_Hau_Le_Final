import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/state/game_state.dart';

void main() {
  group('GameState', () {
    test('a new campaign starts on day 1 with no gold', () {
      final state = GameState();

      expect(state.day, 1);
      expect(state.gold, 0);
    });

    test('advanceToNextDay moves the day forward by one', () {
      final state = GameState();

      state.advanceToNextDay();
      expect(state.day, 2);

      state.advanceToNextDay();
      expect(state.day, 3);
    });

    test('advanceToNextDay tells listeners something changed', () {
      final state = GameState();
      var notifications = 0;
      state.addListener(() => notifications++);

      state.advanceToNextDay();

      expect(notifications, 1);
    });

    test('advanceToNextDay on its own does not change the gold', () {
      final state = GameState();

      state.advanceToNextDay();

      expect(state.gold, 0);
    });
  });

  group('GameState Earn Gold attempts', () {
    test('a new campaign starts with 2 attempts', () {
      final state = GameState();

      expect(state.earnGoldAttemptsLeft, 2);
      expect(state.canEarnGold, isTrue);
    });

    test('using an attempt takes one away', () {
      final state = GameState();

      expect(state.useEarnGoldAttempt(), isTrue);
      expect(state.earnGoldAttemptsLeft, 1);

      expect(state.useEarnGoldAttempt(), isTrue);
      expect(state.earnGoldAttemptsLeft, 0);
      expect(state.canEarnGold, isFalse);
    });

    test('using an attempt with none left changes nothing', () {
      final state = GameState();
      state.useEarnGoldAttempt();
      state.useEarnGoldAttempt();
      var notifications = 0;
      state.addListener(() => notifications++);

      expect(state.useEarnGoldAttempt(), isFalse);
      expect(state.earnGoldAttemptsLeft, 0, reason: 'never goes negative');
      expect(notifications, 0);
    });

    test('a new day puts the attempts back to 2', () {
      final state = GameState();
      state.useEarnGoldAttempt();
      state.useEarnGoldAttempt();
      expect(state.earnGoldAttemptsLeft, 0);

      state.advanceToNextDay();

      expect(state.earnGoldAttemptsLeft, 2);
      expect(state.canEarnGold, isTrue);
    });

    test('a new day refills attempts even if only one was used', () {
      final state = GameState();
      state.useEarnGoldAttempt();

      state.advanceToNextDay();

      expect(state.earnGoldAttemptsLeft, 2);
    });

    test('using an attempt tells listeners', () {
      final state = GameState();
      var notifications = 0;
      state.addListener(() => notifications++);

      state.useEarnGoldAttempt();

      expect(notifications, 1);
    });
  });

  group('GameState gold', () {
    test('addGold adds to the total and tells listeners', () {
      final state = GameState();
      var notifications = 0;
      state.addListener(() => notifications++);

      state.addGold(1700);

      expect(state.gold, 1700);
      expect(notifications, 1);
    });

    test('gold from several attempts adds up', () {
      final state = GameState();

      state.addGold(1700);
      state.addGold(2200);

      expect(state.gold, 3900);
    });

    test('adding nothing changes nothing', () {
      final state = GameState();
      var notifications = 0;
      state.addListener(() => notifications++);

      state.addGold(0);

      expect(state.gold, 0);
      expect(notifications, 0);
    });

    test('gold survives a new day', () {
      final state = GameState();
      state.addGold(1900);

      state.advanceToNextDay();

      expect(state.gold, 1900);
    });
  });
}
