import 'dart:ui';

import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import 'attacker_ai_config.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'battle_setup.dart';
import 'battle_state.dart';
import 'battle_unit.dart';
import 'castle_design.dart';
import 'castle_parts.dart';
import 'defender_ai_config.dart';
import 'defender_tactics.dart';
import 'wall_posts.dart';
import 'siege_tactics.dart';

class DefenderAi {
  DefenderAi(this.battle);

  final BattleState battle;

  static const BattleRole side = BattleState.castleOwner;

  Set<CastlePart> get abandonedWalls =>
      Set<CastlePart>.unmodifiable(_abandoned);
  final Set<CastlePart> _abandoned = <CastlePart>{};

  bool get onagerIsOutside =>
      _myOnagers.any((onager) => !_isInsideTheCastle(onager));

  CastlePart? get leavingBy => _leavingBy;
  CastlePart? _leavingBy;

  void takeTurn() {
    if (battle.isStopped) {
      return;
    }
    _claimed.clear();
    _forgetTheFallen();
    _noteTheFailingWalls();
    _comeOffTheFailingWalls();
    _holdTheBreaches();
    _runTheSortie();
    _runTheFlank();
    _manTheOuterWall();
    _workTheOnager();
  }

  final Set<int> _claimed = <int>{};

  List<BattleUnit> _claim(Iterable<BattleUnit> units) {
    final taken = units.toList();
    _claimed.addAll(taken.map((unit) => unit.id));
    return taken;
  }

  List<BattleUnit> get _spare =>
      _myTroops.where((unit) => !_claimed.contains(unit.id)).toList();

  List<BattleUnit> get _spareMelee => _spare
      .where(
        (unit) =>
            unit.type == UnitType.infantry || unit.type == UnitType.cavalry,
      )
      .toList();

  void _forgetTheFallen() {
    for (final group in <Set<int>>[_holdLine, _sortieGroup, _flankGroup]) {
      group.removeWhere((id) => battle.unitById(id) == null);
    }
  }

  List<BattleUnit> _standing(Set<int> group) => <BattleUnit>[
    for (final id in group)
      if (battle.unitById(id) case final BattleUnit unit) unit,
  ];

  bool _isFitToGoOut(BattleUnit unit) =>
      unit.health > fullHealth * sortieFitFraction;

  BattleUnit? _fittestSpare(UnitType type) =>
      _fittestOf(_spare.where((unit) => unit.type == type));

  BattleUnit? _fittestOf(Iterable<BattleUnit> units) {
    final fit = units.where(_isFitToGoOut).toList()
      ..sort((a, b) => b.health.compareTo(a.health));
    return fit.firstOrNull;
  }

  BattleUnit? _archerForASortie() =>
      _fittestSpare(UnitType.archer) ??
      _fittestOf(
        _myTroops.where(
          (unit) =>
              unit.type == UnitType.archer &&
              _courtyardArchers.contains(unit.id),
        ),
      );

  void _noteTheFailingWalls() {
    final parts = battle.castleParts;
    for (final wall in parts.wallSections) {
      if (_abandoned.contains(wall)) {
        continue;
      }
      if (parts.isDestroyed(wall) ||
          parts.strengthLeftOf(wall) <= wallAbandonFraction) {
        _abandoned.add(wall);
      }
    }
  }

  void _comeOffTheFailingWalls() {
    final parts = battle.castleParts;
    for (final unit in _myTroops) {
      final under = parts.partUnder(unit.position);
      if (under == null || !under.isWall || !_abandoned.contains(under)) {
        continue;
      }
      if (unit.hasOrder) {
        continue;
      }
      final spot = _safeSpotOffOf(under, unit);
      if (spot != null) {
        battle.orderMove(unit, spot, byAi: true);
      }
    }
  }

  Offset? _safeSpotOffOf(CastlePart wall, BattleUnit unit) {
    final parts = battle.castleParts;
    final stone = parts.rectOf(wall);
    final inside = _bailey;
    if (stone == null || inside == null) {
      return null;
    }
    final inwards = stepAwayFrom(here: inside.center, threat: stone.center);
    final from = nearestPointOn(stone, unit.position);
    return BattleField.clampInto(
      from + inwards * safeDistanceFromAFailingWall,
      inside,
    );
  }

