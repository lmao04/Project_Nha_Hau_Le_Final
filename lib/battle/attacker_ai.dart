import 'dart:math';
import 'dart:ui';

import '../army/unit_type.dart';
import 'attacker_ai_config.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'battle_setup.dart';
import 'battle_state.dart';
import 'battle_unit.dart';
import 'castle_design.dart';
import 'castle_parts.dart';
import 'siege_tactics.dart';
import 'wall_rules.dart';

enum AttackPlan { ladderEscalade, onagerBombardment, gateRush }

enum AttackStance { followingThePlan, searchAndDestroy, rushToCapture }

enum AttackStep {
  formingUp,

  overTheWall,

  breakingTheGate,

  advancing,

  bombarding,

  pushingThrough,

  batteringTheGate,

  throughTheGate,

  done,
}

class AttackerAi {
  AttackerAi(this.battle);

  final BattleState battle;

  static const BattleRole side = BattleState.attackerSide;

  AttackStance get stance => _stance;
  AttackStance _stance = AttackStance.followingThePlan;

  AttackStep get step => _step;
  AttackStep _step = AttackStep.formingUp;

  AttackPlan get plan {
    if (_carriersWithLadders.isNotEmpty || _wallWithOurLadder() != null) {
      return AttackPlan.ladderEscalade;
    }
    if (_myUnitsOfType(UnitType.onager).isNotEmpty) {
      return AttackPlan.onagerBombardment;
    }
    return AttackPlan.gateRush;
  }

  AttackPlan? _planLastTurn;

  bool get hasDecided => _stance != AttackStance.followingThePlan;

  CastlePart? get scaledWall => _scaledWall;
  CastlePart? _scaledWall;

  bool get hasExtraTactics => hasSiegeTactics(battle.campaign);

  bool get isAnsweringASally => _sallyingUnits.isNotEmpty;

  List<BattleUnit> _sallyingUnits = <BattleUnit>[];

  Set<int> get committedAgainstSally => Set<int>.unmodifiable(_committed);
  Set<int> _committed = <int>{};

  Offset? _chaserWasAt;
  int? _chaserId;

  bool get isBeingChased => _isBeingChased;
  bool _isBeingChased = false;

  void takeTurn() {
    if (battle.isStopped) {
      return;
    }
    final troops = _myTroops;
    if (troops.isEmpty) {
      return;
    }

    final currentPlan = plan;
    final sallyBefore = isAnsweringASally;
    _readTheSally(currentPlan);

    var retaskEverybody = false;
    if (isAnsweringASally != sallyBefore) {
      retaskEverybody = true;
    }
    if (currentPlan != _planLastTurn) {
      _planLastTurn = currentPlan;
      if (!hasDecided) {
        _step = _firstStepOf(currentPlan);
        retaskEverybody = true;
      }
    }

    if (hasDecided) {
      _holdTheStance(troops);
      return;
    }

    final stepBefore = _step;
    _step = _nextStepOf(currentPlan);
    if (_step != stepBefore) {
      retaskEverybody = true;
    }

    if (_step == AttackStep.done) {
      _decide(troops);
      _holdTheStance(troops);
      return;
    }

    switch (currentPlan) {
      case AttackPlan.ladderEscalade:
        _runLadderEscalade(troops, retaskEverybody: retaskEverybody);
      case AttackPlan.onagerBombardment:
        _runOnagerBombardment(troops, retaskEverybody: retaskEverybody);
      case AttackPlan.gateRush:
        _runGateRush(troops, retaskEverybody: retaskEverybody);
    }
  }

  AttackStep _firstStepOf(AttackPlan forPlan) => switch (forPlan) {
    AttackPlan.ladderEscalade => AttackStep.formingUp,
    AttackPlan.onagerBombardment => AttackStep.advancing,
    AttackPlan.gateRush => AttackStep.batteringTheGate,
  };

