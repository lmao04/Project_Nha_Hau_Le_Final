import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';

void main() {
  group('the battle clock', () {
    test('campaigns 1 and 2 use 5 minutes for both sides', () {
      for (final campaign in <int>[1, 2]) {
        expect(
          battleSeconds(campaign: campaign, role: BattleRole.offense),
          300,
        );
        expect(
          battleSeconds(campaign: campaign, role: BattleRole.defense),
          300,
        );
      }
    });

    test('campaign 3 gives 8 minutes only when the player attacks', () {
      expect(battleSeconds(campaign: 3, role: BattleRole.offense), 480);
      expect(battleSeconds(campaign: 3, role: BattleRole.defense), 300);
    });

    test('an unknown campaign falls back to 5 minutes', () {
      expect(battleSeconds(campaign: 99, role: BattleRole.offense), 300);
    });

    test('it is written as m:ss', () {
      expect(formatBattleClock(300), '5:00');
      expect(formatBattleClock(480), '8:00');
      expect(formatBattleClock(65), '1:05');
      expect(formatBattleClock(9), '0:09');
      expect(formatBattleClock(0), '0:00');
    });
  });

  group('the deployment cap', () {
    test('it is 12 units a side', () {
      expect(deploymentUnitCap, 12);
    });

    test('a Ladder uses no slot, everything else does', () {
      expect(usesDeploymentSlot(UnitType.ladder), isFalse);
      for (final unit in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
        UnitType.onager,
      ]) {
        expect(usesDeploymentSlot(unit), isTrue, reason: unit.displayName);
      }
    });
  });

  group('the wall', () {
    test('it holds 4 Archers', () {
      expect(wallArcherCapacity, 4);
    });
  });

  group('the placeholder enemy', () {
    test('it fits inside the 12 unit cap', () {
      final slots = placeholderEnemyRoster.entries
          .where((entry) => usesDeploymentSlot(entry.key))
          .fold(0, (total, entry) => total + entry.value);
      expect(slots, lessThanOrEqualTo(deploymentUnitCap));
    });

    test('it brings more Archers than the wall holds, to show overflow', () {
      expect(
        placeholderEnemyRoster[UnitType.archer],
        greaterThan(wallArcherCapacity),
      );
    });
  });
}
