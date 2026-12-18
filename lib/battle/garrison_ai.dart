import 'dart:ui';

import '../army/unit_type.dart';
import 'attacker_ai_config.dart';
import 'battle_config.dart';
import 'battle_field.dart';
import 'battle_state.dart';
import 'battle_unit.dart';
import 'campaign_ai.dart';
import 'castle_design.dart';
import 'castle_parts.dart';
import 'defender_ai_config.dart';
import 'defender_tactics.dart';
import 'firing_spots.dart';
import 'garrison_ai_config.dart';
import 'wall_posts.dart';

enum GarrisonStance { holdingFormation, defendingBreach, defendingBase }

class GarrisonAi {
  GarrisonAi(this.battle);

  final BattleState battle;

  static const BattleRole side = BattleState.castleOwner;

  GarrisonStance get stance => _stance;
  GarrisonStance _stance = GarrisonStance.holdingFormation;

  bool get isHoldingFormation => _stance == GarrisonStance.holdingFormation;

  CastlePart? get breachDefended => _breachDefended;
  CastlePart? _breachDefended;

  double get secondsUntilMobilised => _secondsUntilMobilised;
  double _secondsUntilMobilised = 0;

  double get secondsSinceTheyLeft => _secondsSinceTheyLeft;
  double _secondsSinceTheyLeft = 0;

  GarrisonStance? _noticed;

  Map<int, Offset> get formationSpots =>
      Map<int, Offset>.unmodifiable(_formationSpots);
  final Map<int, Offset> _formationSpots = <int, Offset>{};

  Set<int> get mobilised => Set<int>.unmodifiable(_mobilised);
  final Set<int> _mobilised = <int>{};

  void takeTurn(double seconds) {
    if (battle.isStopped) {
      return;
    }
    _rememberTheFormation();

    final wanted = _whatTheFieldAsksFor();
    _runTheTimers(wanted, seconds);

    switch (_stance) {
      case GarrisonStance.holdingFormation:
        _standInFormation();
      case GarrisonStance.defendingBreach:
        _defendTheBreach();
      case GarrisonStance.defendingBase:
        _defendTheBase();
    }
  }

  GarrisonStance _whatTheFieldAsksFor() {
    if (_captureIsRunning) {
      return GarrisonStance.defendingBase;
    }
    final breach = _breachBeingApproached();
    if (breach != null) {
      _breachDefended = breach;
      return GarrisonStance.defendingBreach;
    }
    return GarrisonStance.holdingFormation;
  }

  void _runTheTimers(GarrisonStance wanted, double seconds) {
    final delay = reactionDelaySecondsFor(battle.campaign);

    if (wanted == GarrisonStance.holdingFormation) {
      _noticed = null;
      if (_stance == GarrisonStance.holdingFormation) {
        return;
      }
      _secondsSinceTheyLeft += seconds;
      if (_secondsSinceTheyLeft >= garrisonStandDownSeconds) {
        _stance = GarrisonStance.holdingFormation;
        _breachDefended = null;
      }
      return;
    }

    _secondsSinceTheyLeft = 0;
    if (_stance == wanted) {
      _noticed = null;
      return;
    }
    if (_noticed != wanted) {
      _noticed = wanted;
      _secondsUntilMobilised = delay;
    }
    _secondsUntilMobilised -= seconds;
    if (_secondsUntilMobilised <= 0) {
      _stance = wanted;
      _noticed = null;
      _secondsUntilMobilised = delay;
    }
  }

  void _rememberTheFormation() {
    for (final unit in _myTroops) {
      _formationSpots.putIfAbsent(unit.id, () => unit.position);
    }
  }

  void _standInFormation() {
    _mobilised.removeWhere((id) => battle.unitById(id) == null);
    for (final unit in _myTroops) {
      if (!_mobilised.contains(unit.id)) {
        continue;
      }
      final home = _formationSpots[unit.id];
      if (home == null) {
        _mobilised.remove(unit.id);
        continue;
      }
      if (!unit.hasOrder &&
          (unit.position - home).distance <= BattleField.unitRadius) {
        _mobilised.remove(unit.id);
        continue;
      }
      _sendOne(unit, home);
    }
  }