  AttackStep _nextStepOf(AttackPlan forPlan) {
    final frontGate = _frontGate;
    final gateIsOpen = frontGate != null && _isOpen(frontGate);

    switch (forPlan) {
      case AttackPlan.ladderEscalade:
        if (gateIsOpen) {
          return _anybodyInsideTheCastle()
              ? AttackStep.done
              : AttackStep.throughTheGate;
        }
        _scaledWall ??= _wallWithOurLadder();
        if (_scaledWall == null) {
          return AttackStep.formingUp;
        }
        if (_step == AttackStep.breakingTheGate) {
          return AttackStep.breakingTheGate;
        }
        return _defendersNearScaledWall().isEmpty
            ? AttackStep.breakingTheGate
            : AttackStep.overTheWall;

      case AttackPlan.onagerBombardment:
        if (_breaches().length >= breachesBeforeThePush) {
          return _anybodyInsideTheCastle()
              ? AttackStep.done
              : AttackStep.pushingThrough;
        }
        if (_step == AttackStep.bombarding || _everybodyIsAtTheAdvanceLine()) {
          return AttackStep.bombarding;
        }
        return AttackStep.advancing;

      case AttackPlan.gateRush:
        if (!gateIsOpen) {
          return AttackStep.batteringTheGate;
        }
        return _anybodyInsideTheCastle()
            ? AttackStep.done
            : AttackStep.throughTheGate;
    }
  }

  void _runLadderEscalade(
    List<BattleUnit> troops, {
    required bool retaskEverybody,
  }) {
    switch (_step) {
      case AttackStep.formingUp:
        _formArcherLine(
          _archers(troops),
          facing: _frontWall,
          retaskEverybody: retaskEverybody,
        );
        for (final carrier in _carriersWithLadders) {
          if (_leaveAlone(carrier, retask: retaskEverybody)) {
            continue;
          }
          battle.orderRaiseLadder(carrier, _frontWall, byAi: true);
        }

      case AttackStep.overTheWall:
        final wall = _scaledWall!;
        final defenders = _defendersNearScaledWall();
        for (final unit in _climbers(troops)) {
          if (_leaveAlone(unit, retask: retaskEverybody)) {
            continue;
          }
          _sendOverTheWall(unit, wall, defenders);
        }
        _formArcherLine(
          _archers(troops),
          facing: wall,
          retaskEverybody: retaskEverybody,
        );

      case AttackStep.breakingTheGate:
        final gate = _frontGate;
        if (gate == null) {
          return;
        }
        for (final unit in troops) {
          if (unit.type == UnitType.cavalry || unit.type == UnitType.onager) {
            continue;
          }
          if (_leaveAlone(unit, retask: retaskEverybody)) {
            continue;
          }
          _attackTheGate(unit, gate);
        }

      case AttackStep.throughTheGate:
        _walkInThroughTheGate(troops, retaskEverybody: retaskEverybody);

      case AttackStep.advancing:
      case AttackStep.bombarding:
      case AttackStep.pushingThrough:
      case AttackStep.batteringTheGate:
      case AttackStep.done:
        return;
    }
  }

  void _sendOverTheWall(
    BattleUnit unit,
    CastlePart wall,
    List<BattleUnit> defenders,
  ) {
    final nearest = _nearestTo(unit, defenders);
    if (nearest != null && _isInsideTheCastle(unit)) {
      battle.orderMove(unit, nearest.position, byAi: true);
      return;
    }
    final wayUp = battle.climbingPointFor(unit, wall);
    if (wayUp == null) {
      return;
    }
    battle.orderClimbOnto(
      unit,
      wall,
      battle.wallTopOf(wall.ring).nearestOn(wayUp),
      byAi: true,
    );
  }

