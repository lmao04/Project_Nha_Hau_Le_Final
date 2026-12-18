import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../army/unit_type.dart';
import '../game/earn_gold_config.dart' show currentCampaign;
import 'attack_shot.dart';
import 'attacker_ai.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'battle_music.dart';
import 'battle_outcome.dart';
import 'battle_reserve.dart';
import 'battle_unit.dart';
import 'defender_ai.dart';
import 'defender_ai_config.dart';
import 'garrison_ai.dart';
import 'garrison_ai_config.dart';
import 'melee_lock.dart';
import 'campaign_ai.dart';
import 'castle_design.dart';
import 'castle_parts.dart';
import 'combat_rules.dart';
import 'deployment_state.dart';
import 'path_finder.dart';
import 'path_grid.dart';
import 'retreat_penalty.dart';
import 'field_unit.dart';
import 'firing_spots.dart';
import 'line_of_sight.dart';
import 'wall_route.dart';
import 'unit_routing.dart';
import 'wall_rules.dart';

class BattleState extends ChangeNotifier {
  BattleState({
    required this.units,
    required this.startingSeconds,
    required this.playerSide,
    Castle? castle,
    int? campaign,
    Random? random,
    Map<BattleRole, List<ReserveUnit>>? reserves,
    Map<BattleRole, Set<int>>? wentIntoBattle,
  }) : castleParts = CastleParts(
         castle ?? BattleField.defenderCastle,
         owner: castleOwner,
       ),
       campaign = campaign ?? currentCampaign,
       _random = random ?? Random(),
       _secondsLeft = startingSeconds.toDouble(),
       _reserves = <BattleRole, List<ReserveUnit>>{
         for (final side in BattleRole.values)
           side: <ReserveUnit>[...?reserves?[side]],
       },
       _wentIntoBattle = <BattleRole, Set<int>>{
         for (final side in BattleRole.values)
           side: <int>{...?wentIntoBattle?[side]},
       } {
    for (final side in BattleRole.values) {
      _startedWithTroops[side] = _troopsOn(side) + _reserves[side]!.length;
    }
  }

  factory BattleState.fromDeployment({
    required DeploymentState player,
    required DeploymentState enemy,
    required int startingSeconds,
    int? campaign,
  }) {
    return BattleState(
      units: <BattleUnit>[..._unitsFrom(player), ..._unitsFrom(enemy)],
      startingSeconds: startingSeconds,
      playerSide: player.role,
      campaign: campaign,
      reserves: <BattleRole, List<ReserveUnit>>{
        player.role: _reserveFrom(player),
        enemy.role: _reserveFrom(enemy),
      },
      wentIntoBattle: <BattleRole, Set<int>>{
        player.role: _wentOutWith(player),
        enemy.role: _wentOutWith(enemy),
      },
    );
  }

  final Map<BattleRole, Set<int>> _wentIntoBattle;

  Set<int> wentIntoBattle(BattleRole side) =>
      Set<int>.unmodifiable(_wentIntoBattle[side]!);

  static Set<int> _wentOutWith(DeploymentState side) => <int>{
    for (final unit in side.deployed) unit.id,
  };

  final List<BattleUnit> units;

  final CastleParts castleParts;

  final int startingSeconds;

  final BattleRole playerSide;

  final int campaign;

  final Random _random;

  final Map<BattleRole, List<ReserveUnit>> _reserves;

  final Map<BattleRole, int> _losses = <BattleRole, int>{
    for (final side in BattleRole.values) side: 0,
  };

  final Map<BattleRole, int> _nextReinforcementAt = <BattleRole, int>{
    for (final side in BattleRole.values) side: lossesPerReinforcement,
  };

  final Map<BattleRole, int> _startedWithTroops = <BattleRole, int>{};

  final List<AttackShot> _shots = <AttackShot>[];

  static const BattleRole castleOwner = BattleRole.defense;

  static const double enemyTapReach = BattleField.unitRadius;

  static const double wallTouchReach = BattleField.unitRadius + 1;

  AttackerAi? get attackerAi => _attackerAi;
  late final AttackerAi? _attackerAi = playerIsAttacking
      ? null
      : AttackerAi(this);

  DefenderAi? get defenderAi => _defenderAi;
  late final DefenderAi? _defenderAi =
      playerIsAttacking && hasDefensiveTactics(campaign)
      ? DefenderAi(this)
      : null;

  GarrisonAi? get garrisonAi => _garrisonAi;
  late final GarrisonAi? _garrisonAi =
      playerIsAttacking && hasThinkingGarrison(campaign)
      ? GarrisonAi(this)
      : null;

  PathFinder get pathFinder => _pathFinder ??= PathFinder(
    field: BattleField.whole,
    parts: castleParts,
    raisedLadders: <RaisedLadder>[
      for (final unit in units)
        if (unit.isRaisedLadder)
          RaisedLadder(at: unit.position, side: unit.side),
    ],
  );
  PathFinder? _pathFinder;

