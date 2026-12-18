import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import 'battle_config.dart';

double damageMultiplier(UnitType attacker, UnitType target) {
  if (attacker == target) {
    return sameTypeDamageMultiplier;
  }

  final attackersMatchup = damageMultipliersFor(attacker);
  if (attackersMatchup != null && attackersMatchup.against == target) {
    return attackersMatchup.dealt;
  }

  final targetsMatchup = damageMultipliersFor(target);
  if (targetsMatchup != null && targetsMatchup.against == attacker) {
    return targetsMatchup.taken;
  }

  return sameTypeDamageMultiplier;
}

double damagePerHit(UnitType attacker, UnitType target) =>
    baseDamageOf(attacker) * damageMultiplier(attacker, target);

bool isWithinAttackRange(UnitType attacker, double distance) =>
    attackRangeOf(attacker).reaches(distance);

bool canAttack(UnitType attacker) =>
    baseDamageOf(attacker) > 0 && attackRangeOf(attacker).furthest > 0;

bool canAttackWalls(UnitType attacker) => attacker == UnitType.onager;

bool canAttackGates(UnitType attacker) => canAttack(attacker);

double gateDamageFrom(UnitType attacker) =>
    baseDamageOf(attacker) *
    (attacker == UnitType.onager ? onagerGateDamageMultiplier : 1);

double wallAttackRateFor(UnitType attacker) =>
    attackRate *
    (attacker == UnitType.onager ? onagerWallAttackRateMultiplier : 1);

double missChanceAgainstUnit(
  UnitType attacker,
  UnitType target, {
  required bool isTrainedEnemy,
}) {
  final chances = missChanceOf(attacker, isTrainedEnemy: isTrainedEnemy);
  return target == UnitType.infantry
      ? chances.vsInfantry
      : chances.vsOtherUnits;
}

double missChanceAgainstStructure(
  UnitType attacker, {
  required bool isTrainedEnemy,
}) => missChanceOf(attacker, isTrainedEnemy: isTrainedEnemy).vsStructure;