  void _runOnagerBombardment(
    List<BattleUnit> troops, {
    required bool retaskEverybody,
  }) {
    switch (_step) {
      case AttackStep.advancing:
        _formLine(troops, atX: _advanceLineX, retaskEverybody: retaskEverybody);

      case AttackStep.bombarding:
        if (isAnsweringASally) {
          _answerTheSally(troops, retaskEverybody: retaskEverybody);
          return;
        }
        for (final onager in _myUnitsOfType(UnitType.onager)) {
          if (_leaveAlone(onager, retask: retaskEverybody) &&
              !_onagerShouldLookAgain(onager)) {
            continue;
          }
          battle.orderAttackCastle(
            onager,
            _onagerTargetFor(onager),
            byAi: true,
          );
        }
        _formArcherLine(
          _archers(troops),
          facing: _archerLineFaces,
          retaskEverybody: retaskEverybody,
        );
        _formLine(
          _melee(troops),
          atX: _advanceLineX,
          retaskEverybody: retaskEverybody,
        );

      case AttackStep.pushingThrough:
        _pushThroughTheBreaches(troops, retaskEverybody: retaskEverybody);

      case AttackStep.formingUp:
      case AttackStep.overTheWall:
      case AttackStep.breakingTheGate:
      case AttackStep.batteringTheGate:
      case AttackStep.throughTheGate:
      case AttackStep.done:
        return;
    }
  }

  void _pushThroughTheBreaches(
    List<BattleUnit> troops, {
    required bool retaskEverybody,
  }) {
    final ways = _breaches();
    if (ways.isEmpty) {
      return;
    }
    final halves = <List<BattleUnit>>[<BattleUnit>[], <BattleUnit>[]];
    for (final type in _pushOrder) {
      final ofType = troops.where((unit) => unit.type == type).toList();
      for (var i = 0; i < ofType.length; i++) {
        halves[i % halves.length].add(ofType[i]);
      }
    }

    for (var i = 0; i < halves.length; i++) {
      final way = ways[min(i, ways.length - 1)];
      final half = halves[i];
      final meleeStillOutside = half
          .where((unit) => unit.type != UnitType.archer)
          .where((unit) => !_isInsideTheCastle(unit))
          .isNotEmpty;
      for (final unit in half) {
        if (unit.type == UnitType.archer && meleeStillOutside) {
          continue;
        }
        if (_leaveAlone(unit, retask: retaskEverybody)) {
          continue;
        }
        battle.orderMove(unit, way, byAi: true);
      }
    }
  }

  void _runGateRush(List<BattleUnit> troops, {required bool retaskEverybody}) {
    final gate = _frontGate;
    if (gate == null) {
      return;
    }
    switch (_step) {
      case AttackStep.batteringTheGate:
        final party = _batteringParty(troops);
        for (final unit in party) {
          if (_leaveAlone(unit, retask: retaskEverybody)) {
            continue;
          }
          _attackTheGate(unit, gate);
        }
        for (final unit in _melee(troops)) {
          if (party.contains(unit)) {
            continue;
          }
          if (_leaveAlone(unit, retask: retaskEverybody)) {
            continue;
          }
          battle.orderMove(
            unit,
            Offset(_advanceLineX, unit.position.dy),
            byAi: true,
          );
        }
        _formArcherLine(
          _archers(troops),
          facing: gate,
          retaskEverybody: retaskEverybody,
        );

      case AttackStep.throughTheGate:
        _walkInThroughTheGate(troops, retaskEverybody: retaskEverybody);

      case AttackStep.formingUp:
      case AttackStep.overTheWall:
      case AttackStep.breakingTheGate:
      case AttackStep.advancing:
      case AttackStep.bombarding:
      case AttackStep.pushingThrough:
      case AttackStep.done:
        return;
    }
  }

  List<BattleUnit> _batteringParty(List<BattleUnit> troops) {
    final gate = _frontGate;
    if (gate == null) {
      return <BattleUnit>[];
    }
    final stone = battle.castleParts.rectOf(gate);
    if (stone == null) {
      return <BattleUnit>[];
    }
    final melee = _melee(troops)
      ..sort(
        (a, b) => distanceToRect(
          stone,
          a.position,
        ).compareTo(distanceToRect(stone, b.position)),
      );
    if (melee.length <= fewestGateBatteringParty) {
      return melee;
    }
    return melee.take(gateBatteringParty).toList();
  }

  void _decide(List<BattleUnit> troops) {
    _stance = troops.length >= _playerTroopCount
        ? AttackStance.searchAndDestroy
        : AttackStance.rushToCapture;
  }

  void _holdTheStance(List<BattleUnit> troops) {
    _step = AttackStep.done;
    _stance = troops.length >= _playerTroopCount
        ? AttackStance.searchAndDestroy
        : AttackStance.rushToCapture;
    if (_stance == AttackStance.searchAndDestroy) {
      _searchAndDestroy(troops);
    } else {
      _rushToCapture(troops);
    }
  }

