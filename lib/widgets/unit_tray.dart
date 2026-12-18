import 'package:flutter/material.dart';

import '../army/army_group.dart';
import '../army/unit_type.dart';
import '../battle/battle_config.dart';
import '../battle/deployment_state.dart';
import '../battle/field_unit.dart';
import '../game/unit_look.dart';
import '../text/game_strings.dart';

class UnitTray extends StatelessWidget {
  const UnitTray({required this.state, super.key});

  final DeploymentState state;

  static const Color reserveColour = Color(0xFF8ED6A0);

  @override
  Widget build(BuildContext context) {
    final deployed = state.deployed;
    final reserve = state.reserve;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  GameStrings.onTheField.fill(<Object?>[
                    state.slotsUsed,
                    deploymentUnitCap,
                  ]),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFEDE3CC),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            if (reserve.isNotEmpty)
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    state.hasReserveChoice
                        ? GameStrings.reserveArriveDuringBattle.fill(<Object?>[
                            reserve.length,
                          ])
                        : GameStrings.notDeployedCount.fill(<Object?>[
                            reserve.length,
                          ]),
                    style: const TextStyle(fontSize: 13, color: reserveColour),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final unit in deployed) _cardFor(unit, isReserve: false),
                for (final unit in reserve) _cardFor(unit, isReserve: true),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _cardFor(FieldUnit unit, {required bool isReserve}) {
    final canDrag = isReserve || unit.type == UnitType.ladder;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: canDrag
          ? _DraggableTrayCard(unit: unit, isReserve: isReserve)
          : _TrayCard(unit: unit, isReserve: isReserve),
    );
  }
}

class _DraggableTrayCard extends StatelessWidget {
  const _DraggableTrayCard({required this.unit, required this.isReserve});

  final FieldUnit unit;
  final bool isReserve;

  @override
  Widget build(BuildContext context) {
    final card = _TrayCard(unit: unit, isReserve: isReserve);
    return Draggable<int>(
      data: unit.id,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: Material(
        color: Colors.transparent,
        child: FractionalTranslation(
          translation: const Offset(-0.5, -0.5),
          child: _TrayCard(unit: unit, isReserve: isReserve),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}

class _TrayCard extends StatelessWidget {
  const _TrayCard({required this.unit, required this.isReserve});

  String get _note {
    final where = isReserve
        ? GameStrings.inReserve.text
        : GameStrings.deployed.text;
    return unit.healthPercent >= ArmyGroup.fullHealthPercent
        ? where
        : GameStrings.whereAndHealth.fill(<Object?>[where, unit.healthPercent]);
  }

  final FieldUnit unit;
  final bool isReserve;

  @override
  Widget build(BuildContext context) => TrayCard(
    name: unit.type.displayName,
    note: _note,
    healthPercent: unit.healthPercent,
    accent: isReserve ? UnitTray.reserveColour : null,
  );
}

class TrayCard extends StatelessWidget {
  const TrayCard({
    required this.name,
    required this.note,
    this.healthPercent = ArmyGroup.fullHealthPercent,
    this.accent,
    this.onTap,
    super.key,
  });

  final String name;

  final String note;

  final Color? accent;

  final int healthPercent;

  static const Color woundedColour = Color(0xFFD98A8A);

  final VoidCallback? onTap;

  static const double width = 88;

  static const Color panelColour = Color(0xFF243447);
  static const Color borderColour = Color(0xFF6E7C8C);
  static const Color nameColour = Color(0xFFEDE3CC);

  bool get _isWounded => UnitLook.isWounded(healthPercent.toDouble());

  @override
  Widget build(BuildContext context) {
    final card = _buildCard();
    final tap = onTap;
    if (tap == null) {
      return card;
    }
    return InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(5),
      child: card,
    );
  }

  Widget _buildCard() {
    final picked = accent ?? (_isWounded ? woundedColour : null);
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: picked == null
            ? panelColour
            : Color.lerp(panelColour, picked, 0.22),
        border: Border.all(
          color: picked ?? borderColour,
          width: picked == null ? 1 : 2,
        ),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: nameColour,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              note,
              style: TextStyle(
                fontSize: 10,
                color: picked ?? nameColour.withValues(alpha: 0.6),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
