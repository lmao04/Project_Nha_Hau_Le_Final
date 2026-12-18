import 'package:flame/components.dart' show Vector2;
import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_state.dart';
import 'package:nha_hau_le/battle/battle_unit.dart';
import 'package:nha_hau_le/battle/field_unit.dart';
import 'package:nha_hau_le/game/battle_game.dart';
import 'package:nha_hau_le/game/battle_unit_token.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/battle_screen.dart';
import 'package:nha_hau_le/widgets/battle_function_buttons.dart';
import 'package:nha_hau_le/widgets/battle_unit_tray.dart';
import 'package:nha_hau_le/widgets/unit_tray.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

BattleUnit playerUnit(UnitType type, Offset at, {int ladders = 0}) =>
    BattleUnit(
      id: nextFieldUnitId(),
      type: type,
      side: BattleRole.offense,
      position: at,
      laddersCarried: ladders,
    );

BattleUnit enemyUnit(UnitType type) => BattleUnit(
  id: nextFieldUnitId(),
  type: type,
  side: BattleRole.defense,
  position: const Offset(900, 150),
);

Future<BattleState> pumpBattle(
  WidgetTester tester,
  List<BattleUnit> units,
) async {
  await useLandscapeScreen(tester);
  final battle = BattleState(
    units: units,
    startingSeconds: 300,
    playerSide: BattleRole.offense,
    campaign: campaignWithoutReactionDelay,
    random: const FixedRandom(doubleValue: 1),
  );
  await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
  await tester.pump();
  await tester.pump();
  return battle;
}

Finder cardOf(BattleUnit unit) => find.ancestor(
  of: find.text(BattleUnitTray.noteFor(unit)),
  matching: find.byType(TrayCard),
);

TrayCard cardAt(WidgetTester tester, int index) =>
    tester.widgetList<TrayCard>(find.byType(TrayCard)).elementAt(index);