  void _manTheOuterWall() {
    final wall = _frontWall;
    if (wall == null || _abandoned.contains(wall)) {
      return;
    }
    if (battle.castleParts.all.any(battle.castleParts.isDestroyed)) {
      return;
    }
    final stone = battle.castleParts.rectOf(wall);
    if (stone == null) {
      return;
    }
    final archers = _spare
        .where((unit) => unit.type == UnitType.archer)
        .toList();
    if (archers.isEmpty) {
      return;
    }

    final onDuty = archers.take(wallArcherCapacity).toList()
      ..sort((a, b) => a.position.dy.compareTo(b.position.dy));
    final posts = postsAlongWall(
      parts: battle.castleParts,
      wall: wall,
      stone: stone,
      howMany: onDuty.length,
      endGap: wallArcherEndGap,
    );

    for (var i = 0; i < onDuty.length; i++) {
      final archer = onDuty[i];
      final post = posts[i];
      if (_hasEnemyInReach(archer) || archer.hasOrder) {
        continue;
      }
      if ((archer.position - post).distance <= BattleField.unitRadius) {
        continue;
      }
      battle.orderClimbOnto(archer, wall, post, byAi: true);
    }
  }

  void _workTheOnager() {
    for (final onager in _myOnagers.where(
      (unit) => !_claimed.contains(unit.id),
    )) {
      if (_isInsideTheCastle(onager)) {
        _sendItOutOrWait(onager);
      } else {
        _fightFromOutside(onager);
      }
    }
  }

  void _sendItOutOrWait(BattleUnit onager) {
    if (onager.hasUnitOrder) {
      battle.stopUnit(onager, byAi: true);
    }
    if (_enemiesOutsideTheWalls.isEmpty) {
      _leavingBy = null;
      return;
    }
    final gate = _nextGateOutFor(onager);
    _leavingBy = gate;
    if (gate == null) {
      return;
    }
    if (onager.hasOrder) {
      return;
    }
    final spot = _wayThrough(onager, gate);
    if (spot != null) {
      battle.orderMove(onager, spot, byAi: true);
    }
  }

  CastlePart? _nextGateOutFor(BattleUnit unit, {CastlePart? avoiding}) {
    final rings = battle.castleParts.castle.rings;
    for (var ring = rings.length - 1; ring >= 0; ring--) {
      if (!rectHoldsPoint(rings[ring].interior, unit.position)) {
        continue;
      }
      return _quietGateOf(ring, unit, avoiding: avoiding);
    }
    return null;
  }

  CastlePart? _quietGateOf(int ring, BattleUnit unit, {CastlePart? avoiding}) {
    final parts = battle.castleParts;
    CastlePart? best;
    var bestAway = double.infinity;
    for (final gate in parts.gates) {
      if (gate.ring != ring || gate == avoiding) {
        continue;
      }
      final stone = parts.rectOf(gate);
      if (stone == null || _isWatched(stone)) {
        continue;
      }
      if (!_canGetTo(unit, gate)) {
        continue;
      }
      final away = distanceToRect(stone, unit.position);
      if (away < bestAway) {
        best = gate;
        bestAway = away;
      }
    }
    return best;
  }

  bool _canGetTo(BattleUnit unit, CastlePart gate) {
    final stone = battle.castleParts.rectOf(gate);
    return stone != null && battle.canRouteTo(unit, stone.center);
  }

  bool _isWatched(Rect stone) => _playerTroops.any(
    (enemy) => distanceToRect(stone, enemy.position) <= gateWatchedReach,
  );

  Offset? _wayThrough(BattleUnit unit, CastlePart gate) {
    final parts = battle.castleParts;
    final stone = parts.rectOf(gate);
    if (stone == null) {
      return null;
    }
    final outwards = stepAwayFrom(
      here: stone.center,
      threat: parts.castle.footprint.center,
    );
    final through = _isInsideTheCastle(unit) ? outwards : -outwards;
    return BattleField.clampInto(
      stone.center + through * gateExitClearance,
      BattleField.whole,
    );
  }

