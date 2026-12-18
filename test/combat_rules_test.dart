import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/army_group.dart';
import 'package:nha_hau_le/army/unit_prices.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/combat_rules.dart';

void main() {
  group('the counter multipliers', () {
    test('a unit against its own type fights evenly', () {
      for (final type in UnitType.values) {
        expect(
          damageMultiplier(type, type),
          sameTypeDamageMultiplier,
          reason: '$type against itself',
        );
      }
    });

    test('the strong side of each matchup deals its "dealt" multiplier', () {
      expect(damageMultiplier(UnitType.infantry, UnitType.cavalry), 1.35);
      expect(damageMultiplier(UnitType.cavalry, UnitType.archer), 1.5);
      expect(damageMultiplier(UnitType.archer, UnitType.infantry), 1.5);
    });

    test('the weak side deals the target\'s "taken" multiplier', () {
      expect(damageMultiplier(UnitType.cavalry, UnitType.infantry), 0.75);
      expect(damageMultiplier(UnitType.archer, UnitType.cavalry), 0.68);
      expect(damageMultiplier(UnitType.infantry, UnitType.archer), 0.75);
    });

    test('the multipliers are read from the Stage 3 table, not copied', () {
      for (final entry in unitDamageMultipliers.entries) {
        final attacker = entry.key;
        final target = entry.value.against;
        expect(
          damageMultiplier(attacker, target),
          entry.value.dealt,
          reason: '$attacker striking $target',
        );
        expect(
          damageMultiplier(target, attacker),
          entry.value.taken,
          reason: '$target striking $attacker',
        );
      }
    });

    test('an Onager and a Ladder are in nobody\'s matchup: no bonus', () {
      for (final troop in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
      ]) {
        expect(
          damageMultiplier(UnitType.onager, troop),
          sameTypeDamageMultiplier,
          reason: 'Onager striking $troop',
        );
        expect(
          damageMultiplier(troop, UnitType.onager),
          sameTypeDamageMultiplier,
          reason: '$troop striking an Onager',
        );
        expect(
          damageMultiplier(troop, UnitType.ladder),
          sameTypeDamageMultiplier,
          reason: '$troop striking a Ladder',
        );
      }
    });
  });

  group('damage per strike', () {
    test('it is the base damage times the multiplier', () {
      for (final attacker in UnitType.values) {
        for (final target in UnitType.values) {
          expect(
            damagePerHit(attacker, target),
            baseDamageOf(attacker) * damageMultiplier(attacker, target),
            reason: '$attacker striking $target',
          );
        }
      }
    });

    test('the numbers the config gives today', () {
      expect(damagePerHit(UnitType.infantry, UnitType.cavalry), 8 * 1.35);
      expect(damagePerHit(UnitType.infantry, UnitType.archer), 8 * 0.75);
      expect(damagePerHit(UnitType.infantry, UnitType.infantry), 8);
      expect(damagePerHit(UnitType.archer, UnitType.infantry), 7 * 1.5);
      expect(damagePerHit(UnitType.cavalry, UnitType.archer), 10 * 1.5);
      expect(damagePerHit(UnitType.onager, UnitType.infantry), 13);
    });

    test('Infantry hurts Cavalry more than it hurts an Archer', () {
      expect(
        damagePerHit(UnitType.infantry, UnitType.cavalry),
        greaterThan(damagePerHit(UnitType.infantry, UnitType.archer)),
      );
    });

    test('a Ladder strikes nobody', () {
      for (final target in UnitType.values) {
        expect(damagePerHit(UnitType.ladder, target), 0, reason: '$target');
      }
      expect(canAttack(UnitType.ladder), isFalse);
    });

    test('every other unit can strike', () {
      for (final type in UnitType.values) {
        if (type == UnitType.ladder) {
          continue;
        }
        expect(canAttack(type), isTrue, reason: '$type');
      }
    });
  });

  group('attack range', () {
    test('Infantry and Cavalry only reach what is next to them', () {
      for (final type in <UnitType>[UnitType.infantry, UnitType.cavalry]) {
        expect(isWithinAttackRange(type, 0), isTrue, reason: '$type');
        expect(isWithinAttackRange(type, 31), isTrue, reason: '$type');
        expect(isWithinAttackRange(type, 31.5), isFalse, reason: '$type');
        expect(isWithinAttackRange(type, 140), isFalse, reason: '$type');
      }
    });

    test('an Archer reaches out to 140', () {
      expect(isWithinAttackRange(UnitType.archer, 0), isTrue);
      expect(isWithinAttackRange(UnitType.archer, 139.9), isTrue);
      expect(isWithinAttackRange(UnitType.archer, 140), isTrue);
      expect(isWithinAttackRange(UnitType.archer, 141), isFalse);
    });

    test('an Onager cannot hit anything that gets in under its arc', () {
      expect(isWithinAttackRange(UnitType.onager, 0), isFalse);
      expect(isWithinAttackRange(UnitType.onager, 129.9), isFalse);
      expect(isWithinAttackRange(UnitType.onager, 130), isTrue);
      expect(isWithinAttackRange(UnitType.onager, 220), isTrue);
      expect(isWithinAttackRange(UnitType.onager, 220.1), isFalse);
    });

    test('a Ladder reaches nothing, not even something touching it', () {
      expect(isWithinAttackRange(UnitType.ladder, 0), isFalse);
      expect(isWithinAttackRange(UnitType.ladder, 10), isFalse);
    });

    test('every unit has a range in the config', () {
      for (final type in UnitType.values) {
        expect(
          attackRangeByUnit.containsKey(type),
          isTrue,
          reason: 'no attack range set for $type',
        );
        expect(
          baseDamageByUnit.containsKey(type),
          isTrue,
          reason: 'no base damage set for $type',
        );
      }
    });
  });

  group('what can be attacked', () {
    test('only an Onager can break a wall', () {
      expect(canAttackWalls(UnitType.onager), isTrue);
      for (final type in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
        UnitType.ladder,
      ]) {
        expect(canAttackWalls(type), isFalse, reason: '$type');
      }
    });

    test('every unit that fights can batter a gate', () {
      for (final type in <UnitType>[
        UnitType.infantry,
        UnitType.archer,
        UnitType.cavalry,
        UnitType.onager,
      ]) {
        expect(canAttackGates(type), isTrue, reason: '$type');
      }
      expect(canAttackGates(UnitType.ladder), isFalse);
    });

    test('an Onager hits a gate far harder than anybody else', () {
      expect(gateDamageFrom(UnitType.onager), 13 * 19);
      expect(gateDamageFrom(UnitType.onager), 247);

      expect(gateDamageFrom(UnitType.infantry), 8);
      expect(gateDamageFrom(UnitType.archer), 7);
      expect(gateDamageFrom(UnitType.cavalry), 10);
    });

    test('a gate takes 5 Onager hits, which is the 4-to-5 the design asks', () {
      final hits = gateHealth / gateDamageFrom(UnitType.onager);
      expect(hits, greaterThan(4));
      expect(hits, lessThanOrEqualTo(5));
      expect(gateDamageFrom(UnitType.onager), greaterThanOrEqualTo(220));
      expect(gateDamageFrom(UnitType.onager), lessThanOrEqualTo(275));
    });

    test('an Onager is 3x slower against a wall than an Archer is', () {
      expect(wallAttackRateFor(UnitType.onager), attackRate * 3);
      expect(wallAttackRateFor(UnitType.onager), 3);
      expect(wallAttackRateFor(UnitType.archer), attackRate);
    });

    test('a wall takes 5 hits', () {
      expect(onagerHitsToBreakWall, 5);
    });
  });

  group('miss chances', () {
    test('Infantry and Cavalry never miss', () {
      for (final type in <UnitType>[UnitType.infantry, UnitType.cavalry]) {
        for (final trained in <bool>[false, true]) {
          final chances = missChanceOf(type, isTrainedEnemy: trained);
          expect(chances.vsInfantry, 0, reason: '$type');
          expect(chances.vsOtherUnits, 0, reason: '$type');
          expect(chances.vsStructure, 0, reason: '$type');
        }
      }
    });

    test('the player and the campaign 1-2 enemy use the ordinary rates', () {
      expect(
        missChanceAgainstUnit(
          UnitType.archer,
          UnitType.cavalry,
          isTrainedEnemy: false,
        ),
        0.25,
      );
      expect(
        missChanceAgainstUnit(
          UnitType.archer,
          UnitType.infantry,
          isTrainedEnemy: false,
        ),
        0.10,
      );
      expect(
        missChanceAgainstStructure(UnitType.archer, isTrainedEnemy: false),
        0.25,
      );
      for (final target in UnitType.values) {
        expect(
          missChanceAgainstUnit(UnitType.onager, target, isTrainedEnemy: false),
          0.30,
          reason: 'Onager at $target',
        );
      }
      expect(
        missChanceAgainstStructure(UnitType.onager, isTrainedEnemy: false),
        0.30,
      );
    });

    test('the campaign 3 enemy is a better shot, in two places only', () {
      expect(
        missChanceAgainstUnit(
          UnitType.archer,
          UnitType.cavalry,
          isTrainedEnemy: true,
        ),
        0.15,
      );
      expect(
        missChanceAgainstUnit(
          UnitType.archer,
          UnitType.infantry,
          isTrainedEnemy: true,
        ),
        0.10,
      );
      expect(
        missChanceAgainstStructure(UnitType.archer, isTrainedEnemy: true),
        0.15,
      );

      for (final target in UnitType.values) {
        expect(
          missChanceAgainstUnit(UnitType.onager, target, isTrainedEnemy: true),
          0.30,
          reason: 'Onager at $target',
        );
      }
      expect(
        missChanceAgainstStructure(UnitType.onager, isTrainedEnemy: true),
        0.05,
      );
    });

    test('an Archer shooting a building uses its non-Infantry rate', () {
      for (final trained in <bool>[false, true]) {
        expect(
          missChanceAgainstStructure(UnitType.archer, isTrainedEnemy: trained),
          missChanceAgainstUnit(
            UnitType.archer,
            UnitType.cavalry,
            isTrainedEnemy: trained,
          ),
          reason: 'trained: $trained',
        );
      }
    });

    test('the better rates belong to campaign 3', () {
      expect(campaignWithTrainedEnemy, 3);
    });

    test('every unit has a miss chance in both tables', () {
      for (final type in UnitType.values) {
        expect(missChanceByUnit.containsKey(type), isTrue, reason: '$type');
        expect(
          trainedEnemyMissChanceByUnit.containsKey(type),
          isTrue,
          reason: '$type',
        );
      }
    });
  });

  group('the health scale', () {
    test('a battle counts health the same way the army does', () {
      expect(fullHealth, ArmyGroup.fullHealthPercent.toDouble());
    });

    test('the fall from a broken wall is 30 of those 100', () {
      expect(wallBreakFallDamage, 30);
      expect(wallBreakFallDamage / fullHealth, 0.3);
    });

    test('a strike comes round once a second', () {
      expect(attackRate, 1);
      expect(attackRate, greaterThan(0));
    });
  });
}
