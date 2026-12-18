import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/battle_setup.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/earn_gold_debug.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/settings_screen.dart';
import 'package:nha_hau_le/settings/debug_mode.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/base_hud.dart';
import 'package:nha_hau_le/widgets/debug_options_row.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

GameState withAnArmy() {
  final gameState = GameState()..addGold(100000);
  gameState.buyUnits(<UnitType, int>{UnitType.infantry: 2});
  return gameState;
}

Future<GameState> pumpBaseScreen(
  WidgetTester tester, {
  GameState? gameState,
}) async {
  await useLandscapeScreen(tester);
  final state = gameState ?? withAnArmy();
  await tester.pumpWidget(MaterialApp(home: BaseScreen(gameState: state)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  return state;
}

double viewArmyY(WidgetTester tester) =>
    tester.getCenter(find.text(GameStrings.viewArmy.text)).dy;

double actionsY(WidgetTester tester) => tester
    .getCenter(find.widgetWithText(GameButton, GameStrings.endTurn.text))
    .dy;

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentLanguage = GameLanguage.vietnamese;
    DebugMode.reset();
    debugShowGoldNumbers = false;
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  tearDown(() {
    currentLanguage = GameLanguage.vietnamese;
    DebugMode.reset();
    debugShowGoldNumbers = false;
    currentCampaign = 1;
    playerBattleRole = BattleRole.offense;
  });

  group('the Defend Base (debug) button is gone', () {
    testWidgets('nothing on the screen is it, and nothing names it', (
      tester,
    ) async {
      await pumpBaseScreen(tester);

      final labels = tester
          .widgetList<GameButton>(find.byType(GameButton))
          .map((button) => button.label)
          .toList();
      expect(labels, hasLength(4));
      expect(labels.any((label) => label.contains('gỡ lỗi')), isFalse);
      expect(labels.any((label) => label.contains('debug')), isFalse);
      expect(GameStrings.byKey.keys, isNot(contains('defendBaseDebug')));
    });

    testWidgets('and Debug Mode does not bring it back', (tester) async {
      DebugMode.turnOn();
      await pumpBaseScreen(tester);

      expect(find.byType(DebugOptionsRow), findsOneWidget);
      expect(find.byType(GameButton), findsNWidgets(4));
    });
  });

  group('Debug Mode off', () {
    testWidgets('View Army sits above the four actions, which are at the '
        'bottom', (tester) async {
      await pumpBaseScreen(tester);

      expect(find.text(GameStrings.viewArmy.text), findsOneWidget);
      expect(viewArmyY(tester), lessThan(actionsY(tester)));

      final screen = tester.getSize(find.byType(BaseHud));
      final actions = tester.getRect(
        find.widgetWithText(GameButton, GameStrings.endTurn.text),
      );
      expect(screen.height - actions.bottom, lessThan(40));
    });

    testWidgets('and there is no debug row between them', (tester) async {
      await pumpBaseScreen(tester);

      expect(find.byType(DebugOptionsRow), findsNothing);
    });

    testWidgets('the four actions stay in the design\'s order', (tester) async {
      await pumpBaseScreen(tester);

      final labels = tester
          .widgetList<GameButton>(find.byType(GameButton))
          .map((button) => button.label)
          .toList();
      expect(labels, <String>[
        GameStrings.earnGold.text,
        GameStrings.raiseArmy.text,
        GameStrings.endTurn.text,
        GameStrings.launchAttack.text,
      ]);
    });
  });

  group('Debug Mode on', () {
    testWidgets('View Army, then the four debug options, then the four '
        'actions', (tester) async {
      DebugMode.turnOn();
      await pumpBaseScreen(tester);

      final debugRow = tester.getCenter(find.byType(DebugOptionsRow)).dy;
      expect(viewArmyY(tester), lessThan(debugRow));
      expect(debugRow, lessThan(actionsY(tester)));

      final screen = tester.getSize(find.byType(BaseHud));
      final actions = tester.getRect(
        find.widgetWithText(GameButton, GameStrings.endTurn.text),
      );
      expect(screen.height - actions.bottom, lessThan(40));
    });

    testWidgets('and switching Debug Mode off removes the row again', (
      tester,
    ) async {
      DebugMode.turnOn();
      await pumpBaseScreen(tester);
      expect(find.byType(DebugOptionsRow), findsOneWidget);

      DebugMode.turnOff();
      await tester.pump();

      expect(find.byType(DebugOptionsRow), findsNothing);
      expect(viewArmyY(tester), lessThan(actionsY(tester)));
    });

    testWidgets('View Army keeps the look it always had', (tester) async {
      DebugMode.turnOn();
      await pumpBaseScreen(tester);

      final button = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, GameStrings.viewArmy.text),
      );
      expect(
        button.style!.backgroundColor!.resolve(<WidgetState>{}),
        BaseHud.viewArmyColour,
      );
      final box = tester.getSize(
        find.widgetWithText(SizedBox, GameStrings.viewArmy.text),
      );
      expect(box.width, 190);
      expect(box.height, 40);
    });
  });

  group('the Settings gear', () {
    testWidgets('it sits below the Day and Gold panel', (tester) async {
      await pumpBaseScreen(tester);

      final panel = tester.getRect(find.byKey(BaseHud.statusPanelKey));
      final gear = tester.getRect(find.byKey(BaseHud.settingsButtonKey));

      expect(gear.top, greaterThanOrEqualTo(panel.bottom - 1));
      expect(gear.center.dy, greaterThan(panel.bottom));
    });

    testWidgets('and is lined up with the panel\'s left edge, not centred', (
      tester,
    ) async {
      await pumpBaseScreen(tester);

      final panel = tester.getRect(find.byKey(BaseHud.statusPanelKey));
      final gear = tester.getRect(find.byKey(BaseHud.settingsButtonKey));
      final screen = tester.getSize(find.byType(BaseHud));

      expect(gear.left, closeTo(panel.left, 1));
      expect(gear.center.dx, lessThan(screen.width * 0.25));
    });

    testWidgets('it keeps its size, and still opens Settings', (tester) async {
      await pumpBaseScreen(tester);

      final icon = tester.widget<Icon>(find.byIcon(Icons.settings));
      expect(icon.size, isNull, reason: 'the default size, as before');

      await tester.tap(find.byKey(BaseHud.settingsButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  });

  testWidgets('it all fits a small landscape phone, with the debug row up', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    DebugMode.turnOn();

    await tester.pumpWidget(
      MaterialApp(home: BaseScreen(gameState: withAnArmy())),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(DebugOptionsRow), findsOneWidget);
    expect(find.byType(GameButton), findsNWidgets(4));
    expect(find.text(GameStrings.viewArmy.text), findsOneWidget);
  });
}
