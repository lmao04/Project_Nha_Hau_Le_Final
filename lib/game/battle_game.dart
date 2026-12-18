import 'dart:ui';

import '../battle/battle_state.dart';
import '../battle/castle_parts.dart';
import 'battle_unit_token.dart';
import 'combat_effects.dart';
import 'field_game.dart';
import 'field_touches.dart';
import 'order_markers.dart';

class BattleGame extends FieldGame {
  BattleGame({required this.battle, required super.fieldCamera});

  final BattleState battle;

  @override
  CastleParts get castlePartsToDraw => battle.castleParts;

  static const String hudOverlay = 'battleHud';

  @override
  void onFieldTapped(Offset point) => battle.orderSelectedTo(point);

  final FieldTouches touches = FieldTouches();

  @override
  FieldTouches? get fieldTouches => touches;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    world.add(OrderMarkers(battle: battle));
    _addMissingTokens();
    world.add(CombatEffects(battle: battle));
  }

  final Set<int> _drawn = <int>{};

  void _addMissingTokens() {
    for (final unit in battle.units) {
      if (!_drawn.add(unit.id)) {
        continue;
      }
      world.add(
        battle.isPlayerUnit(unit)
            ? PlayerUnitToken(unit: unit, battle: battle, touches: touches)
            : BattleUnitToken(unit: unit, battle: battle),
      );
    }
  }

  @override
  void update(double dt) {
    battle.tick(dt);
    _addMissingTokens();
    super.update(dt);
  }
}
