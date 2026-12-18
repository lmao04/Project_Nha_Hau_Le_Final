import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/game/earn_gold_game.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/campaign_select_screen.dart';
import 'package:nha_hau_le/screens/earn_gold_screen.dart';
import 'package:nha_hau_le/screens/main_menu_screen.dart';
import 'package:nha_hau_le/screens/settings_screen.dart';
import 'package:nha_hau_le/settings/settings_store.dart';
import 'package:nha_hau_le/state/campaign_progress.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/base_hud.dart';
import 'package:nha_hau_le/widgets/campaign_circle.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

Future<SettingsStore> loadedStore() async {
  final store = SettingsStore();
  await store.load();
  return store;
}

Future<void> pumpMenu(WidgetTester tester, SettingsStore settings) async {
  await useLandscapeScreen(tester);
  final progress = CampaignProgress();
  await progress.load();

  await tester.pumpWidget(
    MaterialApp(
      home: MainMenuScreen(progress: progress, settings: settings),
    ),
  );
  await tester.pump();
  await tester.tapAt(const Offset(60, 60));
  await tester.pumpAndSettle();
}

Future<void> tapButton(WidgetTester tester, String label) async {
  await tester.tap(
    find.byWidgetPredicate(
      (widget) => widget is GameButton && widget.label == label,
    ),
  );
}

Future<void> tapCampaignOne(WidgetTester tester) async {
  final circle = tester
      .widgetList<CampaignCircle>(find.byType(CampaignCircle))
      .firstWhere((one) => one.campaign == 1);
  await tester.tap(
    find.descendant(
      of: find.byWidget(circle),
      matching: find.byType(Container),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> walkToTheBase(WidgetTester tester, SettingsStore settings) async {
  await pumpMenu(tester, settings);
  await tapButton(tester, MainMenuScreen.newGameLabel);
  await tester.pumpAndSettle();
  await waitOutTheIntro(tester);
  await tapCampaignOne(tester);
}

Future<EarnGoldGame> walkToEarnGold(
  WidgetTester tester,
  SettingsStore settings,
) async {
  await walkToTheBase(tester, settings);
  await tapButton(tester, GameStrings.earnGold.text);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));

  return tester
      .widget<GameWidget<EarnGoldGame>>(find.byType(GameWidget<EarnGoldGame>))
      .game!;
}

Future<void> settleTimers(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentCampaign = 1;
  });

  tearDown(() => currentCampaign = 1);

  group('1. each link carries the store it was given', () {
    testWidgets('the title screen hands it to Campaign Selection', (
      tester,
    ) async {
      final settings = await loadedStore();
      await pumpMenu(tester, settings);

      await tapButton(tester, MainMenuScreen.newGameLabel);
      await tester.pumpAndSettle();
      await waitOutTheIntro(tester);

      final select = tester.widget<CampaignSelectScreen>(
        find.byType(CampaignSelectScreen),
      );
      expect(select.settings, same(settings));
    });

    testWidgets('Campaign Selection hands it to the base screen', (
      tester,
    ) async {
      final settings = await loadedStore();

      await walkToTheBase(tester, settings);

      final base = tester.widget<BaseScreen>(find.byType(BaseScreen));
      expect(base.settings, same(settings));
    });

    testWidgets('the base screen hands it to the Earn Gold minigame', (
      tester,
    ) async {
      final settings = await loadedStore();

      await walkToEarnGold(tester, settings);

      final minigame = tester.widget<EarnGoldScreen>(
        find.byType(EarnGoldScreen),
      );
      expect(minigame.settings, same(settings));

      await settleTimers(tester);
    });

    testWidgets('and the base screen gear opens that same store', (
      tester,
    ) async {
      final settings = await loadedStore();
      await settings.setMasterVolume(30);
      await walkToTheBase(tester, settings);

      await tester.tap(find.byKey(BaseHud.settingsButtonKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      final screen = tester.widget<SettingsScreen>(find.byType(SettingsScreen));
      expect(screen.settings, same(settings));
      expect(
        screen.settings.masterVolume,
        30,
        reason: 'the slider starts where the player left it, not at 100',
      );
    });
  });

  group('2. so a first-time player really gets the swipe guide', () {
    testWidgets('a fresh phone, played from the title screen', (tester) async {
      final settings = await loadedStore();
      expect(settings.isSwipeGuideDue, isTrue, reason: 'nothing saved yet');

      final game = await walkToEarnGold(tester, settings);

      expect(
        game.guidedSwipes,
        earnGoldGuidedSwipes,
        reason: 'THE BUG OF 2026-12-15: this was 0 on a real phone',
      );
      expect(settings.swipeGuideUsed, isTrue, reason: 'used up on the way in');

      await settleTimers(tester);
    });

    testWidgets('a phone that has already seen it gets no guide', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SettingsStore.swipeGuideUsedKey: true,
      });
      final settings = await loadedStore();
      expect(settings.isSwipeGuideDue, isFalse);

      final game = await walkToEarnGold(tester, settings);

      expect(game.guidedSwipes, 0);

      await settleTimers(tester);
    });
  });
}
