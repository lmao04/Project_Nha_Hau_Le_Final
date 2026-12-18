import 'package:flutter/material.dart';

import '../army/army_group.dart';
import '../army/unit_type.dart';
import '../battle/battle_config.dart';
import '../battle/battle_state.dart';
import '../battle/battle_unit.dart';
import 'unit_tray.dart';
import '../text/game_strings.dart';

class BattleUnitTray extends StatelessWidget {
  const BattleUnitTray({required this.battle, super.key});

  final BattleState battle;

  static const Color pickedColour = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) {
    final mine = battle.playerUnits;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            GameStrings.yourUnitsCount.fill(<Object?>[mine.length]),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: TrayCard.nameColour,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final unit in mine)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: TrayCard(
                      name: unit.type.displayName,
                      note: noteFor(unit),
                      healthPercent: unit.type == UnitType.ladder
                          ? ArmyGroup.fullHealthPercent
                          : unit.health.round(),
                      accent: battle.selectedUnit?.id == unit.id
                          ? pickedColour
                          : null,
                      onTap: () => battle.select(unit),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String noteFor(BattleUnit unit) {
    if (unit.type == UnitType.ladder) {
      return unit.isRaisedLadder
          ? GameStrings.ladderRaised.text
          : GameStrings.onTheGround.text;
    }
    final health = '${(unit.health / fullHealth * 100).round()}%';
    return unit.hasLadderToRaise
        ? GameStrings.healthWithLadder.fill(<Object?>[health])
        : health;
  }
}
