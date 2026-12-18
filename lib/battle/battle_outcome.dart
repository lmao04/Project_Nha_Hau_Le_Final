import 'battle_config.dart';
import '../text/game_strings.dart';

enum BattleOutcome {
  undecided,

  attackerWon,

  defenderWon;

  bool get isDecided => this != BattleOutcome.undecided;

  BattleRole? get winner {
    switch (this) {
      case BattleOutcome.attackerWon:
        return BattleRole.offense;
      case BattleOutcome.defenderWon:
        return BattleRole.defense;
      case BattleOutcome.undecided:
        return null;
    }
  }

  bool isWonBy(BattleRole side) => winner == side;
}

enum BattleEndReason {
  none,

  armyDestroyed,

  baseCaptured,

  timeRanOut;

  String get message {
    switch (this) {
      case BattleEndReason.armyDestroyed:
        return GameStrings.everyEnemyDestroyed.text;
      case BattleEndReason.baseCaptured:
        return GameStrings.theBaseWasCaptured.text;
      case BattleEndReason.timeRanOut:
        return GameStrings.timeRanOut.text;
      case BattleEndReason.none:
        return '';
    }
  }

  String messageFor({required bool playerWon}) {
    if (this == BattleEndReason.armyDestroyed && !playerWon) {
      return GameStrings.allOurUnitsDestroyed.text;
    }
    return message;
  }
}
