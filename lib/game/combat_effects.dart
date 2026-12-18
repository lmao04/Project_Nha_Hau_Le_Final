import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../battle/battle_config.dart';
import '../battle/battle_state.dart';
import '../battle/battle_unit.dart';
import '../battle/castle_design.dart';
import 'effect_look.dart';

class FlyingEffect {
  FlyingEffect({
    required this.effect,
    required this.from,
    required this.to,
    required this.flightSeconds,
  });

  final CombatEffect effect;
  final Offset from;
  final Offset to;

  final double flightSeconds;

  double flown = 0;

  double get progress => (flown / flightSeconds).clamp(0.0, 1.0);

  bool get hasLanded => flown >= flightSeconds;
}

class CombatEffects extends Component {
  CombatEffects({required this.battle}) : super(priority: 2);

  final BattleState battle;

  double get phase => _phase;
  double _phase = 0;

  List<FlyingEffect> get flying => List<FlyingEffect>.unmodifiable(_flying);
  final List<FlyingEffect> _flying = <FlyingEffect>[];

  @override
  void update(double dt) {
    super.update(dt);
    if (battle.isPaused || battle.isStopped) {
      return;
    }

    _phase += dt;
    for (final shot in _flying) {
      shot.flown += dt;
    }
    _flying.removeWhere((shot) => shot.hasLanded);

    for (final shot in battle.takeShots()) {
      final effect = combatEffectFor(shot.by, (shot.to - shot.from).distance);
      if (!effectFlies(effect)) {
        continue;
      }
      _flying.add(
        FlyingEffect(
          effect: effect,
          from: shot.from,
          to: shot.to,
          flightSeconds: effectFlightSeconds(effect),
        ),
      );
    }
  }

  @override
  void render(Canvas canvas) {
    for (final centre in clashPoints()) {
      EffectLook.drawCloud(canvas, centre, _phase);
    }
    for (final shot in _flying) {
      switch (shot.effect) {
        case CombatEffect.arrows:
          EffectLook.drawArrows(canvas, shot.from, shot.to, shot.progress);
        case CombatEffect.stone:
          EffectLook.drawStone(canvas, shot.from, shot.to, shot.progress);
        case CombatEffect.cloud:
        case CombatEffect.none:
          break;
      }
    }
  }

  List<Offset> clashPoints() {
    final points = <Offset>[];
    final pairsDone = <String>{};

    for (final unit in battle.units) {
      if (unit.isDestroyed || !unit.canFight) {
        continue;
      }
      final aim = _whatItIsFighting(unit);
      if (aim == null) {
        continue;
      }
      if (combatEffectFor(unit.type, aim.distance) != CombatEffect.cloud) {
        continue;
      }
      final pair = aim.pairKey;
      if (pair != null && !pairsDone.add(pair)) {
        continue;
      }
      points.add(Offset.lerp(unit.position, aim.at, 0.5)!);
    }
    return points;
  }

  _Aim? _whatItIsFighting(BattleUnit unit) {
    final part = unit.attackTargetPart;
    if (part != null) {
      final stone = battle.castleParts.rectOf(part);
      if (stone == null || !battle.isPartInRange(unit, part)) {
        return null;
      }
      return _Aim(
        at: nearestPointOn(stone, unit.position),
        distance: distanceToRect(stone, unit.position),
        pairKey: null,
      );
    }

    final targetId = unit.attackTargetId;
    if (targetId == null) {
      return null;
    }
    final target = battle.unitById(targetId);
    if (target == null || target.isDestroyed || !unit.canReach(target)) {
      return null;
    }
    final lowest = unit.id < target.id ? unit.id : target.id;
    final highest = unit.id < target.id ? target.id : unit.id;
    return _Aim(
      at: target.position,
      distance: (target.position - unit.position).distance,
      pairKey: '$lowest-$highest',
    );
  }
}

class _Aim {
  const _Aim({required this.at, required this.distance, required this.pairKey});

  final Offset at;
  final double distance;
  final String? pairKey;
}