  void _searchAndDestroy(List<BattleUnit> troops) {
    final enemies = _playerTroops;
    if (enemies.isEmpty) {
      return;
    }
    for (final unit in troops) {
      final target = _nearestTo(unit, enemies);
      if (target == null) {
        continue;
      }
      if (_isRanged(unit)) {
        _keepAtFiringRange(unit, target);
        continue;
      }
      if (_leaveAlone(unit, retask: false)) {
        continue;
      }
      battle.orderMove(unit, target.position, byAi: true);
    }
  }

  void _rushToCapture(List<BattleUnit> troops) {
    final wayIn = _breaches().firstOrNull;
    for (final unit in troops) {
      if (_leaveAlone(unit, retask: false)) {
        continue;
      }
      if (rectHoldsPoint(battle.baseArea, unit.position)) {
        continue;
      }
      final goal = _isInsideTheCastle(unit) || wayIn == null
          ? battle.baseArea.center
          : wayIn;
      battle.orderMove(unit, goal, byAi: true);
    }
  }

  void _keepAtFiringRange(BattleUnit unit, BattleUnit target) {
    final reach = aiFiringRangeOf(unit.type);
    final away = (target.position - unit.position).distance;
    if (away <= reach) {
      return;
    }
    if (_leaveAlone(unit, retask: false)) {
      return;
    }
    final towards = _stepTowards(target.position, unit.position);
    battle.orderMove(unit, target.position + towards * reach, byAi: true);
  }

  void _formArcherLine(
    List<BattleUnit> archers, {
    required CastlePart facing,
    required bool retaskEverybody,
  }) {
    final stone = battle.castleParts.rectOf(facing);
    if (stone == null || archers.isEmpty) {
      return;
    }
    final reach = aiFiringRangeOf(UnitType.archer);
    final standOff = _awayFromCastle * reach;
    final spots = _lineSpotsAlong(
      stone,
      centre: stone.center + standOff,
      count: archers.length,
    );
    for (var i = 0; i < archers.length; i++) {
      final unit = archers[i];
      if (_leaveAlone(unit, retask: retaskEverybody)) {
        continue;
      }
      if ((unit.position - spots[i]).distance <= BattleField.unitRadius) {
        continue;
      }
      battle.orderMove(unit, spots[i], byAi: true);
    }
  }

  void _formLine(
    List<BattleUnit> units, {
    required double atX,
    required bool retaskEverybody,
  }) {
    if (units.isEmpty) {
      return;
    }
    final middle = battle.baseArea.center.dy;
    final spots = _spreadAround(
      Offset(atX, middle),
      count: units.length,
      alongY: true,
    );
    for (var i = 0; i < units.length; i++) {
      final unit = units[i];
      if (_leaveAlone(unit, retask: retaskEverybody)) {
        continue;
      }
      if ((unit.position - spots[i]).distance <= BattleField.unitRadius) {
        continue;
      }
      battle.orderMove(unit, spots[i], byAi: true);
    }
  }

  void _walkInThroughTheGate(
    List<BattleUnit> troops, {
    required bool retaskEverybody,
  }) {
    final gate = _frontGate;
    if (gate == null) {
      return;
    }
    final stone = battle.castleParts.rectOf(gate);
    if (stone == null) {
      return;
    }
    final gateway = BattleField.clampInto(
      stone.center - _awayFromCastle * gatewayPushThrough,
      BattleField.whole,
    );
    for (final unit in troops) {
      if (unit.type == UnitType.onager) {
        continue;
      }
      if (_leaveAlone(unit, retask: retaskEverybody)) {
        continue;
      }
      if (_isInsideTheCastle(unit)) {
        continue;
      }
      battle.orderMove(unit, gateway, byAi: true);
    }
  }