  void _fightFromOutside(BattleUnit onager) {
    _leavingBy = null;

    final threat = _nearestTo(onager, _playerTroopsWithinThreatRange(onager));
    if (threat != null) {
      battle.orderMove(
        onager,
        BattleField.clampInto(
          retreatSpot(
            here: onager.position,
            threat: threat.position,
            distance: onagerRetreatDistance,
          ),
          BattleField.whole,
        ),
        byAi: true,
      );
      return;
    }

    final target = _nearestTo(onager, _enemiesOutsideTheWalls);
    if (target == null) {
      if (onager.hasUnitOrder) {
        battle.stopUnit(onager, byAi: true);
      }
      return;
    }

    final reach = aiFiringRangeOf(onager.type);
    final away = (target.position - onager.position).distance;
    final band = attackRangeOf(onager.type);
    if (band.reaches(away)) {
      if (onager.orderedUnitId != target.id) {
        battle.orderAttackUnit(onager, target, byAi: true);
      }
      return;
    }
    if (onager.hasOrder) {
      return;
    }
    final towards = stepAwayFrom(
      here: onager.position,
      threat: target.position,
    );
    battle.orderMove(
      onager,
      BattleField.clampInto(
        target.position + towards * reach,
        BattleField.whole,
      ),
      byAi: true,
    );
  }

  CastlePart? get breachHeld => _breachHeld;
  CastlePart? _breachHeld;

  Set<int> get holdLine => Set<int>.unmodifiable(_holdLine);
  final Set<int> _holdLine = <int>{};

  bool get isBolstering => _isBolstering;
  bool _isBolstering = false;

  void _holdTheBreaches() {
    final charged = _breachUnderAttack();
    _breachHeld = charged;
    if (charged == null) {
      _holdLine.clear();
      _isBolstering = false;
    }

    final inside = _bailey;
    if (inside == null) {
      return;
    }

    if (charged != null) {
      final stone = battle.castleParts.rectOf(charged);
      if (stone != null) {
        _fillTheLine(
          stone.center,
          stepTowards(from: stone.center, to: inside.center),
          _chargersAt(charged),
        );
      }
    }

    final cover = charged ?? _breachNearestThePlayer();
    _archerBreach = cover;
    if (cover == null) {
      _wallArchers.clear();
      _courtyardArchers.clear();
      return;
    }
    final stone = battle.castleParts.rectOf(cover);
    if (stone == null) {
      return;
    }
    _postTheBreachArchers(
      cover,
      stone.center,
      stepTowards(from: stone.center, to: inside.center),
    );
  }

  CastlePart? get archerBreach => _archerBreach;
  CastlePart? _archerBreach;

  CastlePart? _breachNearestThePlayer() {
    final parts = battle.castleParts;
    final enemies = _playerTroops;
    if (enemies.isEmpty) {
      return null;
    }
    CastlePart? nearest;
    var nearestAway = double.infinity;
    for (final part in parts.all) {
      if (!parts.isDestroyed(part)) {
        continue;
      }
      final stone = parts.rectOf(part);
      if (stone == null) {
        continue;
      }
      final away = enemies
          .map((enemy) => distanceToRect(stone, enemy.position))
          .reduce((a, b) => a < b ? a : b);
      final better =
          away < nearestAway ||
          (away == nearestAway && nearest != null && part.ring < nearest.ring);
      if (better) {
        nearest = part;
        nearestAway = away;
      }
    }
    return nearest;
  }

