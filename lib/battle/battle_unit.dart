import 'dart:ui';

import '../army/unit_type.dart';
import 'battle_config.dart';
import 'castle_parts.dart';
import 'combat_rules.dart';

enum LadderAction { none, pickUp, putDown }

class BattleUnit {
  BattleUnit({
    required this.id,
    required this.type,
    required this.side,
    required this.position,
    this.laddersCarried = 0,
    this.isFixedInPlace = false,
    this.isRaisedLadder = false,
    double? health,
  }) : health = health ?? fullHealth;

  final int id;

  final UnitType type;

  final BattleRole side;

  Offset position;

  Offset? target;

  final List<Offset> waypoints = <Offset>[];

  Offset? get waypoint => waypoints.isEmpty ? null : waypoints.first;

  void followRoute(Iterable<Offset> route) {
    waypoints
      ..clear()
      ..addAll(route);
  }

  Offset? orderedTo;

  double secondsWithoutProgress = 0;

  bool isClimbing = false;

  int laddersCarried;

  final bool isFixedInPlace;

  final bool isRaisedLadder;

  double health;

  int? attackTargetId;

  int? orderedUnitId;

  CastlePart? attackTargetPart;

  double secondsUntilNextStrike = 0;

  double? secondsLeftScaling;

  CastlePart? scalingWall;

  bool get isAlive => health > 0;

  bool get isDestroyed => !isAlive;

  bool get hasOrder => target != null;

  bool get isAttacking => attackTargetId != null;

  bool get hasUnitOrder => orderedUnitId != null;

  bool get isStandingStill => target == null;

  bool get canFireNow => !mustStandStillToFire(type) || isStandingStill;

  bool get isAttackingCastle => attackTargetPart != null;

  bool get isScaling => secondsLeftScaling != null;

  double get scalingProgress {
    final left = secondsLeftScaling;
    if (left == null) {
      return 0;
    }
    return (1 - left / ladderScalingSeconds).clamp(0.0, 1.0);
  }

  double get speed => speedOf(type);

  bool get canBeMoved => !isFixedInPlace;

  bool get isUnraisedLadder => type == UnitType.ladder && !isRaisedLadder;

  bool get canBeTargeted => !isUnraisedLadder;

  bool get canFight => canAttack(type);

  bool get hasLadderToRaise => laddersCarried > 0;

  double damageTo(BattleUnit other) => damagePerHit(type, other.type);

  bool canReach(BattleUnit other) =>
      isWithinAttackRange(type, (other.position - position).distance);

  void takeAttackDamage(double amount) {
    if (isUnraisedLadder) {
      return;
    }
    _lose(amount);
  }

  void takeCollapseDamage() => _lose(wallBreakFallDamage);

  void forgetOrders() {
    stopWalking();
    attackTargetPart = null;
    orderedUnitId = null;
    stopScaling();
  }

  void stopWalking() {
    target = null;
    waypoints.clear();
    isClimbing = false;
    secondsWithoutProgress = 0;
    orderedTo = null;
  }

  void stopScaling() {
    secondsLeftScaling = null;
    scalingWall = null;
  }

  void _lose(double amount) {
    if (amount <= 0) {
      return;
    }
    health = (health - amount).clamp(0, fullHealth);
  }

  @override
  String toString() =>
      'BattleUnit($id, ${type.displayName}, ${side.name}, at $position, '
      'health ${health.toStringAsFixed(1)})';
}