  List<Offset> _breaches() {
    final parts = battle.castleParts;
    final ways = <Offset>[];
    for (final part in <CastlePart>[...parts.wallSections, ...parts.gates]) {
      if (part.ring != 0 || !parts.isDestroyed(part)) {
        continue;
      }
      final stone = parts.rectOf(part);
      if (stone != null) {
        ways.add(
          BattleField.clampInto(
            stone.center - _awayFromCastle * gatewayPushThrough,
            BattleField.whole,
          ),
        );
      }
    }
    return ways;
  }

  bool _isOpen(CastlePart part) => battle.castleParts.isDestroyed(part);

  CastlePart _nearestStructureTo(BattleUnit unit) {
    final parts = battle.castleParts;
    CastlePart? nearest;
    var nearestAway = double.infinity;
    for (final part in parts.all) {
      if (parts.isDestroyed(part) || !battle.canDamage(unit, part)) {
        continue;
      }
      final stone = parts.rectOf(part);
      if (stone == null) {
        continue;
      }
      final away = distanceToRect(stone, unit.position);
      if (away < nearestAway) {
        nearest = part;
        nearestAway = away;
      }
    }
    return nearest ?? _frontWall;
  }

  void _attackTheGate(BattleUnit unit, CastlePart gate) {
    if (!battle.canDamage(unit, gate)) {
      return;
    }
    if (_isRanged(unit)) {
      final stone = battle.castleParts.rectOf(gate);
      if (stone != null &&
          distanceToRect(stone, unit.position) > aiFiringRangeOf(unit.type)) {
        battle.orderAttackCastle(unit, gate, byAi: true);
        return;
      }
    }
    battle.orderAttackCastle(unit, gate, byAi: true);
  }

  CastlePart _onagerTargetFor(BattleUnit onager) {
    if (!hasExtraTactics) {
      return _nearestStructureTo(onager);
    }
    return _mostDefendedStructure(onager) ??
        _structureInRangeOf(onager) ??
        _nearestStructureTo(onager);
  }

  bool _onagerShouldLookAgain(BattleUnit onager) {
    if (!hasExtraTactics || isAnsweringASally) {
      return false;
    }
    final current = onager.attackTargetPart;
    if (current == null) {
      return false;
    }
    if (_defendersNear(current).isNotEmpty) {
      return false;
    }
    final better = _mostDefendedStructure(onager);
    return better != null && better != current;
  }

  CastlePart? _mostDefendedStructure(BattleUnit onager) {
    final parts = battle.castleParts;
    CastlePart? best;
    var mostDefenders = 0;
    var bestAway = double.infinity;
    for (final wall in parts.wallSections) {
      if (parts.isDestroyed(wall) || !battle.canDamage(onager, wall)) {
        continue;
      }
      final stone = parts.rectOf(wall);
      if (stone == null) {
        continue;
      }
      final defenders = _defendersNear(wall).length;
      if (defenders == 0) {
        continue;
      }
      final away = distanceToRect(stone, onager.position);
      if (defenders > mostDefenders ||
          (defenders == mostDefenders && away < bestAway)) {
        best = wall;
        mostDefenders = defenders;
        bestAway = away;
      }
    }
    return best;
  }

  CastlePart? _structureInRangeOf(BattleUnit onager) {
    final parts = battle.castleParts;
    CastlePart? nearest;
    var nearestAway = double.infinity;
    for (final part in parts.all) {
      if (parts.isDestroyed(part) || !battle.canDamage(onager, part)) {
        continue;
      }
      final stone = parts.rectOf(part);
      if (stone == null || !battle.isPartInRange(onager, part)) {
        continue;
      }
      final away = distanceToRect(stone, onager.position);
      if (away < nearestAway) {
        nearest = part;
        nearestAway = away;
      }
    }
    return nearest;
  }

  List<BattleUnit> _defendersNear(CastlePart part) {
    final stone = battle.castleParts.rectOf(part);
    if (stone == null) {
      return <BattleUnit>[];
    }
    return _playerTroops
        .where(
          (unit) => distanceToRect(stone, unit.position) <= wallDistrictReach,
        )
        .toList();
  }

  CastlePart get _archerLineFaces {
    if (!hasExtraTactics) {
      return _frontWall;
    }
    for (final onager in _myUnitsOfType(UnitType.onager)) {
      final part = onager.attackTargetPart;
      if (part != null && !battle.castleParts.isDestroyed(part)) {
        return part;
      }
    }
    return _frontWall;
  }

