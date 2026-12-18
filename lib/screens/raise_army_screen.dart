import 'package:flutter/material.dart';

import '../army/unit_prices.dart';
import '../army/unit_type.dart';
import '../state/game_state.dart';
import '../widgets/army_action_button.dart';
import '../widgets/army_return_button.dart';
import '../widgets/owned_army_row.dart';
import '../widgets/purchase_confirm_dialog.dart';
import '../widgets/unit_card.dart';
import '../widgets/unit_detail_dialog.dart';
import '../text/game_strings.dart';
import 'ui_config.dart';

class RaiseArmyScreen extends StatefulWidget {
  const RaiseArmyScreen({required this.gameState, super.key});

  final GameState gameState;

  static Route<void> route({required GameState gameState}) {
    return MaterialPageRoute<void>(
      builder: (context) => RaiseArmyScreen(gameState: gameState),
    );
  }

  @override
  State<RaiseArmyScreen> createState() => _RaiseArmyScreenState();
}

class _RaiseArmyScreenState extends State<RaiseArmyScreen> {
  final Map<UnitType, int> _selection = <UnitType, int>{};

  int get _reservedGold => totalPriceOf(_selection);

  int get _goldLeft => widget.gameState.gold - _reservedGold;

  bool _canAdd(UnitType unit) => canAfford(unit, _goldLeft);

  void _addToSelection(UnitType unit) {
    if (!_canAdd(unit)) {
      return;
    }
    setState(() {
      _selection[unit] = (_selection[unit] ?? 0) + 1;
    });
  }

  void _reset() {
    setState(_selection.clear);
  }

  Future<void> _purchase() async {
    if (_selection.isEmpty) {
      return;
    }
    final confirmed = await PurchaseConfirmDialog.show(
      context: context,
      selection: Map<UnitType, int>.from(_selection),
    );
    if (!confirmed || !mounted) {
      return;
    }
    final bought = widget.gameState.buyUnits(_selection);
    if (bought) {
      setState(_selection.clear);
    }
  }

  void _goBack() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF15202B),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: ListenableBuilder(
            listenable: widget.gameState,
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(gold: widget.gameState.gold, reserved: _reservedGold),
                const SizedBox(height: 10),
                Expanded(
                  flex: 5,
                  child: _UnitRow(
                    canAdd: _canAdd,
                    onDetails: (unit) => UnitDetailDialog.show(
                      context: context,
                      unit: unit,
                      price: priceOf(unit),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  flex: 2,
                  child: OwnedArmyRow(
                    selection: _selection,
                    onUnitDropped: _addToSelection,
                    canAccept: _canAdd,
                  ),
                ),
                const SizedBox(height: 12),
                _ButtonRow(
                  onReset: _reset,
                  onReturn: _goBack,
                  onPurchase: _selection.isEmpty ? null : _purchase,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.gold, required this.reserved});

  final int gold;
  final int reserved;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          GameStrings.raiseArmy.text,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Color(0xFFEDE3CC),
          ),
        ),
        Row(
          children: [
            if (reserved > 0) ...[
              Text(
                GameStrings.reservedCount.fill(<Object?>[reserved]),
                style: const TextStyle(fontSize: 15, color: Color(0xFF9AA7B4)),
              ),
              const SizedBox(width: 14),
            ],
            Text(
              GameStrings.goldOwned.fill(<Object?>[gold]),
              style: const TextStyle(fontSize: 18, color: Color(0xFFE0B330)),
            ),
          ],
        ),
      ],
    );
  }
}

class _UnitRow extends StatelessWidget {
  const _UnitRow({required this.canAdd, required this.onDetails});

  final bool Function(UnitType unit) canAdd;
  final void Function(UnitType unit) onDetails;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (final unit in UnitType.values) ...<Widget>[
          Expanded(
            child: _DraggableUnitCard(
              unit: unit,
              canAdd: canAdd(unit),
              onDetails: () => onDetails(unit),
            ),
          ),
          if (unit != UnitType.values.last) const SizedBox(width: 8),
        ],
      ],
    );
  }
}

class _DraggableUnitCard extends StatelessWidget {
  const _DraggableUnitCard({
    required this.unit,
    required this.canAdd,
    required this.onDetails,
  });

  final UnitType unit;

  final bool canAdd;

  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final card = UnitCard(
      unit: unit,
      price: priceOf(unit),
      canAfford: canAdd,
      onTap: onDetails,
    );

    return Draggable<UnitType>(
      data: unit,
      maxSimultaneousDrags: canAdd ? 1 : 0,
      feedback: _DragPreview(unit: unit),
      childWhenDragging: Opacity(opacity: 0.4, child: card),
      child: card,
    );
  }
}

class _DragPreview extends StatelessWidget {
  const _DragPreview({required this.unit});

  final UnitType unit;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2E7D4F),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          unit.displayName,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _ButtonRow extends StatelessWidget {
  const _ButtonRow({
    required this.onReset,
    required this.onReturn,
    required this.onPurchase,
  });

  final VoidCallback onReset;

  final VoidCallback onReturn;

  final VoidCallback? onPurchase;

  @override
  Widget build(BuildContext context) {
    final rowWidth =
        MediaQuery.sizeOf(context).width * raiseArmyButtonRowWidthFraction;
    return Center(
      child: SizedBox(
        width: rowWidth,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            ArmyActionButton(
              label: GameStrings.reset.text,
              colour: ArmyActionButton.resetColour,
              onPressed: onReset,
            ),
            ArmyReturnButton(onPressed: onReturn),
            ArmyActionButton(
              label: GameStrings.purchase.text,
              colour: ArmyActionButton.purchaseColour,
              onPressed: onPurchase,
            ),
          ],
        ),
      ),
    );
  }
}
