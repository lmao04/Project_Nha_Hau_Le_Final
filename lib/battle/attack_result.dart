library;

enum AttackEnding { notFought, victory, defeat, retreat }

class AttackResult {
  AttackResult();

  AttackEnding ending = AttackEnding.notFought;

  bool get endsTheDay =>
      ending == AttackEnding.victory || ending == AttackEnding.defeat;

  bool get wasRetreat => ending == AttackEnding.retreat;
}