  void _readTheSally(AttackPlan currentPlan) {
    if (!hasExtraTactics ||
        currentPlan != AttackPlan.onagerBombardment ||
        hasDecided) {
      _sallyingUnits = <BattleUnit>[];
      _committed = <int>{};
      _isBeingChased = false;
      _forgetTheChaser();
      return;
    }

    final rangedGroup = _myRangedGroup;
    if (rangedGroup.isEmpty) {
      _sallyingUnits = <BattleUnit>[];
      _committed = <int>{};
      return;
    }

    var nearestAway = double.infinity;
    BattleUnit? nearest;
    final sallying = <BattleUnit>[];
    for (final enemy in _playerTroops) {
      if (_isInsideTheCastle(enemy)) {
        continue;
      }
      var away = double.infinity;
      for (final mine in rangedGroup) {
        away = min(away, (enemy.position - mine.position).distance);
      }
      if (away <= sallyThreatReach) {
        sallying.add(enemy);
        if (away < nearestAway) {
          nearestAway = away;
          nearest = enemy;
        }
      }
    }
    _sallyingUnits = sallying;

    if (nearest == null) {
      _committed = <int>{};
      _isBeingChased = false;
      _forgetTheChaser();
      return;
    }

    final anchor = _middleOf(rangedGroup);
    final wasAt = _chaserId == nearest.id ? _chaserWasAt : null;
    _isBeingChased = wasAt == null
        ? true
        : isStillChasing(wasAt: wasAt, isAt: nearest.position, towards: anchor);
    _chaserId = nearest.id;
    _chaserWasAt = nearest.position;
  }

  void _forgetTheChaser() {
    _chaserId = null;
    _chaserWasAt = null;
  }

  Offset _middleOf(List<BattleUnit> group) {
    if (group.isEmpty) {
      return battle.baseArea.center;
    }
    var sum = Offset.zero;
    for (final unit in group) {
      sum += unit.position;
    }
    return sum / group.length.toDouble();
  }

  List<BattleUnit> get _myRangedGroup =>
      _myTroops.where((unit) => _isRanged(unit)).toList();

  void _answerTheSally(
    List<BattleUnit> troops, {
    required bool retaskEverybody,
  }) {
    _backOffTheRangedUnits(troops, retaskEverybody: retaskEverybody);
    _commitTheMelee(troops, retaskEverybody: retaskEverybody);
  }

  void _backOffTheRangedUnits(
    List<BattleUnit> troops, {
    required bool retaskEverybody,
  }) {
    if (!_isBeingChased) {
      _formArcherLine(
        _archers(troops),
        facing: _archerLineFaces,
        retaskEverybody: retaskEverybody,
      );
      return;
    }

    final archers = _archers(troops);
    for (var i = 0; i < archers.length; i++) {
      final archer = archers[i];
      if (_mustLeaveAlone(archer)) {
        continue;
      }
      final chaser = _nearestTo(archer, _sallyingUnits);
      if (chaser == null) {
        continue;
      }
      battle.orderMove(
        archer,
        BattleField.clampInto(
          retreatSpot(
            here: archer.position,
            threat: chaser.position,
            distance: sallyThreatReach,
            sidestep: (i - (archers.length - 1) / 2) * lineSpacing,
          ),
          BattleField.whole,
        ),
        byAi: true,
      );
    }

    for (final onager in _myUnitsOfType(UnitType.onager)) {
      if (_mustLeaveAlone(onager)) {
        continue;
      }
      final chaser = _nearestTo(onager, _sallyingUnits);
      if (chaser == null) {
        continue;
      }
      battle.orderMove(
        onager,
        BattleField.clampInto(
          retreatSpot(
            here: onager.position,
            threat: chaser.position,
            distance: onagerRetreatDistance,
          ),
          BattleField.whole,
        ),
        byAi: true,
      );
    }
  }