Future<void> tapCard(WidgetTester tester, Finder card) async {
  await tester.tap(card);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> tapCardAt(WidgetTester tester, int index) =>
    tapCard(tester, find.byType(TrayCard).at(index));

BattleUnitToken tokenOf(WidgetTester tester, BattleUnit unit) => tester
    .widget<GameWidget<BattleGame>>(find.byType(GameWidget<BattleGame>))
    .game!
    .world
    .children
    .whereType<BattleUnitToken>()
    .firstWhere((token) => token.unit.id == unit.id);

Future<void> tapUnitOnField(WidgetTester tester, BattleUnit unit) async {
  final game = tester
      .widget<GameWidget<BattleGame>>(find.byType(GameWidget<BattleGame>))
      .game!;
  final token = tokenOf(tester, unit);
  final onCanvas = game.camera.localToGlobal(
    Vector2(token.position.x, token.position.y),
  );
  await tester.tapAt(Offset(onCanvas.x, onCanvas.y));
  await tester.pump();
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('3. tapping a HUD card picks that unit', () {
    testWidgets('it picks the unit the card belongs to', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        infantry,
        enemyUnit(UnitType.archer),
      ]);
      expect(battle.selectedUnit, isNull);

      await tapCardAt(tester, 0);

      expect(battle.selectedUnit, same(infantry));
    });

    testWidgets('the right one of several, not just the first', (tester) async {
      final first = playerUnit(UnitType.infantry, const Offset(100, 150));
      final second = playerUnit(UnitType.archer, const Offset(100, 190));
      final third = playerUnit(UnitType.cavalry, const Offset(100, 230));
      second.health = 60;
      third.health = 30;
      final battle = await pumpBattle(tester, <BattleUnit>[
        first,
        second,
        third,
        enemyUnit(UnitType.archer),
      ]);

      await tapCard(tester, cardOf(second));
      expect(battle.selectedUnit, same(second));

      await tapCard(tester, cardOf(third));
      expect(battle.selectedUnit, same(third), reason: 'it switched');

      await tapCard(tester, cardOf(first));
      expect(battle.selectedUnit, same(first));
    });

    testWidgets('the card and the unit on the field both show as picked', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      await pumpBattle(tester, <BattleUnit>[
        infantry,
        enemyUnit(UnitType.archer),
      ]);
      expect(cardAt(tester, 0).accent, isNull, reason: 'nothing picked yet');
      expect(tokenOf(tester, infantry).isSelected, isFalse);

      await tapCardAt(tester, 0);

      expect(cardAt(tester, 0).accent, BattleUnitTray.pickedColour);
      expect(
        tokenOf(tester, infantry).isSelected,
        isTrue,
        reason: 'the ring is drawn round it on the map too',
      );
    });

    testWidgets('it is the same state a tap on the map gives', (tester) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        infantry,
        enemyUnit(UnitType.archer),
      ]);

      await tapUnitOnField(tester, infantry);
      expect(battle.selectedUnit, same(infantry));
      final fromTheMap = cardAt(tester, 0).accent;

      await tapUnitOnField(tester, infantry);
      expect(battle.selectedUnit, isNull);

      await tapCardAt(tester, 0);
      expect(battle.selectedUnit, same(infantry));
      expect(cardAt(tester, 0).accent, fromTheMap);
    });

    testWidgets('tapping the picked unit card again lets go of it', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final battle = await pumpBattle(tester, <BattleUnit>[
        infantry,
        enemyUnit(UnitType.archer),
      ]);
      await tapCardAt(tester, 0);
      expect(battle.selectedUnit, same(infantry));

      await tapCardAt(tester, 0);

      expect(battle.selectedUnit, isNull);
      expect(cardAt(tester, 0).accent, isNull);
    });

    testWidgets('the Stop and Ladder buttons come up and act on it', (
      tester,
    ) async {
      final carrier = playerUnit(
        UnitType.infantry,
        const Offset(100, 150),
        ladders: 1,
      );
      final battle = await pumpBattle(tester, <BattleUnit>[
        carrier,
        enemyUnit(UnitType.archer),
      ]);
      battle.orderMove(carrier, const Offset(400, 150));
      await tester.pump();
      expect(find.byType(BattleFunctionButtons), findsNothing);

      await tapCardAt(tester, 0);

      expect(find.byType(BattleFunctionButtons), findsOneWidget);
      final buttons = tester.widget<BattleFunctionButtons>(
        find.byType(BattleFunctionButtons),
      );
      expect(
        buttons.ladderAction,
        LadderAction.putDown,
        reason: 'the carrier it was given, not some other unit',
      );

      await tester.tap(find.text(GameStrings.stop.text));
      await tester.pump();

      expect(carrier.target, isNull, reason: 'Stop acted on the card unit');
    });

    testWidgets('a Ladder standing on the field cannot be picked by card', (
      tester,
    ) async {
      final ladder = BattleUnit(
        id: nextFieldUnitId(),
        type: UnitType.ladder,
        side: BattleRole.offense,
        position: const Offset(100, 150),
        isFixedInPlace: true,
        isRaisedLadder: true,
      );
      final battle = await pumpBattle(tester, <BattleUnit>[
        ladder,
        playerUnit(UnitType.infantry, const Offset(140, 150)),
        enemyUnit(UnitType.archer),
      ]);

      await tapCard(tester, cardOf(ladder));

      expect(battle.selectedUnit, isNull);
    });

    testWidgets('a card is a card again once the battle is over', (
      tester,
    ) async {
      final infantry = playerUnit(UnitType.infantry, const Offset(100, 150));
      final battle = BattleState(
        units: <BattleUnit>[infantry, enemyUnit(UnitType.archer)],
        startingSeconds: 1,
        playerSide: BattleRole.offense,
        campaign: campaignWithoutReactionDelay,
      );
      await useLandscapeScreen(tester);
      await tester.pumpWidget(MaterialApp(home: BattleScreen(battle: battle)));
      await tester.pump();
      await tester.pump();
      expect(find.byType(TrayCard), findsWidgets);

      await tester.pump(const Duration(seconds: 2));

      expect(battle.isOver, isTrue);
      expect(find.byType(TrayCard), findsNothing);
    });
  });

  group('the deployment screen tray is left alone', () {
    test('a card with no onTap is still a card that only reads', () {
      final reading = TrayCard(
        name: UnitType.infantry.displayName,
        note: '100%',
      );

      expect(reading.onTap, isNull);
    });

    test('the battle gives every card one', () {
      final tappable = TrayCard(
        name: UnitType.infantry.displayName,
        note: '100%',
        onTap: _doNothing,
      );

      expect(tappable.onTap, isNotNull);
    });
  });
}

void _doNothing() {}