  void _fillTheLine(Offset middle, Offset inwards, List<BattleUnit> chargers) {
    final onTheLine = _claim(
      _spareMelee.where((unit) => _holdLine.contains(unit.id)),
    );

    final counting = <UnitType, int>{};
    for (final charger in chargers) {
      counting[charger.type] = (counting[charger.type] ?? 0) + 1;
    }
    final wanted = bestCounterFor(counting, <UnitType>[
      UnitType.infantry,
      UnitType.cavalry,
    ]);

    final waiting = _spareMelee
      ..sort((a, b) {
        final preferred =
            (b.type == wanted ? 1 : 0) - (a.type == wanted ? 1 : 0);
        if (preferred != 0) {
          return preferred;
        }
        return (middle - a.position).distance.compareTo(
          (middle - b.position).distance,
        );
      });
    while (onTheLine.length < breachHoldLine && waiting.isNotEmpty) {
      onTheLine.addAll(_claim(<BattleUnit>[waiting.removeAt(0)]));
    }
    _holdLine
      ..clear()
      ..addAll(onTheLine.map((unit) => unit.id));

    _isBolstering =
        onTheLine.isNotEmpty &&
        combinedHealthShare(
              healthsNow: onTheLine.map((unit) => unit.health),
              ofUnits: breachHoldLine,
            ) <=
            breachBolsterFraction;

    final bolsters = _isBolstering ? _claim(waiting) : <BattleUnit>[];
    final blockers = <BattleUnit>[...onTheLine, ...bolsters];
    _sendTo(
      blockers,
      lineAcross(
        breach: middle,
        inwards: inwards,
        back: breachLineStandoff,
        spread: lineSpacing,
        howMany: blockers.length,
      ),
    );

    if (!_isBolstering) {
      final backup = _spareMelee.take(breachHoldLine).toList();
      _sendTo(
        backup,
        lineAcross(
          breach: middle,
          inwards: inwards,
          back: breachBackupStandoff,
          spread: lineSpacing,
          howMany: backup.length,
        ),
        claimThem: true,
      );
    }
  }

  Set<int> get wallArchers => Set<int>.unmodifiable(_wallArchers);
  final Set<int> _wallArchers = <int>{};

  Set<int> get courtyardArchers => Set<int>.unmodifiable(_courtyardArchers);
  final Set<int> _courtyardArchers = <int>{};

  void _postTheBreachArchers(CastlePart breach, Offset middle, Offset inwards) {
    final archers = _claim(
      _spare
          .where((unit) => unit.type == UnitType.archer)
          .where((unit) => !_sortieGroup.contains(unit.id)),
    );
    _wallArchers.clear();
    _courtyardArchers.clear();
    if (archers.isEmpty) {
      return;
    }

    final posts = wallPostsForBreach(
      parts: battle.castleParts,
      breach: breach,
      abandoned: _abandoned,
      capacityPerWall: wallArcherCapacity,
      nearest: breachArcherNearest,
      furthest: breachArcherFurthest,
      endGap: wallArcherEndGap,
      spacing: breachWallArcherSpacing,
    );
    final goingUp = archersOntoTheWalls(
      archers: archers.length,
      spotsAvailable: posts.length,
      numerator: breachWallArcherNumerator,
      denominator: breachWallArcherDenominator,
    );

    final waiting = archers.toList();
    for (final post in posts) {
      if (_wallArchers.length >= goingUp || waiting.isEmpty) {
        break;
      }
      waiting.sort(
        (a, b) => (a.position - post.spot).distance.compareTo(
          (b.position - post.spot).distance,
        ),
      );
      final archer = waiting.removeAt(0);
      _wallArchers.add(archer.id);
      _sendOntoAWall(archer, post);
    }

    waiting.sort(
      (a, b) => (middle - a.position).distance.compareTo(
        (middle - b.position).distance,
      ),
    );
    _courtyardArchers.addAll(waiting.map((unit) => unit.id));
    _postInTheCourtyard(waiting, middle, inwards);
  }

  void _sendOntoAWall(BattleUnit archer, WallPost post) {
    if (archer.hasOrder) {
      return;
    }
    if ((archer.position - post.spot).distance <= BattleField.unitRadius) {
      return;
    }
    battle.orderClimbOnto(archer, post.wall, post.spot, byAi: true);
  }

  void _postInTheCourtyard(
    List<BattleUnit> archers,
    Offset middle,
    Offset inwards,
  ) {
    if (archers.isEmpty) {
      return;
    }
    final spots = archerSpotsEitherSideOf(
      breach: middle,
      inwards: inwards,
      back: breachArcherStandoff,
      spread: lineSpacing,
      howMany: archers.length,
    );
    for (var i = 0; i < archers.length; i++) {
      final archer = archers[i];
      if (archer.hasOrder) {
        continue;
      }
      final spot = BattleField.clampInto(
        ontoShootingBand(
          spot: spots[i],
          target: middle,
          nearest: breachArcherNearest,
          furthest: breachArcherFurthest,
        ),
        BattleField.whole,
      );
      if ((archer.position - spot).distance <= BattleField.unitRadius) {
        continue;
      }
      battle.orderMove(archer, spot, byAi: true);
    }
  }