  void _commitTheMelee(
    List<BattleUnit> troops, {
    required bool retaskEverybody,
  }) {
    final melee = _melee(troops);
    if (melee.isEmpty) {
      return;
    }
    final sally = _sallyingUnits;
    final howMany = sallyCommitCount(melee.length);

    final committed = <BattleUnit>[
      for (final unit in melee)
        if (_committed.contains(unit.id)) unit,
    ];
    final spare = melee.where((unit) => !_committed.contains(unit.id)).toList()
      ..sort((a, b) {
        final awayA = _nearestTo(a, sally);
        final awayB = _nearestTo(b, sally);
        return (awayA!.position - a.position).distance.compareTo(
          (awayB!.position - b.position).distance,
        );
      });
    for (final unit in spare) {
      if (committed.length >= howMany) {
        break;
      }
      committed.add(unit);
    }
    _committed = <int>{for (final unit in committed) unit.id};

    final horse = committed
        .where((unit) => unit.type == UnitType.cavalry)
        .toList();
    for (var i = 0; i < committed.length; i++) {
      final unit = committed[i];
      if (_leaveAlone(unit, retask: retaskEverybody)) {
        continue;
      }
      if (unit.type == UnitType.cavalry) {
        _encircle(unit, rider: horse.indexOf(unit), of: horse.length);
      } else {
        _goForTheHorse(unit);
      }
    }

    for (final unit in melee) {
      if (_committed.contains(unit.id)) {
        continue;
      }
      if (_leaveAlone(unit, retask: retaskEverybody)) {
        continue;
      }
      battle.orderMove(
        unit,
        Offset(_advanceLineX, unit.position.dy),
        byAi: true,
      );
    }
  }

  void _goForTheHorse(BattleUnit infantry) {
    final horse = _sallyingUnits
        .where((unit) => unit.type == UnitType.cavalry)
        .toList();
    final target = _nearestTo(
      infantry,
      horse.isNotEmpty ? horse : _sallyingUnits,
    );
    if (target == null) {
      return;
    }
    battle.orderMove(infantry, target.position, byAi: true);
  }

  void _encircle(BattleUnit cavalry, {required int rider, required int of}) {
    final onFoot = _sallyingUnits
        .where((unit) => unit.type != UnitType.cavalry)
        .toList();
    final target = _nearestTo(
      cavalry,
      onFoot.isNotEmpty ? onFoot : _sallyingUnits,
    );
    if (target == null) {
      return;
    }
    battle.orderMove(
      cavalry,
      BattleField.clampInto(
        encircleSpot(
          target: target.position,
          escapingTowards: battle.baseArea.center,
          standoff: attackRangeOf(UnitType.cavalry).furthest,
          index: rider < 0 ? 0 : rider,
          ofTotal: of,
        ),
        BattleField.whole,
      ),
      byAi: true,
    );
  }

  CastlePart get _frontWall =>
      CastlePart.wall(ring: 0, side: attackerComesFrom);

  CastlePart? get _frontGate {
    final parts = battle.castleParts;
    final facing = CastlePart.gate(ring: 0, side: attackerComesFrom);
    if (parts.rectOf(facing) != null) {
      return facing;
    }
    final gate = parts.castle.frontGate;
    return CastlePart.gate(ring: 0, side: gate.side);
  }

  CastlePart? _wallWithOurLadder() {
    for (final unit in battle.units) {
      if (!unit.isRaisedLadder || unit.side != side) {
        continue;
      }
      final wall = battle.castleParts.wallSectionAgainst(
        unit.position,
        BattleState.wallTouchReach,
      );
      if (wall != null) {
        return wall;
      }
    }
    return null;
  }

  List<BattleUnit> _defendersNearScaledWall() {
    final wall = _scaledWall;
    if (wall == null) {
      return <BattleUnit>[];
    }
    final stone = battle.castleParts.rectOf(wall);
    if (stone == null) {
      return <BattleUnit>[];
    }
    return _playerTroops
        .where(
          (unit) => distanceToRect(stone, unit.position) <= wallDistrictReach,
        )
        .toList();
  }

  bool _everybodyIsAtTheAdvanceLine() {
    final line = _advanceLineX;
    return _myTroops
        .where((unit) => !_mustLeaveAlone(unit))
        .every((unit) => (unit.position.dx - line).abs() <= lineSpacing);
  }