  bool _routeUnitTo(BattleUnit unit, Offset to, {bool noseUpToIt = false}) {
    final route = pathFinder.routeFor(
      type: unit.type,
      side: unit.side,
      from: unit.position,
      to: to,
    );
    followPathRoute(unit, route);
    unit.orderedTo = to;
    final walkTheLastStretch =
        noseUpToIt || (route.isEmpty && unit.position != to);
    if (walkTheLastStretch && unit.target != to) {
      if (unit.target != null) {
        unit.waypoints.add(unit.target!);
      }
      unit.target = to;
    }
    return true;
  }

  LineOfSight get lineOfSight => _lineOfSight ??= LineOfSight(castleParts);
  LineOfSight? _lineOfSight;

  bool hasClearShotAt(BattleUnit shooter, BattleUnit target) =>
      !mustStandStillToFire(shooter.type) ||
      lineOfSight.isClearFor(
        shooterId: shooter.id,
        from: shooter.position,
        to: target.position,
      );

  bool hasClearShotAtPart(BattleUnit shooter, CastlePart part) {
    final stone = castleParts.rectOf(part);
    if (stone == null) {
      return false;
    }
    return !mustStandStillToFire(shooter.type) ||
        lineOfSight.isClearFor(
          shooterId: shooter.id,
          from: shooter.position,
          to: nearestPointOn(stone, shooter.position),
          target: part,
        );
  }

  Offset shootingSpotOn(BattleUnit unit, BattleUnit target) {
    final spots = firingSpotsAround(
      target: target.position,
      from: unit.position,
      standoff: _standoffOn(unit),
      howMany: shootingSpotTries,
    );
    for (final spot in spots) {
      final where = BattleField.clampInto(spot, BattleField.whole);
      if (!rectHoldsPoint(BattleField.whole, spot)) {
        continue;
      }
      final clear = lineOfSight.isClear(from: where, to: target.position);
      if (clear && canRouteTo(unit, where)) {
        return where;
      }
    }
    return BattleField.clampInto(spots.first, BattleField.whole);
  }

  double _standoffOn(BattleUnit unit) {
    final range = attackRangeOf(unit.type);
    return max(
      range.furthest * rangedStandoffFraction,
      range.nearest + BattleField.unitRadius,
    );
  }

  bool canRouteTo(BattleUnit unit, Offset spot) => pathFinder.canReach(
    type: unit.type,
    side: unit.side,
    from: unit.position,
    to: BattleField.clampInto(spot, BattleField.whole),
  );

  void _forgetRoutes() {
    _pathFinder = null;
    _lineOfSight?.invalidate();
    for (final unit in units) {
      if (!unit.hasOrder || !unit.canBeMoved) {
        continue;
      }
      _routeUnitTo(unit, unit.orderedTo ?? unit.target!);
    }
  }

  double get secondsLeft => _secondsLeft;
  double _secondsLeft;

  static const BattleRole attackerSide = BattleRole.offense;

  bool get playerIsAttacking => playerSide == attackerSide;

  bool get playerIsDefending => !playerIsAttacking;

  BattleOutcome get outcome => _outcome;
  BattleOutcome _outcome = BattleOutcome.undecided;

  BattleEndReason get endReason => _endReason;
  BattleEndReason _endReason = BattleEndReason.none;

  bool get playerWon => _outcome.isWonBy(playerSide);

  double get secondsHoldingBase => _secondsHoldingBase;
  double _secondsHoldingBase = 0;

  double get captureSeconds =>
      captureSecondsFor(attackerIsPlayer: playerIsAttacking);

  double get captureProgress =>
      (_secondsHoldingBase / captureSeconds).clamp(0.0, 1.0);

  Rect get baseArea => castleParts.castle.courtyard;

  List<AttackShot> get shots => List<AttackShot>.unmodifiable(_shots);

  List<AttackShot> takeShots() {
    final taken = List<AttackShot>.of(_shots);
    _shots.clear();
    return taken;
  }

  int reserveCountOf(BattleRole side) => _reserves[side]!.length;

  List<ReserveUnit> reserveOf(BattleRole side) =>
      List<ReserveUnit>.unmodifiable(_reserves[side]!);

  int lossesOf(BattleRole side) => _losses[side]!;

  int troopsOn(BattleRole side) => _troopsOn(side);

  int _troopsOn(BattleRole side) => units
      .where((unit) => unit.side == side && unit.isAlive && unit.canFight)
      .length;

  int startedWithTroops(BattleRole side) => _startedWithTroops[side] ?? 0;

  int troopsLeftOf(BattleRole side) => _troopsOn(side) + reserveCountOf(side);

  bool get hasTurnedDesperate => _turnedDesperate;
  bool _turnedDesperate = false;

  void _checkIfDesperate() {
    if (_turnedDesperate) {
      return;
    }
    for (final side in BattleRole.values) {
      if (sideHasTurnedDesperate(
        troopsLeft: troopsLeftOf(side),
        startedWith: startedWithTroops(side),
      )) {
        _turnedDesperate = true;
        return;
      }
    }
  }

  bool isWipedOut(BattleRole side) =>
      (_startedWithTroops[side] ?? 0) > 0 &&
      _troopsOn(side) == 0 &&
      _reserves[side]!.isEmpty;

  int get clockSeconds => _secondsLeft.ceil();

  bool get isPaused => _isPaused;
  bool _isPaused = false;