  CastlePart? _breachBeingApproached() {
    final parts = battle.castleParts;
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
      for (final enemy in _playerTroops) {
        final away = distanceToRect(stone, enemy.position);
        if (away <= breachApproachReach && away < nearestAway) {
          nearest = part;
          nearestAway = away;
        }
      }
    }
    return nearest;
  }

  void _defendTheBreach() {
    final breach = _breachDefended;
    final inside = _grounds;
    final stone = breach == null ? null : battle.castleParts.rectOf(breach);
    if (breach == null || stone == null || inside == null) {
      return;
    }
    final middle = stone.center;
    final inwards = stepTowards(from: middle, to: inside.center);

    _holdTheGap(middle, inwards, inside);
    _walkTheWallArchersTowards(breach, middle);
    _postTheCourtyardArchers(middle, inside);
  }

  void _holdTheGap(Offset middle, Offset inwards, Rect inside) {
    final melee = _myMelee;
    if (melee.isEmpty) {
      return;
    }
    final line = lineAcross(
      breach: middle,
      inwards: inwards,
      back: garrisonBreachStandoff,
      spread: lineSpacing,
      howMany: melee.length,
    );
    final intruder = _nearestOf(middle, _enemiesInsideNear(middle));
    final onTheIntruder = intruder == null
        ? null
        : lineAcross(
            breach: intruder.position,
            inwards: inwards,
            back: 0,
            spread: lineSpacing,
            howMany: melee.length,
          );

    for (var i = 0; i < melee.length; i++) {
      final unit = melee[i];
      if (_hasEnemyInReach(unit)) {
        continue;
      }
      _sendOne(unit, _keepInside((onTheIntruder ?? line)[i], inside));
    }
  }

  void _walkTheWallArchersTowards(CastlePart breach, Offset breachSpot) {
    final archers = _myArchers.where(_isOnAWall).toList();
    if (archers.isEmpty) {
      return;
    }
    final posts = wallPostsForBreach(
      parts: battle.castleParts,
      breach: breach,
      abandoned: const <CastlePart>{},
      capacityPerWall: wallArcherCapacity,
      nearest: breachArcherNearest,
      furthest: breachArcherFurthest,
      endGap: wallArcherEndGap,
      spacing: garrisonWallPostSpacing,
    ).where((post) => _canSee(post.spot, breachSpot)).toList();

    for (final given in _handOut<WallPost>(
      posts,
      archers,
      (post) => post.spot,
    )) {
      final archer = given.unit;
      if (_hasEnemyInReach(archer)) {
        continue;
      }
      if (archer.hasOrder) {
        continue;
      }
      _sendOntoAWall(archer, given.spot);
    }
  }

  void _sendOntoAWall(BattleUnit archer, WallPost post) {
    if (archer.hasOrder) {
      return;
    }
    if ((archer.position - post.spot).distance <= BattleField.unitRadius) {
      return;
    }
    if (battle.orderClimbOnto(archer, post.wall, post.spot, byAi: true)) {
      _mobilised.add(archer.id);
    }
  }

  void _postTheCourtyardArchers(Offset breachSpot, Rect inside) {
    final archers = _myArchers.where((unit) => !_isOnAWall(unit)).toList();
    if (archers.isEmpty) {
      return;
    }
    final spots = _firingSpotsIn(breachSpot, inside);
    final given = <int, Offset>{
      for (final pair in _handOut<Offset>(spots, archers, (spot) => spot))
        pair.unit.id: pair.spot,
    };

    for (final archer in archers) {
      final tooNear = _nearestTo(archer, _playerTroops);
      if (tooNear != null &&
          (tooNear.position - archer.position).distance < breachArcherNearest) {
        _stepBackFrom(archer, tooNear, inside);
        continue;
      }
      if (_hasEnemyInReach(archer)) {
        continue;
      }
      final spot = given[archer.id];
      if (spot != null) {
        _sendOne(archer, spot);
      }
    }
  }

  void _stepBackFrom(BattleUnit archer, BattleUnit threat, Rect inside) {
    if (archer.hasOrder) {
      return;
    }
    for (final spot in _firingSpotsIn(threat.position, inside)) {
      if ((spot - threat.position).distance >= breachArcherNearest) {
        _sendOne(archer, spot);
        return;
      }
    }
  }

  bool get _captureIsRunning =>
      battle.playerIsAttacking && battle.secondsHoldingBase > 0;

  List<BattleUnit> get _capturers => _playerTroops
      .where((unit) => rectHoldsPoint(battle.baseArea, unit.position))
      .toList();

  void _defendTheBase() {
    final capturers = _capturers;
    final inside = _grounds;
    if (capturers.isEmpty || inside == null) {
      return;
    }
    for (final unit in _myMelee) {
      if (_hasEnemyInReach(unit)) {
        continue;
      }
      final target = _nearestTo(unit, capturers);
      if (target != null) {
        _sendOne(unit, _keepInside(target.position, inside));
      }
    }
    for (final archer in _myArchers) {
      final target = _nearestTo(archer, capturers);
      if (target == null) {
        continue;
      }
      if (_hasAShotAt(archer.position, target.position)) {
        continue;
      }
      if (archer.hasOrder) {
        continue;
      }
      final post = _wallPostFor(archer, target.position);
      if (post != null) {
        _sendOntoAWall(archer, post);
        continue;
      }
      final spot = _firingSpotsIn(target.position, inside).firstOrNull;
      if (spot != null) {
        _sendOne(archer, spot);
      }
    }
  }

  List<Offset> _firingSpotsIn(Offset target, Rect inside) {
    final archer = _myArchers.firstOrNull;
    return <Offset>[
      for (final spot in firingSpotsAround(
        target: target,
        from: inside.center,
        standoff: garrisonArcherStandoff,
        howMany: shootingSpotTries,
      ))
        if (rectHoldsPoint(inside, spot) &&
            _canSee(spot, target) &&
            (archer == null || battle.canRouteTo(archer, spot)))
          spot,
    ];
  }

  WallPost? _wallPostFor(BattleUnit archer, Offset target) {
    final standingOn = _wallUnderFoot(archer);
    if (standingOn == null) {
      return null;
    }
    final ring = standingOn.ring;
    final parts = battle.castleParts;
    final found = <WallPost>[];
    for (final wall in parts.wallSections) {
      if (wall.ring != ring || parts.isDestroyed(wall)) {
        continue;
      }
      final stone = parts.rectOf(wall);
      if (stone == null) {
        continue;
      }
      final long = stone.height >= stone.width ? stone.height : stone.width;
      final howMany = (long / garrisonWallPostSpacing).floor();
      for (final spot in postsAlongWall(
        parts: parts,
        wall: wall,
        stone: stone,
        howMany: howMany,
        endGap: wallArcherEndGap,
      )) {
        if (parts.partUnder(spot) != wall) {
          continue;
        }
        if (_hasAShotAt(spot, target)) {
          found.add(WallPost(wall: wall, spot: spot));
        }
      }
    }
    found.sort(
      (a, b) =>
          (a.spot - target).distance.compareTo((b.spot - target).distance),
    );
    return found.firstOrNull;
  }

  bool _hasAShotAt(Offset from, Offset to) =>
      isInsideShootingBand(
        spot: from,
        target: to,
        nearest: breachArcherNearest,
        furthest: breachArcherFurthest,
      ) &&
      _canSee(from, to);

  bool _canSee(Offset from, Offset to) =>
      battle.lineOfSight.isClear(from: from, to: to);

  List<({BattleUnit unit, T spot})> _handOut<T>(
    List<T> spots,
    List<BattleUnit> units,
    Offset Function(T) whereIs,
  ) {
    final waiting = units.toList();
    final given = <({BattleUnit unit, T spot})>[];
    for (final spot in spots) {
      if (waiting.isEmpty) {
        break;
      }
      final here = whereIs(spot);
      waiting.sort(
        (a, b) => (a.position - here).distance.compareTo(
          (b.position - here).distance,
        ),
      );
      given.add((unit: waiting.removeAt(0), spot: spot));
    }
    return given;
  }

  Offset _keepInside(Offset spot, Rect inside) =>
      BattleField.clampInto(spot, inside);

  void _sendOne(BattleUnit unit, Offset spot) {
    if (unit.hasOrder) {
      return;
    }
    if ((unit.position - spot).distance <= BattleField.unitRadius) {
      return;
    }
    if (battle.orderMove(unit, spot, byAi: true)) {
      _mobilised.add(unit.id);
    }
  }

  Rect? get _grounds {
    final rings = battle.castleParts.castle.rings;
    return rings.isEmpty ? null : rings.first.interior;
  }

  bool _isOnAWall(BattleUnit unit) => _wallUnderFoot(unit) != null;

  CastlePart? _wallUnderFoot(BattleUnit unit) {
    final under = battle.castleParts.partUnder(unit.position);
    if (under == null ||
        !under.isWall ||
        battle.castleParts.isDestroyed(under)) {
      return null;
    }
    return under;
  }

  bool _isInsideTheCastle(BattleUnit unit) {
    final inside = _grounds;
    if (inside == null) {
      return false;
    }
    return rectHoldsPoint(inside, unit.position) ||
        battle.castleParts.partUnder(unit.position) != null;
  }

  List<BattleUnit> _enemiesInsideNear(Offset breachSpot) => _playerTroops
      .where(
        (unit) =>
            _isInsideTheCastle(unit) &&
            (unit.position - breachSpot).distance <= breachChargeReach,
      )
      .toList();

  List<BattleUnit> get _myTroops => battle.units
      .where(
        (unit) =>
            unit.side == side &&
            unit.isAlive &&
            unit.canFight &&
            unit.type != UnitType.onager,
      )
      .toList();

  List<BattleUnit> get _myMelee => _myTroops
      .where(
        (unit) =>
            unit.type == UnitType.infantry || unit.type == UnitType.cavalry,
      )
      .toList();

  List<BattleUnit> get _myArchers =>
      _myTroops.where((unit) => unit.type == UnitType.archer).toList();

  List<BattleUnit> get _playerTroops => battle.units
      .where((unit) => unit.side != side && unit.isAlive && unit.canBeTargeted)
      .toList();

  bool _hasEnemyInReach(BattleUnit unit) =>
      autoAttacksUnits(unit.type) &&
      _playerTroops.any(
        (enemy) => unit.canReach(enemy) && battle.hasClearShotAt(unit, enemy),
      );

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