  bool _anybodyInsideTheCastle() => _myTroops.any(_isInsideTheCastle);

  double get _advanceLineX {
    final whole = BattleField.whole;
    final across = whole.width * advanceLineShare;
    return playerIsDefending ? whole.right - across : whole.left + across;
  }

  Offset get _awayFromCastle =>
      playerIsDefending ? const Offset(1, 0) : const Offset(-1, 0);

  bool _isInsideTheCastle(BattleUnit unit) {
    final rings = battle.castleParts.castle.rings;
    if (rings.isEmpty) {
      return false;
    }
    return rectHoldsPoint(rings.first.interior, unit.position);
  }

  List<BattleUnit> get _myTroops => battle.units
      .where((unit) => unit.side == side && unit.isAlive && unit.canFight)
      .toList();

  List<BattleUnit> get _playerTroops => battle.units
      .where((unit) => unit.side != side && unit.isAlive && unit.canBeTargeted)
      .toList();

  int get _playerTroopCount =>
      _playerTroops.where((unit) => unit.canFight).length;

  List<BattleUnit> _myUnitsOfType(UnitType type) =>
      _myTroops.where((unit) => unit.type == type).toList();

  List<BattleUnit> get _carriersWithLadders => _myTroops
      .where((unit) => unit.hasLadderToRaise && unit.type.canCarryLadder)
      .toList();

  List<BattleUnit> _archers(List<BattleUnit> troops) =>
      troops.where((unit) => unit.type == UnitType.archer).toList();

  List<BattleUnit> _melee(List<BattleUnit> troops) => troops
      .where(
        (unit) =>
            unit.type == UnitType.infantry || unit.type == UnitType.cavalry,
      )
      .toList();

  List<BattleUnit> _climbers(List<BattleUnit> troops) => troops
      .where(
        (unit) => unit.type == UnitType.infantry && canClimbWallRule(unit.type),
      )
      .toList();

  static const List<UnitType> _pushOrder = <UnitType>[
    UnitType.infantry,
    UnitType.cavalry,
    UnitType.archer,
  ];

  bool _isRanged(BattleUnit unit) => rangedUnits.contains(unit.type);

  bool _isBusy(BattleUnit unit) =>
      unit.hasOrder || unit.isAttackingCastle || unit.hasUnitOrder;

  bool _mustLeaveAlone(BattleUnit unit) =>
      unit.isScaling || _hasEnemyInReach(unit);

  bool _leaveAlone(BattleUnit unit, {required bool retask}) =>
      _mustLeaveAlone(unit) || (_isBusy(unit) && !retask);

  bool _hasEnemyInReach(BattleUnit unit) =>
      autoAttacksUnits(unit.type) &&
      _playerTroops.any((enemy) => unit.canReach(enemy));

  BattleUnit? _nearestTo(BattleUnit unit, List<BattleUnit> others) {
    BattleUnit? nearest;
    var nearestAway = double.infinity;
    for (final other in others) {
      final away = (other.position - unit.position).distance;
      if (away < nearestAway) {
        nearest = other;
        nearestAway = away;
      }
    }
    return nearest;
  }

  Offset _stepTowards(Offset from, Offset to) {
    final gap = to - from;
    final length = gap.distance;
    return length <= 0 ? const Offset(1, 0) : gap / length;
  }

  List<Offset> _lineSpotsAlong(
    Rect stone, {
    required Offset centre,
    required int count,
  }) =>
      _spreadAround(centre, count: count, alongY: stone.height >= stone.width);

  List<Offset> _spreadAround(
    Offset centre, {
    required int count,
    required bool alongY,
  }) {
    final spots = <Offset>[];
    final first = -(count - 1) / 2;
    for (var i = 0; i < count; i++) {
      final offset = (first + i) * lineSpacing;
      final spot = alongY
          ? Offset(centre.dx, centre.dy + offset)
          : Offset(centre.dx + offset, centre.dy);
      spots.add(BattleField.clampInto(spot, BattleField.whole));
    }
    return spots;
  }
}