  bool get isTimeUp => _secondsLeft <= 0;

  bool get isOver => _outcome.isDecided;

  bool get hasRetreated => _hasRetreated;
  bool _hasRetreated = false;

  bool get isStopped => isOver || _hasRetreated;

  BattleUnit? get selectedUnit =>
      _selectedUnitId == null ? null : unitById(_selectedUnitId!);
  int? _selectedUnitId;

  List<BattleUnit> get playerUnits =>
      units.where((unit) => unit.side == playerSide).toList();

  bool isPlayerUnit(BattleUnit unit) => unit.side == playerSide;

  bool isEnemyCastleFor(BattleUnit unit) => unit.side != castleOwner;

  double reactionDelayFor(BattleUnit unit) =>
      isPlayerUnit(unit) ? 0 : reactionDelaySecondsFor(campaign);

  bool isTrainedEnemy(BattleUnit unit) =>
      campaign == campaignWithTrainedEnemy && unit.side != playerSide;

  BattleUnit? unitById(int id) {
    for (final unit in units) {
      if (unit.id == id) {
        return unit;
      }
    }
    return null;
  }

  bool isOnTheField(BattleUnit unit) => units.contains(unit);

  void pause() {
    if (isStopped || _isPaused) {
      return;
    }
    _isPaused = true;
    notifyListeners();
  }

  void resume() {
    if (isStopped || !_isPaused) {
      return;
    }
    _isPaused = false;
    notifyListeners();
  }

  void togglePause() => _isPaused ? resume() : pause();

  bool select(BattleUnit unit) {
    if (isStopped || !isPlayerUnit(unit) || !unit.canBeMoved) {
      return false;
    }
    _selectedUnitId = _selectedUnitId == unit.id ? null : unit.id;
    notifyListeners();
    return true;
  }

  bool orderSelectedTo(Offset point) {
    final unit = selectedUnit;
    if (unit == null) {
      return false;
    }
    return orderAt(unit, point);
  }

  bool orderAt(BattleUnit unit, Offset point) {
    if (canBeOrderedToAttackUnit(unit.type)) {
      final enemy = enemyUnitUnder(point, forUnit: unit);
      if (enemy != null) {
        return orderAttackUnit(unit, enemy);
      }
    }

    final part = castleParts.partUnder(point);

    if (part == null || castleParts.isDestroyed(part)) {
      return orderMove(unit, point);
    }

    if (!isEnemyCastleFor(unit)) {
      return part.isGate
          ? orderMove(unit, point)
          : orderClimbOnto(unit, part, point);
    }

    if (part.isGate) {
      return canAttackGates(unit.type)
          ? orderAttackCastle(unit, part)
          : orderMove(unit, point);
    }

    if (canAttackWalls(unit.type)) {
      return orderAttackCastle(unit, part);
    }
    if (unit.hasLadderToRaise) {
      return orderRaiseLadder(unit, part);
    }
    return orderClimbOnto(unit, part, point);
  }

  bool orderMove(BattleUnit unit, Offset point, {bool byAi = false}) {
    if (!_mayTakeOrders(unit, byAi: byAi)) {
      return false;
    }
    unit.forgetOrders();
    final where = BattleField.clampInto(point, BattleField.whole);

    _routeUnitTo(unit, where);
    notifyListeners();
    return true;
  }

  WallTopLoop wallTopOf(int ring) =>
      WallTopLoop.of(castleParts.castle.rings[ring]);

  bool orderAttackCastle(
    BattleUnit unit,
    CastlePart part, {
    bool byAi = false,
  }) {
    if (!_mayTakeOrders(unit, byAi: byAi)) {
      return false;
    }
    if (!isEnemyCastleFor(unit)) {
      return false;
    }
    if (castleParts.isDestroyed(part) || !canDamage(unit, part)) {
      return false;
    }
    unit.forgetOrders();
    unit.attackTargetId = null;
    unit.attackTargetPart = part;
    unit.secondsUntilNextStrike = 0;
    if (!isPartInRange(unit, part)) {
      _routeUnitTo(unit, _firingSpotFor(unit, part));
    }
    notifyListeners();
    return true;
  }

  bool orderAttackUnit(
    BattleUnit unit,
    BattleUnit target, {
    bool byAi = false,
  }) {
    if (!_mayTakeOrders(unit, byAi: byAi)) {
      return false;
    }
    if (!canBeOrderedToAttackUnit(unit.type) || !unit.canFight) {
      return false;
    }
    if (target.side == unit.side ||
        target.isDestroyed ||
        !target.canBeTargeted) {
      return false;
    }

    unit.forgetOrders();
    unit.attackTargetId = null;
    unit.orderedUnitId = target.id;
    unit.secondsUntilNextStrike = 0;
    if (!unit.canReach(target) || !hasClearShotAt(unit, target)) {
      final spot = shootingSpotOn(unit, target);
      _routeUnitTo(unit, spot);
    }
    notifyListeners();
    return true;
  }