  CastlePart? _breachUnderAttack() {
    final parts = battle.castleParts;
    CastlePart? worst;
    var mostChargers = 0;
    for (final part in parts.all) {
      if (!parts.isDestroyed(part)) {
        continue;
      }
      final chargers = _chargersAt(part).length;
      if (chargers == 0) {
        continue;
      }
      if (chargers > mostChargers ||
          (chargers == mostChargers &&
              worst != null &&
              part.ring < worst.ring)) {
        worst = part;
        mostChargers = chargers;
      }
    }
    return worst;
  }

  List<BattleUnit> _chargersAt(CastlePart part) {
    final stone = battle.castleParts.rectOf(part);
    if (stone == null) {
      return <BattleUnit>[];
    }
    return _playerTroops
        .where(
          (unit) => distanceToRect(stone, unit.position) <= breachChargeReach,
        )
        .toList();
  }

  Set<int> get sortieGroup => Set<int>.unmodifiable(_sortieGroup);
  final Set<int> _sortieGroup = <int>{};

  bool get sortieIsComingHome => _sortieIsComingHome;
  bool _sortieIsComingHome = false;

  void _runTheSortie() {
    final target = _nearestOf(
      battle.castleParts.castle.footprint.center,
      _enemiesOutsideTheWalls
          .where((unit) => unit.type == UnitType.onager)
          .toList(),
    );
    final party = _standing(_sortieGroup);

    if (target == null) {
      _sortieIsComingHome = party.isNotEmpty;
      _bringHome(_claim(party));
      if (party.every(_isInsideTheCastle)) {
        _sortieGroup.clear();
      }
      return;
    }

    if (party.isEmpty) {
      _sortieIsComingHome = false;
      _launchTheSortie();
      return;
    }

    final share = combinedHealthShare(
      healthsNow: party.map((unit) => unit.health),
      ofUnits: sortiePartySize,
    );
    if (share <= sortieRetreatFraction) {
      _sortieIsComingHome = true;
      _bringHome(_claim(party));
      if (party.every(_isInsideTheCastle)) {
        _sortieGroup.clear();
      }
      return;
    }

    _sortieIsComingHome = false;
    for (final unit in _claim(party)) {
      if (!_isInsideTheCastle(unit)) {
        _goForTheOnager(unit, target);
      } else {
        _walkOut(unit);
      }
    }
  }

  void _launchTheSortie() {
    final archer = _archerForASortie();
    final rider = _fittestSpare(UnitType.cavalry);
    if (archer == null || rider == null) {
      return;
    }
    if (_quietOuterGateItCanReach(rider) == null) {
      return;
    }
    _sortieGroup
      ..clear()
      ..addAll(<int>[archer.id, rider.id]);
    for (final unit in _claim(<BattleUnit>[archer, rider])) {
      _walkOut(unit);
    }
  }

  void _goForTheOnager(BattleUnit unit, BattleUnit target) {
    if (unit.type == UnitType.cavalry) {
      if (!_hasEnemyInReach(unit) && !unit.hasOrder) {
        battle.orderMove(unit, target.position, byAi: true);
      }
      return;
    }
    _shootAtFromFullRange(unit, target);
  }

  Set<int> get flankGroup => Set<int>.unmodifiable(_flankGroup);
  final Set<int> _flankGroup = <int>{};

  CastlePart? get flankedBy => _flankedBy;
  CastlePart? _flankedBy;

