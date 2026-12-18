import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_outcome.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/battle/retreat_penalty.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/battle_result_panel.dart';
import 'package:nha_hau_le/widgets/confirm_choice_buttons.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/launch_attack_dialog.dart';
import 'package:nha_hau_le/widgets/retreat_dialog.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

BattleUnit playerUnit(UnitType type, {double health = fullHealth}) =>
    BattleUnit(
      id: nextFieldUnitId(),
      type: type,
      side: BattleRole.offense,
      position: const Offset(100, 150),
      health: health,
    );

BattleUnit enemyUnit(UnitType type) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: const Offset(900, 150),
);

const Random alwaysFirst = FixedRandom();

BattleState battleWith(List<BattleUnit> units, {Random random = alwaysFirst}) =>
    BattleState(
      units: units,
      startingSeconds: 300,
      playerSide: BattleRole.offense,
      random: random,
    );

Future<void> pressDeviceBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await tester.pump();
  await tester.pump();
}

Future<void> pressRetreatButton(WidgetTester tester, IconData icon) async {
  await tester.tap(
    find.descendant(
      of: find.byType(ConfirmChoiceButtons),
      matching: find.byIcon(icon),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<BattleState> pumpBattleScreen(
  WidgetTester tester,
  List<BattleUnit> units,
) async {
  await useLandscapeScreen(tester);
  final battle = battleWith(units);
  await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
  await tester.pump();
  await tester.pump();
  return battle;
}

Future<BattleState> pumpTripIntoBattle(
  WidgetTester tester, {
  int infantry = 8,
}) async {
  await useLandscapeScreen(tester);
  final gameState = GameState()..addGold(1000000);
  gameState.buyUnits(<UnitType, int>{UnitType.infantry: infantry});

  await tester.pumpWidget(MaterialApp(home: BaseScreen(gameState: gameState)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  await tester.tap(
    find.widgetWithText(GameButton, GameStrings.launchAttack.text),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(LaunchAttackDialog), findsOneWidget);

  await pressLaunchAttackButton(tester, Icons.check);
  expect(find.byType(DeploymentScreen), findsOneWidget);

  await tester.tap(find.text(GameStrings.startBattle.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byType(BattleScreen), findsOneWidget);

  return tester.widget<BattleScreen>(find.byType(BattleScreen)).battle;
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('the retreat numbers', () {
    test('about a quarter of the units are caught', () {
      expect(retreatAttritionFraction, 1 / 4);
      expect(retreatAttritionCount(0), 0);
      expect(retreatAttritionCount(1), 0);
      expect(retreatAttritionCount(2), 1);
      expect(retreatAttritionCount(4), 1);
      expect(retreatAttritionCount(6), 2);
      expect(retreatAttritionCount(8), 2);
      expect(retreatAttritionCount(12), 3);
    });

    test('a caught unit loses half of the health it had left', () {
      expect(healthAfterRetreat(100), 50);
      expect(healthAfterRetreat(60), 30);
      expect(healthAfterRetreat(1), 0.5);
      expect(healthAfterRetreat(0), 0);
    });

    test('a small army takes a flat 30% of full health instead', () {
      expect(retreatSmallArmyHealthLoss, 0.30);
      expect(healthAfterSmallArmyRetreat(100), 70);
      expect(healthAfterSmallArmyRetreat(50), 20);
      expect(healthAfterSmallArmyRetreat(30), 0);
      expect(healthAfterSmallArmyRetreat(10), 0);
    });

    test('the small-army rule applies only when nobody would be caught', () {
      expect(isSmallArmyRetreat(0), isFalse, reason: 'nothing to hurt');
      expect(isSmallArmyRetreat(1), isTrue, reason: 'a quarter of 1 is none');
      expect(isSmallArmyRetreat(2), isFalse, reason: 'one is caught');
      expect(isSmallArmyRetreat(8), isFalse);
      expect(isSmallArmyRetreat(12), isFalse);
    });

    test('a caught unit at or below half of FULL health is destroyed', () {
      expect(isDestroyedByRetreat(51), isFalse);
      expect(isDestroyedByRetreat(50), isTrue, reason: 'at the limit');
      expect(isDestroyedByRetreat(49), isTrue);
      expect(isDestroyedByRetreat(0), isTrue);
    });

    test('as the numbers stand, every caught unit is destroyed', () {
      for (var health = 1.0; health <= fullHealth; health++) {
        expect(
          isDestroyedByRetreat(healthAfterRetreat(health)),
          isTrue,
          reason: 'a unit on $health health',
        );
      }
    });
  });

  group('picking the units a retreat catches', () {
    test('it picks a quarter of them, with nobody picked twice', () {
      final onField = <BattleUnit>[
        for (var i = 0; i < 12; i++) playerUnit(UnitType.infantry),
      ];

      final caught = unitsCaughtByRetreat(onField, Random(7));

      expect(caught, hasLength(3));
      expect(
        caught.map((unit) => unit.id).toSet(),
        hasLength(3),
        reason: 'no unit caught twice',
      );
      for (final unit in caught) {
        expect(onField, contains(unit));
      }
    });

    test('it leaves the list it was given alone', () {
      final onField = <BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
      ];

      unitsCaughtByRetreat(onField, Random(1));

      expect(onField, hasLength(8));
    });

    test('a single unit on the field is caught by nothing', () {
      final onField = <BattleUnit>[playerUnit(UnitType.infantry)];

      expect(unitsCaughtByRetreat(onField, Random(1)), isEmpty);
      expect(unitsCaughtByRetreat(<BattleUnit>[], Random(1)), isEmpty);
    });

    test('it does not always pick the same units', () {
      final onField = <BattleUnit>[
        for (var i = 0; i < 12; i++) playerUnit(UnitType.infantry),
      ];

      final first = unitsCaughtByRetreat(onField, Random(1)).map((u) => u.id);
      final second = unitsCaughtByRetreat(onField, Random(99)).map((u) => u.id);

      expect(first.toSet(), isNot(second.toSet()));
    });

    test('a caught unit at full health is destroyed, not merely hurt', () {
      final unit = playerUnit(UnitType.infantry);

      expect(applyRetreatTo(unit), isTrue);
      expect(unit.health, 0);
      expect(unit.isDestroyed, isTrue);
    });
  });

  group('5. what a retreat costs the battle', () {
    test('it catches a quarter of the troops and takes them off the field', () {
      final troops = <BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
      ];
      final battle = battleWith(<BattleUnit>[
        ...troops,
        enemyUnit(UnitType.archer),
      ], random: Random(3));

      final losses = battle.retreat();

      expect(losses.caught, 2, reason: 'a quarter of 8');
      expect(losses.destroyed, 2, reason: 'as the numbers stand');
      expect(losses.hurt, 0);
      expect(battle.playerUnits, hasLength(6));
      expect(battle.lossesOf(BattleRole.offense), 2);
      expect(battle.troopsOn(BattleRole.defense), 1);
    });

    test('a hurt unit it catches is still destroyed', () {
      final hurt = playerUnit(UnitType.infantry, health: 30);
      final battle = battleWith(<BattleUnit>[
        hurt,
        playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);

      final losses = battle.retreat();

      expect(losses.caught, 1);
      expect(losses.destroyed, 1);
      expect(battle.units, isNot(contains(hurt)));
    });

    test('Ladders are equipment, so the enemy catches none of them', () {
      final ladders = <BattleUnit>[
        for (var i = 0; i < 4; i++)
          BattleUnit(
            id: nextFieldUnitId(),
            type: UnitType.ladder,
            side: BattleRole.offense,
            position: const Offset(100, 150),
            isFixedInPlace: true,
          ),
      ];
      final battle = battleWith(<BattleUnit>[
        ...ladders,
        for (var i = 0; i < 4; i++) playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);

      final losses = battle.retreat();

      expect(losses.caught, 1);
      expect(losses.destroyed, 1);
      for (final ladder in ladders) {
        expect(battle.units, contains(ladder), reason: 'every Ladder stands');
        expect(ladder.health, fullHealth, reason: 'and is unhurt');
      }
      expect(
        battle.playerUnits.where((unit) => unit.canFight),
        hasLength(3),
        reason: 'one troop caught, not one Ladder',
      );
    });

    test('a battle given up takes no more orders', () {
      final troops = <BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
      ];
      final battle = battleWith(<BattleUnit>[
        ...troops,
        enemyUnit(UnitType.archer),
      ]);
      battle.retreat();
      final survivor = battle.playerUnits.first;
      final stoodAt = survivor.position;

      expect(battle.select(survivor), isFalse);
      expect(battle.selectedUnit, isNull);
      expect(battle.orderMove(survivor, const Offset(400, 200)), isFalse);
      expect(survivor.target, isNull);
      expect(survivor.position, stoodAt);
      expect(battle.stopUnit(survivor), isFalse);
      expect(battle.ladderActionFor(survivor), LadderAction.none);

      battle.pause();
      expect(battle.isPaused, isFalse, reason: 'nothing left to pause');

      final section = battle.castleParts.wallSections.first;
      expect(battle.destroyCastlePart(section), isFalse);
      expect(battle.castleParts.isIntact(section), isTrue);
    });

    test('it stops the battle without winning or losing it', () {
      final battle = battleWith(<BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);

      battle.retreat();

      expect(battle.hasRetreated, isTrue);
      expect(battle.isStopped, isTrue);
      expect(battle.isOver, isFalse, reason: 'not decided either way');
      expect(battle.outcome, BattleOutcome.undecided);
      expect(battle.endReason, BattleEndReason.none);
      expect(battle.playerWon, isFalse);
    });

    test('nothing happens in a battle that has been retreated from', () {
      final battle = battleWith(<BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);
      battle.retreat();
      final left = battle.secondsLeft;
      final standing = battle.playerUnits.length;

      battle.tick(10);

      expect(battle.secondsLeft, left, reason: 'the clock is frozen');
      expect(battle.playerUnits, hasLength(standing));
    });

    test('retreating twice costs nothing the second time', () {
      final battle = battleWith(<BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);

      battle.retreat();
      final again = battle.retreat();

      expect(again, RetreatLosses.none);
      expect(battle.playerUnits, hasLength(6), reason: 'no second helping');
    });

    test('a battle already decided cannot be retreated from', () {
      final battle = battleWith(<BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);
      battle.units.removeWhere((unit) => unit.side == BattleRole.defense);
      battle.tick(0.1);
      expect(battle.isOver, isTrue);

      final losses = battle.retreat();

      expect(losses, RetreatLosses.none);
      expect(battle.hasRetreated, isFalse);
      expect(battle.playerUnits, hasLength(8), reason: 'nobody caught');
    });
  });

  group('5b. a retreat with too few troops to catch anybody', () {
    test('the lone unit is hurt for 30% of full health, not destroyed', () {
      final lone = playerUnit(UnitType.infantry);
      final battle = battleWith(<BattleUnit>[lone, enemyUnit(UnitType.archer)]);

      final losses = battle.retreat();

      expect(lone.health, 70, reason: 'a flat 30 off full health');
      expect(battle.units, contains(lone), reason: 'still standing');
      expect(battle.lossesOf(BattleRole.offense), 0);
      expect(losses.caught, 1);
      expect(losses.destroyed, 0);
      expect(losses.hurt, 1);
    });

    test('a retreat is never free, however small the army', () {
      final lone = playerUnit(UnitType.infantry);
      final battle = battleWith(<BattleUnit>[lone, enemyUnit(UnitType.archer)]);

      battle.retreat();

      expect(lone.health, lessThan(fullHealth));
    });

    test('an already battered lone unit can be finished off by it', () {
      final nearlyGone = playerUnit(UnitType.infantry, health: 25);
      final battle = battleWith(<BattleUnit>[
        nearlyGone,
        enemyUnit(UnitType.archer),
      ]);

      final losses = battle.retreat();

      expect(nearlyGone.health, 0);
      expect(battle.units, isNot(contains(nearlyGone)));
      expect(battle.lossesOf(BattleRole.offense), 1);
      expect(losses.destroyed, 1);
      expect(losses.hurt, 0);
    });

    test('a lone troop among Ladders still takes the flat damage', () {
      final lone = playerUnit(UnitType.infantry);
      final ladder = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.ladder,
        side: BattleRole.offense,
        position: const Offset(100, 150),
        isFixedInPlace: true,
      );
      final battle = battleWith(<BattleUnit>[
        lone,
        ladder,
        enemyUnit(UnitType.archer),
      ]);

      battle.retreat();

      expect(lone.health, 70);
      expect(ladder.health, fullHealth, reason: 'equipment is not hurt');
    });

    test('two troops are caught the ordinary way, not the flat way', () {
      final troops = <BattleUnit>[
        playerUnit(UnitType.infantry),
        playerUnit(UnitType.infantry),
      ];
      final battle = battleWith(<BattleUnit>[
        ...troops,
        enemyUnit(UnitType.archer),
      ]);

      final losses = battle.retreat();

      expect(losses.caught, 1);
      expect(losses.destroyed, 1);
      expect(battle.playerUnits, hasLength(1));
      expect(
        battle.playerUnits.single.health,
        fullHealth,
        reason: 'the one not caught is untouched',
      );
    });
  });

  group('3. the back gesture during a battle', () {
    testWidgets('it shows the retreat popup instead of leaving', (
      tester,
    ) async {
      await pumpBattleScreen(tester, <BattleUnit>[
        playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);

      await pressDeviceBack(tester);

      expect(find.byType(RetreatDialog), findsOneWidget);
      expect(find.text(RetreatDialog.title), findsOneWidget);
      expect(find.text(RetreatDialog.warning), findsOneWidget);
      expect(
        find.byType(BattleScreen),
        findsOneWidget,
        reason: 'the battle screen is still up',
      );
    });

    testWidgets('the gesture works normally once the battle is decided', (
      tester,
    ) async {
      final battle = await pumpTripIntoBattle(tester, infantry: 2);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(minutes: 1));
      }
      expect(battle.isOver, isTrue);
      expect(find.text(BattleResultPanel.defeatMessage), findsOneWidget);

      await pressDeviceBack(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RetreatDialog), findsNothing);
      expect(find.byType(BattleScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
    });
  });

  group('4. retreat Cancel', () {
    testWidgets('it closes the popup and the battle carries on', (
      tester,
    ) async {
      final battle = await pumpBattleScreen(tester, <BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);
      await pressDeviceBack(tester);

      await pressRetreatButton(tester, Icons.close);

      expect(find.byType(RetreatDialog), findsNothing);
      expect(find.byType(BattleScreen), findsOneWidget);
      expect(battle.hasRetreated, isFalse);
      expect(battle.playerUnits, hasLength(8), reason: 'nobody caught');

      final before = battle.clockSeconds;
      await tester.pump(const Duration(seconds: 2));
      expect(battle.clockSeconds, before - 2);
      expect(find.text('4:58'), findsOneWidget);
    });

    testWidgets('the popup can be dismissed by backing out of it', (
      tester,
    ) async {
      final battle = await pumpBattleScreen(tester, <BattleUnit>[
        for (var i = 0; i < 8; i++) playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);
      await pressDeviceBack(tester);
      expect(find.byType(RetreatDialog), findsOneWidget);

      await pressDeviceBack(tester);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(RetreatDialog), findsNothing);
      expect(find.byType(BattleScreen), findsOneWidget);
      expect(battle.hasRetreated, isFalse);
    });
  });

  group('5. retreat Confirm', () {
    testWidgets('it pays the attrition and goes back to the base', (
      tester,
    ) async {
      final battle = await pumpTripIntoBattle(tester, infantry: 8);
      expect(battle.playerUnits, hasLength(8));

      await pressDeviceBack(tester);
      expect(find.byType(RetreatDialog), findsOneWidget);

      await pressRetreatButton(tester, Icons.check);

      expect(find.byType(RetreatDialog), findsNothing);
      expect(find.byType(BattleScreen), findsNothing);
      expect(find.byType(DeploymentScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);

      expect(battle.hasRetreated, isTrue);
      expect(battle.playerUnits, hasLength(6));
      expect(battle.lossesOf(BattleRole.offense), 2);
      expect(battle.outcome, BattleOutcome.undecided);
      expect(find.text(BattleResultPanel.victoryMessage), findsNothing);
      expect(find.text(BattleResultPanel.defeatMessage), findsNothing);
    });

    testWidgets('the base screen is the one the player set out from', (
      tester,
    ) async {
      await pumpTripIntoBattle(tester, infantry: 8);

      await pressDeviceBack(tester);
      await pressRetreatButton(tester, Icons.check);

      expect(
        find.text(GameStrings.dayNumber.fill(<Object?>[1])),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(GameButton, GameStrings.launchAttack.text),
        findsOneWidget,
      );
    });
  });

  group('the retreat popup itself', () {
    testWidgets('its buttons are the same way round as the attack popup', (
      tester,
    ) async {
      await pumpBattleScreen(tester, <BattleUnit>[
        playerUnit(UnitType.infantry),
        enemyUnit(UnitType.archer),
      ]);
      await pressDeviceBack(tester);

      final cancel = tester.getCenter(find.byIcon(Icons.close));
      final confirm = tester.getCenter(find.byIcon(Icons.check));

      expect(cancel.dx, lessThan(confirm.dx), reason: 'cancel on the left');
      expect(find.text(GameStrings.cancel.text), findsOneWidget);
      expect(find.text(GameStrings.confirm.text), findsOneWidget);
    });
  });
}