  BattleUnit? enemyUnitUnder(Offset point, {required BattleUnit forUnit}) {
    BattleUnit? nearest;
    var nearestDistance = double.infinity;
    for (final other in units) {
      if (other.side == forUnit.side ||
          other.isDestroyed ||
          !other.canBeTargeted) {
        continue;
      }
      final distance = (other.position - point).distance;
      if (distance <= enemyTapReach && distance < nearestDistance) {
        nearest = other;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  CastlePart? _structureWithinRangeOf(BattleUnit unit) {
    if (!isEnemyCastleFor(unit)) {
      return null;
    }
    CastlePart? nearest;
    var nearestDistance = double.infinity;
    for (final part in castleParts.all) {
      if (castleParts.isDestroyed(part) || !canDamage(unit, part)) {
        continue;
      }
      final stone = castleParts.rectOf(part);
      if (stone == null || !isPartInRange(unit, part)) {
        continue;
      }
      if (!hasClearShotAtPart(unit, part)) {
        continue;
      }
      final distance = distanceToRect(stone, unit.position);
      if (distance < nearestDistance) {
        nearest = part;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  bool orderClimbOnto(
    BattleUnit unit,
    CastlePart wall,
    Offset spot, {
    bool byAi = false,
  }) {
    if (!_mayTakeOrders(unit, byAi: byAi)) {
      return false;
    }
    unit.forgetOrders();
    final where = BattleField.clampInto(spot, BattleField.whole);

    _routeUnitTo(unit, where);
    notifyListeners();
    return true;
  }

  bool orderRaiseLadder(BattleUnit unit, CastlePart wall, {bool byAi = false}) {
    if (!_mayTakeOrders(unit, byAi: byAi)) {
      return false;
    }
    if (!isEnemyCastleFor(unit)) {
      return false;
    }
    if (!unit.hasLadderToRaise || !wall.isWall) {
      return false;
    }
    if (castleParts.rectOf(wall) == null || castleParts.isDestroyed(wall)) {
      return false;
    }
    unit.forgetOrders();
    unit.scalingWall = wall;
    unit.secondsLeftScaling = ladderScalingSeconds;
    if (!isAgainst(unit, wall)) {
      final spot = _besideWall(
        wall,
        along: unit.position,
        from: unit.position,
        clearance: BattleField.unitRadius / 2,
      );
      _routeUnitTo(unit, spot, noseUpToIt: true);
    }
    notifyListeners();
    return true;
  }

  bool stopSelected() {
    final unit = selectedUnit;
    if (unit == null) {
      return false;
    }
    return stopUnit(unit);
  }

  bool _mayTakeOrders(BattleUnit unit, {required bool byAi}) {
    if (isStopped || !unit.canBeMoved) {
      return false;
    }
    return byAi ? unit.side != playerSide : isPlayerUnit(unit);
  }

  bool stopUnit(BattleUnit unit, {bool byAi = false}) {
    if (!_mayTakeOrders(unit, byAi: byAi)) {
      return false;
    }
    unit.forgetOrders();
    notifyListeners();
    return true;
  }

  LadderAction ladderActionFor(BattleUnit? unit) {
    if (unit == null || isStopped || !isPlayerUnit(unit)) {
      return LadderAction.none;
    }
    if (!unit.type.canCarryLadder) {
      return LadderAction.none;
    }
    if (unit.hasLadderToRaise) {
      return LadderAction.putDown;
    }
    return ladderWithinReachOf(unit) == null
        ? LadderAction.none
        : LadderAction.pickUp;
  }

  BattleUnit? ladderWithinReachOf(BattleUnit unit) {
    BattleUnit? nearest;
    var nearestDistance = double.infinity;
    for (final other in units) {
      if (!other.isUnraisedLadder || other.side != unit.side) {
        continue;
      }
      final away = (other.position - unit.position).distance;
      if (away <= ladderPickUpReach && away < nearestDistance) {
        nearest = other;
        nearestDistance = away;
      }
    }
    return nearest;
  }

  bool pickUpLadder(BattleUnit unit) {
    if (ladderActionFor(unit) != LadderAction.pickUp) {
      return false;
    }
    final ladder = ladderWithinReachOf(unit)!;
    units.remove(ladder);
    _forgetTheUnit(ladder);
    unit.laddersCarried++;
    notifyListeners();
    return true;
  }

  void _forgetTheUnit(BattleUnit gone) {
    if (_selectedUnitId == gone.id) {
      _selectedUnitId = null;
    }
    for (final unit in units) {
      if (unit.attackTargetId == gone.id) {
        unit.attackTargetId = null;
      }
      if (unit.orderedUnitId == gone.id) {
        unit.orderedUnitId = null;
      }
    }
  }

  bool putDownLadder(BattleUnit unit) {
    if (ladderActionFor(unit) != LadderAction.putDown) {
      return false;
    }
    unit.laddersCarried--;
    units.add(
      BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.ladder,
        side: unit.side,
        position: unit.position,
        isFixedInPlace: true,
      ),
    );
    notifyListeners();
    return true;
  }

  bool useLadderAction(BattleUnit unit) {
    switch (ladderActionFor(unit)) {
      case LadderAction.pickUp:
        return pickUpLadder(unit);
      case LadderAction.putDown:
        return putDownLadder(unit);
      case LadderAction.none:
        return false;
    }
  }

  bool canDamage(BattleUnit unit, CastlePart part) =>
      part.isWall ? canAttackWalls(unit.type) : canAttackGates(unit.type);

  bool isPartInRange(BattleUnit unit, CastlePart part) {
    final stone = castleParts.rectOf(part);
    if (stone == null) {
      return false;
    }
    return isWithinAttackRange(unit.type, distanceToRect(stone, unit.position));
  }

  bool isAgainst(BattleUnit unit, CastlePart wall) =>
      castleParts.wallSectionAgainst(unit.position, wallTouchReach) == wall;

  Offset? climbingPointFor(BattleUnit unit, CastlePart wall) {
    if (!canClimbWallRule(unit.type) || !wall.isWall) {
      return null;
    }
    final castle = castleParts.castle;
    if (wall.ring < 0 || wall.ring >= castle.rings.length) {
      return null;
    }

    Offset? nearest;
    var nearestDistance = double.infinity;
    void consider(Offset spot) {
      final away = (spot - unit.position).distance;
      if (away < nearestDistance) {
        nearest = spot;
        nearestDistance = away;
      }
    }

    final ring = castle.rings[wall.ring];
    final isInsideAlready =
        unit.side == castleOwner ||
        rectHoldsPoint(ring.interior, unit.position);
    if (isInsideAlready) {
      for (final stairway in ring.stairways) {
        consider(stairway.centre);
      }
    }

    for (final other in units) {
      if (!other.isRaisedLadder || other.side != unit.side) {
        continue;
      }
      if (castleParts.wallSectionAgainst(other.position, wallTouchReach) ==
          wall) {
        consider(other.position);
      }
    }
    return nearest;
  }

  Offset _firingSpotFor(BattleUnit unit, CastlePart part) {
    final stone = castleParts.rectOf(part)!;
    final range = attackRangeOf(unit.type);
    final wanted = max(
      (range.nearest + range.furthest) / 2,
      BattleField.unitRadius + 2,
    );
    return _outFrom(
      stone,
      along: unit.position,
      from: unit.position,
      clearance: wanted,
    );
  }

  Offset _besideWall(
    CastlePart wall, {
    required Offset along,
    required Offset from,
    required double clearance,
  }) => _outFrom(
    castleParts.rectOf(wall)!,
    along: along,
    from: from,
    clearance: clearance,
  );

  Offset _outFrom(
    Rect stone, {
    required Offset along,
    required Offset from,
    required double clearance,
  }) {
    final touching = nearestPointOn(stone, along);
    return BattleField.clampInto(
      touching + _awayFrom(stone, from) * clearance,
      BattleField.whole,
    );
  }

  Offset _awayFrom(Rect stone, Offset point) {
    final touching = nearestPointOn(stone, point);
    final away = point - touching;
    if (away.distance > 0.001) {
      return away / away.distance;
    }

    final toWest = point.dx - stone.left;
    final toEast = stone.right - point.dx;
    final toNorth = point.dy - stone.top;
    final toSouth = stone.bottom - point.dy;
    final least = <double>[toWest, toEast, toNorth, toSouth].reduce(min);
    if (least == toWest) {
      return const Offset(-1, 0);
    }
    if (least == toEast) {
      return const Offset(1, 0);
    }
    if (least == toNorth) {
      return const Offset(0, -1);
    }
    return const Offset(0, 1);
  }

  void tick(double dt) {
    if (_isPaused || isStopped || dt <= 0) {
      return;
    }
    final shownBefore = clockSeconds;

    _shots.clear();

    final seconds = min(dt, _secondsLeft);
    _secondsLeft -= seconds;
    _attackerAi?.takeTurn();
    _defenderAi?.takeTurn();
    _garrisonAi?.takeTurn(seconds);
    for (final unit in units) {
      _move(unit, seconds);
    }
    final anyLadderRaised = _raiseLadders(seconds);
    final anythingChanged = _fight(seconds);
    final captureChanged = _holdTheBase(seconds);
    _judge();
    if (isOver) {
      _selectedUnitId = null;
    }

    if (clockSeconds != shownBefore ||
        isOver ||
        anythingChanged ||
        anyLadderRaised ||
        captureChanged) {
      notifyListeners();
    }
  }

  bool _holdTheBase(double seconds) {
    final holding = units.any(
      (unit) =>
          unit.side == attackerSide &&
          unit.isAlive &&
          unit.canFight &&
          rectHoldsPoint(baseArea, unit.position),
    );

    if (!holding) {
      final wasHolding = _secondsHoldingBase > 0;
      _secondsHoldingBase = 0;
      return wasHolding;
    }

    final shownBefore = _secondsHoldingBase.floor();
    _secondsHoldingBase += seconds;
    return _secondsHoldingBase.floor() != shownBefore;
  }

  void _judge() {
    if (isOver) {
      return;
    }
    if (isWipedOut(BattleRole.defense)) {
      _endWith(BattleOutcome.attackerWon, BattleEndReason.armyDestroyed);
      return;
    }
    if (isWipedOut(BattleRole.offense)) {
      _endWith(BattleOutcome.defenderWon, BattleEndReason.armyDestroyed);
      return;
    }
    if (_secondsHoldingBase >= captureSeconds) {
      _endWith(BattleOutcome.attackerWon, BattleEndReason.baseCaptured);
      return;
    }
    if (isTimeUp) {
      _endWith(BattleOutcome.defenderWon, BattleEndReason.timeRanOut);
    }
  }

  void _endWith(BattleOutcome outcome, BattleEndReason reason) {
    _outcome = outcome;
    _endReason = reason;
  }

  RetreatLosses retreat() {
    if (isStopped) {
      return RetreatLosses.none;
    }
    _hasRetreated = true;

    final troops = playerUnits.where((unit) => unit.canFight).toList();

    final smallArmy = isSmallArmyRetreat(troops.length);
    final hurt = smallArmy ? troops : unitsCaughtByRetreat(troops, _random);

    var destroyed = 0;
    for (final unit in hurt) {
      final wasDestroyed = smallArmy
          ? applySmallArmyRetreatTo(unit)
          : applyRetreatTo(unit);
      if (!wasDestroyed) {
        continue;
      }
      destroyed++;
      units.remove(unit);
      _losses[unit.side] = _losses[unit.side]! + 1;
    }
    for (final unit in units) {
      final striking = unit.attackTargetId;
      if (striking != null && unitById(striking) == null) {
        unit.attackTargetId = null;
      }
    }
    _selectedUnitId = null;
    notifyListeners();

    return RetreatLosses(
      caught: hurt.length,
      destroyed: destroyed,
      hurt: hurt.length - destroyed,
    );
  }

  bool _bringOnReinforcements(BattleRole side) {
    var arrived = false;
    while (_losses[side]! >= _nextReinforcementAt[side]!) {
      _nextReinforcementAt[side] =
          _nextReinforcementAt[side]! + lossesPerReinforcement;
      for (var i = 0; i < unitsPerReinforcement; i++) {
        if (_callUpOne(side)) {
          arrived = true;
        }
      }
    }
    return arrived;
  }

  bool _callUpOne(BattleRole side) {
    final waiting = _reserves[side]!;
    final enemySide = side == BattleRole.offense
        ? BattleRole.defense
        : BattleRole.offense;

    final chosen = pickNextReserve(
      waiting: waiting,
      enemyOnField: units
          .where((unit) => unit.side == enemySide && unit.canFight)
          .map((unit) => unit.type),
      pickCounters: side != playerSide,
      random: _random,
    );
    if (chosen == null) {
      return false;
    }

    waiting.remove(chosen);
    _wentIntoBattle[side]!.add(chosen.id);
    units.add(
      BattleUnit(
        id: chosen.id,
        type: chosen.type,
        side: side,
        position: reserveSpawnSpot(
          side,
          castle: castleParts.castle,
          taken: units.map((unit) => unit.position),
        ),
        health: chosen.healthPercent.toDouble(),
      ),
    );
    _checkIfDesperate();
    return true;
  }

  bool _fight(double seconds) {
    var changed = false;
    for (final unit in units) {
      if (unit.isDestroyed || !unit.canFight) {
        continue;
      }
      if (autoAttacksStructures(unit.type) &&
          !unit.isAttackingCastle &&
          !unit.hasUnitOrder) {
        unit.attackTargetPart = _structureWithinRangeOf(unit);
      }
      if (unit.isAttackingCastle) {
        changed = _batterCastle(unit, seconds) || changed;
        continue;
      }
      _strikeEnemies(unit, seconds);
    }
    return _clearAwayTheDestroyed() || changed;
  }

  bool _batterCastle(BattleUnit unit, double seconds) {
    final part = unit.attackTargetPart!;
    if (castleParts.isDestroyed(part) || !canDamage(unit, part)) {
      unit.attackTargetPart = null;
      return false;
    }
    if (!isPartInRange(unit, part) || !unit.canFireNow) {
      unit.secondsUntilNextStrike = 0;
      return false;
    }
    if (!hasClearShotAtPart(unit, part)) {
      unit.attackTargetPart = null;
      unit.secondsUntilNextStrike = 0;
      return false;
    }

    final waitBetween = part.isWall ? wallAttackRateFor(unit.type) : attackRate;
    unit.secondsUntilNextStrike -= seconds;
    var fell = false;
    final stone = castleParts.rectOf(part)!;
    while (unit.secondsUntilNextStrike < 0 && castleParts.isIntact(part)) {
      _shots.add(
        AttackShot(
          by: unit.type,
          from: unit.position,
          to: nearestPointOn(stone, unit.position),
        ),
      );
      fell = _hitCastleOnce(unit, part) || fell;
      unit.secondsUntilNextStrike += waitBetween;
    }
    if (unit.secondsUntilNextStrike < 0) {
      unit.secondsUntilNextStrike = 0;
    }
    if (fell) {
      _afterPartFell(part);
    }
    return fell;
  }

  bool _hitCastleOnce(BattleUnit unit, CastlePart part) {
    final missed = _misses(
      missChanceAgainstStructure(
        unit.type,
        isTrainedEnemy: isTrainedEnemy(unit),
      ),
    );
    if (missed) {
      return false;
    }
    if (part.isWall) {
      return castleParts.hitWall(part);
    }
    return castleParts.damageGate(part, gateDamageFrom(unit.type));
  }

  void _strikeEnemies(BattleUnit unit, double seconds) {
    if (!unit.canFireNow) {
      unit.attackTargetId = null;
      unit.secondsUntilNextStrike = 0;
      return;
    }

    final target = _targetFor(unit);
    if (target == null) {
      unit.attackTargetId = null;
      unit.secondsUntilNextStrike = 0;
      return;
    }

    if (unit.attackTargetId != target.id) {
      unit.secondsUntilNextStrike = max(
        unit.secondsUntilNextStrike,
        reactionDelayFor(unit),
      );
    }
    unit.attackTargetId = target.id;
    unit.secondsUntilNextStrike -= seconds;

    while (unit.secondsUntilNextStrike < 0 && target.isAlive) {
      _shots.add(
        AttackShot(by: unit.type, from: unit.position, to: target.position),
      );
      final missed = _misses(
        missChanceAgainstUnit(
          unit.type,
          target.type,
          isTrainedEnemy: isTrainedEnemy(unit),
        ),
      );
      if (!missed) {
        target.takeAttackDamage(unit.damageTo(target));
      }
      unit.secondsUntilNextStrike += attackRate;
    }

    if (unit.secondsUntilNextStrike < 0) {
      unit.secondsUntilNextStrike = 0;
    }
  }

  bool _misses(double chance) => chance > 0 && _random.nextDouble() < chance;

  BattleUnit? _targetFor(BattleUnit unit) {
    final ordered = unit.orderedUnitId == null
        ? null
        : unitById(unit.orderedUnitId!);
    if (ordered != null) {
      return _canBeStruckBy(unit, ordered) ? ordered : null;
    }

    if (!autoAttacksUnits(unit.type)) {
      return null;
    }

    final wasStriking = unit.attackTargetId == null
        ? null
        : unitById(unit.attackTargetId!);
    if (wasStriking != null && _canBeStruckBy(unit, wasStriking)) {
      return wasStriking;
    }

    BattleUnit? nearest;
    var nearestDistance = double.infinity;
    for (final other in units) {
      if (!_canBeStruckBy(unit, other)) {
        continue;
      }
      final distance = (other.position - unit.position).distance;
      if (distance < nearestDistance) {
        nearest = other;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  bool _canBeStruckBy(BattleUnit attacker, BattleUnit other) =>
      other.side != attacker.side &&
      other.isAlive &&
      other.canBeTargeted &&
      attacker.canReach(other) &&
      hasClearShotAt(attacker, other);

  bool _clearAwayTheDestroyed() {
    final destroyed = units.where((unit) => unit.isDestroyed).toList();
    if (destroyed.isEmpty) {
      return false;
    }

    for (final dead in destroyed) {
      units.remove(dead);
      if (dead.canFight) {
        _losses[dead.side] = _losses[dead.side]! + 1;
      }
      if (_selectedUnitId == dead.id) {
        _selectedUnitId = null;
      }
    }
    for (final unit in units) {
      final striking = unit.attackTargetId;
      if (striking != null && unitById(striking) == null) {
        unit.attackTargetId = null;
      }
      final ordered = unit.orderedUnitId;
      if (ordered != null && unitById(ordered) == null) {
        unit.orderedUnitId = null;
      }
    }
    for (final side in BattleRole.values) {
      _bringOnReinforcements(side);
    }
    _checkIfDesperate();
    return true;
  }

  bool _raiseLadders(double seconds) {
    var anyRaised = false;
    for (final unit in <BattleUnit>[...units]) {
      if (unit.isDestroyed || !unit.isScaling) {
        continue;
      }
      final wall = unit.scalingWall!;
      if (!unit.hasLadderToRaise || castleParts.isDestroyed(wall)) {
        unit.stopScaling();
        continue;
      }
      if (!isAgainst(unit, wall)) {
        continue;
      }
      unit.secondsLeftScaling = unit.secondsLeftScaling! - seconds;
      if (unit.secondsLeftScaling! <= 0) {
        _raiseLadder(unit);
        anyRaised = true;
      }
    }
    return anyRaised;
  }

  void _raiseLadder(BattleUnit carrier) {
    carrier.laddersCarried--;
    carrier.stopScaling();
    units.add(
      BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.ladder,
        side: carrier.side,
        position: carrier.position,
        isFixedInPlace: true,
        isRaisedLadder: true,
      ),
    );
    _forgetRoutes();
  }

  bool destroyCastlePart(CastlePart part) {
    if (isStopped || !castleParts.destroy(part)) {
      return false;
    }
    _afterPartFell(part);
    _clearAwayTheDestroyed();
    notifyListeners();
    return true;
  }

  void _afterPartFell(CastlePart part) {
    final rubble = castleParts.rectOf(part)!;
    for (final unit in units) {
      if (rectHoldsPoint(rubble, unit.position)) {
        unit.takeCollapseDamage();
      }
    }
    for (final unit in units) {
      if (unit.attackTargetPart == part) {
        unit.attackTargetPart = null;
      }
      if (unit.scalingWall == part) {
        unit.stopScaling();
      }
    }
    _forgetRoutes();
  }

  List<Offset> meleeCloudsAround(BattleUnit unit) {
    final clouds = <Offset>[];
    if (unit.isDestroyed) {
      return clouds;
    }
    for (final other in units) {
      if (other.side == unit.side || other.isDestroyed) {
        continue;
      }
      if (_isMeleeBetween(unit, other)) {
        clouds.add(cloudBetween(unit.position, other.position));
      }
    }
    return clouds;
  }

  bool _isMeleeBetween(BattleUnit unit, BattleUnit other) =>
      _isStrikingInMelee(unit, other) || _isStrikingInMelee(other, unit);

  bool _isStrikingInMelee(BattleUnit striker, BattleUnit target) {
    if (striker.attackTargetId != target.id || !striker.canFight) {
      return false;
    }
    if (striker.isAttackingCastle) {
      return false;
    }
    if (!striker.canReach(target)) {
      return false;
    }
    final away = (target.position - striker.position).distance;
    return combatEffectFor(striker.type, away) == CombatEffect.cloud;
  }

  Offset? breakOffDirectionFor(BattleUnit unit) {
    final clouds = meleeCloudsAround(unit);
    return clouds.isEmpty ? null : breakOffDirection(unit.position, clouds);
  }

  bool isInMelee(BattleUnit unit) => meleeCloudsAround(unit).isNotEmpty;

  Offset? _headingOf(BattleUnit unit) {
    final leg = unit.waypoints.isNotEmpty ? unit.waypoints.first : unit.target;
    if (leg == null) {
      return null;
    }
    final towards = leg - unit.position;
    return towards.distance <= 0 ? null : towards;
  }

  bool isHeldByMelee(BattleUnit unit) {
    final away = breakOffDirectionFor(unit);
    if (away == null) {
      return false;
    }
    final heading = _headingOf(unit);
    if (heading == null) {
      return false;
    }
    return !breaksOffTheMelee(away, heading);
  }

  void _move(BattleUnit unit, double seconds) {
    if (!unit.canBeMoved) {
      return;
    }
    if (isHeldByMelee(unit)) {
      unit.secondsWithoutProgress = 0;
      return;
    }
    final startedAt = unit.position;
    final wasWalking = unit.hasOrder;
    _walk(unit, seconds);

    if (!wasWalking) {
      return;
    }
    unit.secondsWithoutProgress = secondsStuckAfterMoving(
      unit,
      startedAt,
      seconds,
    );
    if (hasGivenUpWalking(unit)) {
      unit.stopWalking();
      notifyListeners();
    }
  }

  void _walk(BattleUnit unit, double seconds) {
    var strideLeft = unit.speed * seconds;

    while (strideLeft > 0) {
      final leg = unit.waypoints.isNotEmpty
          ? unit.waypoints.first
          : unit.target;
      if (leg == null) {
        return;
      }

      final toLeg = leg - unit.position;
      final distance = toLeg.distance;
      if (distance <= 0) {
        _finishLeg(unit);
        continue;
      }

      final step = min(strideLeft, distance);
      final next = BattleField.clampInto(
        unit.position + toLeg * (step / distance),
        BattleField.whole,
      );

      final stoppedAt = stopBeforeCastle(unit, unit.position, next);
      if (stoppedAt != null) {
        unit.position = stoppedAt;
        unit.stopWalking();
        return;
      }

      unit.position = next;
      strideLeft -= step;
      if (step >= distance) {
        _finishLeg(unit);
      }
    }
  }

  Offset? stopBeforeCastle(BattleUnit unit, Offset from, Offset to) {
    if (unit.isClimbing) {
      return null;
    }

    Offset? stopAt;
    var earliest = double.infinity;
    for (final bar in castleParts.barsAgainst(unit.side)) {
      final blocked = bar.inflate(BattleField.unitRadius);
      if (rectStrictlyHolds(blocked, from)) {
        continue;
      }
      final along = entryFractionInto(blocked, from, to);
      if (along != null && along < earliest) {
        earliest = along;
        stopAt = from + (to - from) * along;
      }
    }
    return stopAt;
  }

  void _finishLeg(BattleUnit unit) {
    if (unit.waypoints.isNotEmpty) {
      unit.waypoints.removeAt(0);
      return;
    }
    unit.target = null;
    unit.isClimbing = false;
  }

  static List<ReserveUnit> _reserveFrom(DeploymentState side) {
    return <ReserveUnit>[
      for (final unit in side.reserve)
        if (unit.type != UnitType.ladder)
          ReserveUnit(
            id: unit.id,
            type: unit.type,
            healthPercent: unit.healthPercent,
          ),
    ];
  }

  static List<BattleUnit> _unitsFrom(DeploymentState side) {
    return <BattleUnit>[
      for (final unit in side.deployed)
        if (unit.type != UnitType.ladder && unit.position != null)
          BattleUnit(
            id: unit.id,
            type: unit.type,
            side: side.role,
            position: unit.position!,
            laddersCarried: side.laddersCarriedBy(unit).length,
            health: unit.healthPercent.toDouble(),
          ),
    ];
  }
}