  void _runTheFlank() {
    final party = _standing(_flankGroup);

    if (party.isNotEmpty) {
      final share = combinedHealthShare(
        healthsNow: party.map((unit) => unit.health),
        ofUnits: flankPartySize,
      );
      if (share <= flankRetreatFraction) {
        _bringHome(_claim(party));
        if (party.every(_isInsideTheCastle)) {
          _flankGroup.clear();
          _flankedBy = null;
        }
        return;
      }
      for (final unit in _claim(party)) {
        if (_isInsideTheCastle(unit)) {
          _walkOut(unit, avoiding: _gateUnderAttack());
        } else {
          _goForTheRear(unit);
        }
      }
      return;
    }

    if (!_playerIsAtTheCastle) {
      return;
    }
    final fit = _spareMelee.where(_isFitToGoOut).toList();
    if (fit.length < flankPartySize) {
      return;
    }
    final party2 = fit.take(flankPartySize).toList();
    final away = _gateUnderAttack();
    final gate = _quietOuterGateItCanReach(party2.first, avoiding: away);
    if (gate == null) {
      return;
    }
    _flankedBy = gate;
    _flankGroup
      ..clear()
      ..addAll(party2.map((unit) => unit.id));
    for (final unit in _claim(party2)) {
      _walkOut(unit, avoiding: away);
    }
  }

  List<CastlePart> _quietOuterGates(BattleUnit unit, {CastlePart? avoiding}) {
    final parts = battle.castleParts;
    final quiet = <CastlePart>[];
    for (final gate in parts.gates) {
      if (gate.ring != 0 || gate == avoiding) {
        continue;
      }
      final stone = parts.rectOf(gate);
      if (stone == null || _isWatched(stone)) {
        continue;
      }
      quiet.add(gate);
    }
    quiet.sort((a, b) {
      final away = distanceToRect(parts.rectOf(a)!, unit.position);
      return away.compareTo(distanceToRect(parts.rectOf(b)!, unit.position));
    });
    return quiet;
  }

  CastlePart? _quietOuterGateItCanReach(
    BattleUnit unit, {
    CastlePart? avoiding,
  }) => _quietOuterGates(
    unit,
    avoiding: avoiding,
  ).where((gate) => _canGetTo(unit, gate)).firstOrNull;

