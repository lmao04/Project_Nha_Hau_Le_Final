import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/army/unit_type.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/battle/battle_config.dart';
import 'package:nha_hau_le/battle/campaign_ai.dart';
import 'package:nha_hau_le/game/earn_gold_config.dart';
import 'package:nha_hau_le/screens/base_screen.dart';
import 'package:nha_hau_le/screens/deployment_screen.dart';
import 'package:nha_hau_le/state/game_state.dart';
import 'package:nha_hau_le/widgets/confirm_choice_buttons.dart';
import 'package:nha_hau_le/widgets/game_button.dart';
import 'package:nha_hau_le/widgets/launch_attack_dialog.dart';

import 'test_helpers.dart';
import 'package:nha_hau_le/text/game_strings.dart';

final List<bool> answers = <bool>[];

Future<LaunchAttackDialog> pumpPopup(
  WidgetTester tester, {
  required int playerUnits,
  Map<UnitType, int> enemyRoster = placeholderEnemyRoster,
}) async {
  await useLandscapeScreen(tester);
  answers.clear();

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () async {
              answers.add(
                await LaunchAttackDialog.show(
                  context: context,
                  playerUnits: playerUnits,
                  enemyRoster: enemyRoster,
                ),
              );
            },
            child: const Text('open it'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open it'));
  await tester.pumpAndSettle();

  return tester.widget<LaunchAttackDialog>(find.byType(LaunchAttackDialog));
}

Future<void> pressPopupButton(WidgetTester tester, IconData icon) =>
    pressLaunchAttackButton(tester, icon);

Finder popupButtonLabel(String label) => find.descendant(
  of: find.byType(ConfirmChoiceButtons),
  matching: find.text(label),
);

void useSmallLandscapeScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1600, 720);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<GameState> tapLaunchAttack(
  WidgetTester tester,
  Map<UnitType, int> owned,
) async {
  await useLandscapeScreen(tester);
  final gameState = GameState()..addGold(1000000);
  if (owned.isNotEmpty) {
    gameState.buyUnits(owned);
  }

  await tester.pumpWidget(MaterialApp(home: BaseScreen(gameState: gameState)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));

  await tester.tap(
    find.widgetWithText(GameButton, GameStrings.launchAttack.text),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));

  return gameState;
}