  bool get _playerIsAtTheCastle {
    final parts = battle.castleParts;
    for (final part in parts.all) {
      final isAnOuterGate = part.isGate && part.ring == 0;
      if (!isAnOuterGate && !parts.isDestroyed(part)) {
        continue;
      }
      if (_chargersAt(part).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  CastlePart? _gateUnderAttack() {
    final parts = battle.castleParts;
    CastlePart? worst;
    var mostChargers = 0;
    for (final part in parts.all) {
      if (part.ring != 0 || !part.isGate) {
        continue;
      }
      final chargers = _chargersAt(part).length;
      if (chargers > mostChargers) {
        worst = part;
        mostChargers = chargers;
      }
    }
    return worst;
  }

  void _goForTheRear(BattleUnit unit) {
    if (_hasEnemyInReach(unit) || unit.hasOrder) {
      return;
    }
    final middle = battle.castleParts.castle.footprint.center;
    final rear = rearmostFirst<BattleUnit>(
      _enemiesOutsideTheWalls,
      positionOf: (enemy) => enemy.position,
      castleMiddle: middle,
    );
    if (rear.isEmpty) {
      return;
    }
    final beats = damageMultipliersFor(unit.type)?.against;
    final target =
        rear.where((enemy) => enemy.type == beats).firstOrNull ?? rear.first;
    battle.orderMove(unit, target.position, byAi: true);
  }

  void _walkOut(BattleUnit unit, {CastlePart? avoiding}) {
    if (_hasEnemyInReach(unit) || unit.hasOrder) {
      return;
    }
    final gate = _quietOuterGateItCanReach(unit, avoiding: avoiding);
    if (gate == null) {
      return;
    }
    final spot = _wayThrough(unit, gate);
    if (spot != null) {
      battle.orderMove(unit, spot, byAi: true);
    }
  }

  void _bringHome(List<BattleUnit> party) {
    final inside = _bailey;
    for (final unit in party) {
      if (_hasEnemyInReach(unit)) {
        continue;
      }
      if (_isInsideTheCastle(unit)) {
        if (inside != null &&
            !rectHoldsPoint(inside, unit.position) &&
            !_isAlreadyHeadedFor(unit, inside.center)) {
          battle.orderMove(unit, inside.center, byAi: true);
        }
        continue;
      }
      final spot = _wayHomeFor(unit);
      if (spot != null && !_isAlreadyHeadedFor(unit, spot)) {
        battle.orderMove(unit, spot, byAi: true);
      }
    }
  }

  bool _isAlreadyHeadedFor(BattleUnit unit, Offset spot) =>
      unit.hasOrder && unit.orderedTo == spot;

  Offset? _wayHomeFor(BattleUnit unit) {
    final gate = _quietOuterGateItCanReach(unit);
    return gate == null ? null : _wayThrough(unit, gate);
  }

  void _shootAtFromFullRange(BattleUnit unit, BattleUnit target) {
    final band = attackRangeOf(unit.type);
    final away = (target.position - unit.position).distance;
    if (band.reaches(away)) {
      if (unit.orderedUnitId != target.id) {
        battle.orderAttackUnit(unit, target, byAi: true);
      }
      return;
    }
    if (unit.hasOrder) {
      return;
    }
    final towards = stepAwayFrom(here: unit.position, threat: target.position);
    battle.orderMove(
      unit,
      BattleField.clampInto(
        target.position + towards * aiFiringRangeOf(unit.type),
        BattleField.whole,
      ),
      byAi: true,
    );
  }

  void _sendTo(
    List<BattleUnit> units,
    List<Offset> spots, {
    bool claimThem = false,
  }) {
    if (claimThem) {
      _claim(units);
    }
    for (var i = 0; i < units.length && i < spots.length; i++) {
      _sendOne(units[i], spots[i]);
    }
  }

  void _sendOne(BattleUnit unit, Offset spot) {
    if (_hasEnemyInReach(unit) || unit.hasOrder) {
      return;
    }
    if ((unit.position - spot).distance <= BattleField.unitRadius) {
      return;
    }
    battle.orderMove(
      unit,
      BattleField.clampInto(spot, BattleField.whole),
      byAi: true,
    );
  }

  CastlePart? get _frontWall {
    final parts = battle.castleParts;
    final wall = CastlePart.wall(ring: 0, side: attackerComesFrom);
    return parts.rectOf(wall) == null ? null : wall;
  }

  Rect? get _bailey {
    final rings = battle.castleParts.castle.rings;
    return rings.isEmpty ? null : rings.first.interior;
  }

  bool _isInsideTheCastle(BattleUnit unit) {
    final inside = _bailey;
    if (inside == null) {
      return false;
    }
    return rectHoldsPoint(inside, unit.position) ||
        battle.castleParts.partUnder(unit.position) != null;
  }

  List<BattleUnit> get _enemiesOutsideTheWalls =>
      _playerTroops.where((unit) => !_isInsideTheCastle(unit)).toList();

  List<BattleUnit> _playerTroopsWithinThreatRange(BattleUnit unit) =>
      _playerTroops
          .where(
            (enemy) =>
                (enemy.position - unit.position).distance <= sallyThreatReach,
          )
          .toList();

  List<BattleUnit> get _myTroops => battle.units
      .where((unit) => unit.side == side && unit.isAlive && unit.canFight)
      .toList();

  List<BattleUnit> get _playerTroops => battle.units
      .where((unit) => unit.side != side && unit.isAlive && unit.canBeTargeted)
      .toList();

  List<BattleUnit> _myUnitsOfType(UnitType type) =>
      _myTroops.where((unit) => unit.type == type).toList();

  List<BattleUnit> get _myOnagers => _myUnitsOfType(UnitType.onager);

  bool _hasEnemyInReach(BattleUnit unit) =>
      autoAttacksUnits(unit.type) &&
      _playerTroops.any((enemy) => unit.canReach(enemy));

  BattleUnit? _nearestTo(BattleUnit unit, List<BattleUnit> others) =>
      _nearestOf(unit.position, others);

  BattleUnit? _nearestOf(Offset here, List<BattleUnit> others) {
    BattleUnit? nearest;
    var nearestAway = double.infinity;
    for (final other in others) {
      final away = (other.position - here).distance;
      if (away < nearestAway) {
        nearest = other;
        nearestAway = away;
      }
    }
    return nearest;
  }
}