void main() {
  setUp(() {
    AudioManager.instance.enabled = false;
    currentCampaign = 1;
  });

  tearDown(() {
    currentCampaign = 1;
  });

  group('the numbers behind the popup', () {
    test('the placeholder enemy is 12 units', () {
      expect(totalUnitsIn(placeholderEnemyRoster), 12);
    });

    test('an empty roster counts as nothing', () {
      expect(totalUnitsIn(const <UnitType, int>{}), 0);
    });

    test('every line of a roster counts, Ladders included', () {
      expect(
        totalUnitsIn(const <UnitType, int>{
          UnitType.infantry: 2,
          UnitType.ladder: 3,
        }),
        5,
      );
    });

    test('the ENEMY total is still the whole roster, Ladders and all', () {
      expect(
        totalUnitsIn(campaignTwoAttackBaseForce),
        8,
        reason: '7 troops and a Ladder',
      );
      expect(
        campaignTwoAttackBaseForce[UnitType.ladder],
        1,
        reason: 'an AI really does own a Ladder, so this case is live',
      );
    });

    test('campaigns 1 and 2 have a known enemy, campaign 3 does not', () {
      expect(knownEnemyRosterFor(1), campaignOneGarrison);
      expect(knownEnemyRosterFor(2), placeholderEnemyRoster);
      expect(knownEnemyRosterFor(3), isNull);
      expect(knownEnemyRosterFor(99), isNull, reason: 'no such campaign');
    });

    test('the lower-army line is drawn at the enemy count plus one', () {
      bool lower(int playerUnits) =>
          playerArmyIsLower(playerUnits: playerUnits, enemyUnits: 12);

      expect(lower(11), isTrue, reason: 'fewer');
      expect(lower(12), isTrue, reason: 'level');
      expect(lower(13), isTrue, reason: 'one ahead is still not enough');
      expect(lower(14), isFalse, reason: 'two ahead');
      expect(lower(40), isFalse);
    });
  });

  group('1. the wording the popup picks', () {
    testWidgets('an army at the enemy count plus one reads as the lower one', (
      tester,
    ) async {
      final popup = await pumpPopup(tester, playerUnits: 13);

      expect(popup.armyIsLower, isTrue);
      expect(find.text(LaunchAttackDialog.lowerArmyMessage), findsOneWidget);
      expect(find.text(LaunchAttackDialog.engagingMessage), findsNothing);
    });

    testWidgets('one more than that reads as engaging the enemy', (
      tester,
    ) async {
      final popup = await pumpPopup(tester, playerUnits: 14);

      expect(popup.armyIsLower, isFalse);
      expect(find.text(LaunchAttackDialog.engagingMessage), findsOneWidget);
      expect(find.text(LaunchAttackDialog.lowerArmyMessage), findsNothing);
    });

    testWidgets('an empty army reads as the lower one', (tester) async {
      await pumpPopup(tester, playerUnits: 0);

      expect(find.text(LaunchAttackDialog.lowerArmyMessage), findsOneWidget);
    });

    testWidgets('the enemy roster, the total and the question are all there', (
      tester,
    ) async {
      await pumpPopup(tester, playerUnits: 3);

      expect(find.text(UnitType.infantry.displayName), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text(UnitType.archer.displayName), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      expect(find.text(UnitType.cavalry.displayName), findsOneWidget);
      expect(find.text(UnitType.onager.displayName), findsOneWidget);
      expect(find.text('1'), findsNWidgets(2), reason: 'Cavalry and Onager');
      expect(find.text(UnitType.ladder.displayName), findsNothing);

      expect(
        find.text(GameStrings.totalEnemyUnits.fill(<Object?>[12])),
        findsOneWidget,
      );
      expect(find.text(LaunchAttackDialog.question), findsOneWidget);
    });

    testWidgets('the roster list follows the roster it is given', (
      tester,
    ) async {
      final popup = await pumpPopup(
        tester,
        playerUnits: 1,
        enemyRoster: const <UnitType, int>{
          UnitType.cavalry: 4,
          UnitType.onager: 2,
        },
      );

      expect(popup.enemyUnits, 6);
      expect(
        find.text(GameStrings.totalEnemyUnits.fill(<Object?>[6])),
        findsOneWidget,
      );
      expect(find.text(UnitType.cavalry.displayName), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text(UnitType.onager.displayName), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text(UnitType.infantry.displayName), findsNothing);
      expect(find.text(UnitType.archer.displayName), findsNothing);
    });

    testWidgets('it is centred and covers about half the screen', (
      tester,
    ) async {
      await pumpPopup(tester, playerUnits: 5);

      final panel = tester.getRect(find.byType(ConfirmChoiceButtons));
      final popup = tester.getRect(
        find
            .ancestor(
              of: find.byType(ConfirmChoiceButtons),
              matching: find.byType(SizedBox),
            )
            .first,
      );

      expect(popup.width, closeTo(960 * 0.5, 0.5));
      expect(popup.height, closeTo(540 * 0.5, 0.5));
      expect(popup.center.dx, closeTo(960 / 2, 0.5), reason: 'centred across');
      expect(popup.center.dy, closeTo(540 / 2, 0.5), reason: 'centred down');
      expect(panel.width, lessThan(popup.width), reason: 'inside the popup');
    });
  });

  group('1b. the popup fits a small phone', () {
    testWidgets('it fits a short landscape phone without overflow', (
      tester,
    ) async {
      useSmallLandscapeScreen(tester);
      answers.clear();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  answers.add(
                    await LaunchAttackDialog.show(
                      context: context,
                      playerUnits: 2,
                      enemyRoster: placeholderEnemyRoster,
                    ),
                  );
                },
                child: const Text('open it'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open it'));
      await tester.pumpAndSettle();

      expect(find.byType(LaunchAttackDialog), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(
        tester.getRect(find.byType(ConfirmChoiceButtons)).top,
        greaterThanOrEqualTo(
          tester.getRect(find.byType(Scrollbar)).bottom - 0.5,
        ),
        reason: 'the buttons sit under the scrolling message',
      );

      await pressPopupButton(tester, Icons.close);
      expect(answers, <bool>[false], reason: 'still usable at this size');
    });

    testWidgets('a roster of every unit type still fits', (tester) async {
      useSmallLandscapeScreen(tester);
      answers.clear();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => LaunchAttackDialog.show(
                  context: context,
                  playerUnits: 2,
                  enemyRoster: const <UnitType, int>{
                    UnitType.infantry: 9,
                    UnitType.archer: 9,
                    UnitType.cavalry: 9,
                    UnitType.ladder: 9,
                    UnitType.onager: 9,
                  },
                ),
                child: const Text('open it'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open it'));
      await tester.pumpAndSettle();

      expect(find.byType(LaunchAttackDialog), findsOneWidget);
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('the total and the question scroll with the roster', (
      tester,
    ) async {
      await pumpPopup(tester, playerUnits: 2);

      final scroller = find.byType(Scrollable);
      expect(scroller, findsOneWidget);
      expect(
        find.descendant(
          of: scroller,
          matching: find.byType(ConfirmChoiceButtons),
        ),
        findsNothing,
        reason: 'the buttons are outside the scrolling message now',
      );
      expect(
        find.descendant(
          of: scroller,
          matching: find.text(GameStrings.totalEnemyUnits.fill(<Object?>[12])),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: scroller,
          matching: find.text(LaunchAttackDialog.question),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: scroller,
          matching: find.text(UnitType.archer.displayName),
        ),
        findsOneWidget,
      );
    });
  });

  group('2. what the two buttons do', () {
    testWidgets('Cancel closes the popup and answers no', (tester) async {
      await pumpPopup(tester, playerUnits: 5);

      await pressPopupButton(tester, Icons.close);

      expect(find.byType(LaunchAttackDialog), findsNothing);
      expect(answers, <bool>[false]);
    });

    testWidgets('Confirm closes the popup and answers yes', (tester) async {
      await pumpPopup(tester, playerUnits: 5);

      await pressPopupButton(tester, Icons.check);

      expect(find.byType(LaunchAttackDialog), findsNothing);
      expect(answers, <bool>[true]);
    });

    testWidgets('the red cross is on the left and the green tick the right', (
      tester,
    ) async {
      await pumpPopup(tester, playerUnits: 5);

      final cancel = tester.getCenter(find.byIcon(Icons.close));
      final confirm = tester.getCenter(find.byIcon(Icons.check));

      expect(cancel.dx, lessThan(confirm.dx));
      expect(
        cancel.dy,
        greaterThan(tester.getRect(find.byType(Scrollbar)).center.dy),
        reason: 'both buttons come under the writing',
      );
      expect(popupButtonLabel(GameStrings.cancel.text), findsOneWidget);
      expect(popupButtonLabel(GameStrings.confirm.text), findsOneWidget);
      expect(
        tester.getCenter(popupButtonLabel(GameStrings.cancel.text)).dx,
        lessThan(
          tester.getCenter(popupButtonLabel(GameStrings.confirm.text)).dx,
        ),
      );
    });
  });

  group('3. Launch Attack on the base screen', () {
    testWidgets('the popup comes up before the deployment screen', (
      tester,
    ) async {
      await tapLaunchAttack(tester, <UnitType, int>{UnitType.infantry: 2});

      expect(find.byType(LaunchAttackDialog), findsOneWidget);
      expect(
        find.byType(DeploymentScreen),
        findsNothing,
        reason: 'nothing opens until the player has confirmed',
      );
      expect(find.text(LaunchAttackDialog.lowerArmyMessage), findsOneWidget);
    });

    testWidgets('a big army gets the engaging-the-enemy wording', (
      tester,
    ) async {
      await tapLaunchAttack(tester, <UnitType, int>{
        UnitType.infantry: 10,
        UnitType.archer: 4,
      });

      expect(find.text(LaunchAttackDialog.engagingMessage), findsOneWidget);
    });

    testWidgets('the popup counts troops only, NOT Ladders', (tester) async {
      final gameState = await tapLaunchAttack(tester, <UnitType, int>{
        UnitType.infantry: 6,
        UnitType.ladder: 4,
      });

      expect(gameState.totalTroops, 6, reason: 'the Ladders do not count');
      expect(
        gameState.totalUnits,
        10,
        reason: 'the whole-roster count is untouched, for campaign 3s AI',
      );
      expect(find.text(LaunchAttackDialog.lowerArmyMessage), findsOneWidget);
      expect(find.text(LaunchAttackDialog.engagingMessage), findsNothing);
    });

    testWidgets('a roster with no Ladders reads exactly as it used to', (
      tester,
    ) async {
      final gameState = await tapLaunchAttack(tester, <UnitType, int>{
        UnitType.infantry: 6,
      });

      expect(gameState.totalTroops, gameState.totalUnits);
      expect(find.text(LaunchAttackDialog.lowerArmyMessage), findsOneWidget);
    });

    testWidgets('Cancel leaves the player at their base, with nothing spent', (
      tester,
    ) async {
      final gameState = await tapLaunchAttack(tester, <UnitType, int>{
        UnitType.infantry: 2,
      });
      final goldBefore = gameState.gold;

      await pressPopupButton(tester, Icons.close);

      expect(find.byType(LaunchAttackDialog), findsNothing);
      expect(find.byType(DeploymentScreen), findsNothing);
      expect(find.byType(BaseScreen), findsOneWidget);
      expect(gameState.day, 1, reason: 'the day does not move');
      expect(gameState.gold, goldBefore);
      expect(gameState.countOf(UnitType.infantry), 2, reason: 'army untouched');
    });

    testWidgets('Confirm opens the deployment screen', (tester) async {
      final gameState = await tapLaunchAttack(tester, <UnitType, int>{
        UnitType.infantry: 2,
      });

      await pressPopupButton(tester, Icons.check);

      expect(find.byType(LaunchAttackDialog), findsNothing);
      expect(find.byType(DeploymentScreen), findsOneWidget);
      expect(gameState.day, 1, reason: 'the day still ends after the battle');
    });

    testWidgets('a campaign with no known enemy skips the popup', (
      tester,
    ) async {
      currentCampaign = 3;

      await tapLaunchAttack(tester, <UnitType, int>{UnitType.infantry: 2});

      expect(find.byType(LaunchAttackDialog), findsNothing);
      expect(find.byType(DeploymentScreen), findsOneWidget);
    });

    testWidgets('campaign 2 gets the popup as well', (tester) async {
      currentCampaign = 2;

      await tapLaunchAttack(tester, <UnitType, int>{UnitType.infantry: 2});

      expect(find.byType(LaunchAttackDialog), findsOneWidget);
      expect(
        find.text(GameStrings.totalEnemyUnits.fill(<Object?>[12])),
        findsOneWidget,
      );
    });
  });
}
