import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/battle/path_config.dart';
import 'package:nha_hau_le/battle/battle_field.dart';
import 'package:nha_hau_le/battle/castle_design.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/screens/victory_screen.dart';
import 'package:nha_hau_le/widgets/ai_attack_warning_dialog.dart';
import 'package:nha_hau_le/text/game_strings.dart';
import 'package:nha_hau_le/widgets/confirm_choice_buttons.dart';

Future<void> useLandscapeScreen(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1920, 1080);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Rect get frontWallStone =>
    BattleField.defenderCastle.outerRing.wallOn(CastleSide.west);

Rect get frontGateway => BattleField.defenderCastle.frontGate.rect;

Offset get frontWallSpot =>
    Offset(frontWallStone.center.dx, frontWallStone.top + 40);

double get stoppedOutsideFrontWall =>
    frontWallStone.left - BattleField.unitRadius;

double get stoppedInsideFrontWall =>
    frontWallStone.right + BattleField.unitRadius;

const int campaignWithoutReactionDelay = 99;

class FixedRandom implements Random {
  const FixedRandom({this.intValue = 0, this.doubleValue = 0});

  final int intValue;

  final double doubleValue;

  @override
  int nextInt(int max) => intValue.clamp(0, max - 1);

  @override
  double nextDouble() => doubleValue;

  @override
  bool nextBool() => false;
}

const FixedRandom fixedPlanRandom = FixedRandom();

Future<void> pressLaunchAttackButton(WidgetTester tester, IconData icon) async {
  final button = find.descendant(
    of: find.byType(ConfirmChoiceButtons),
    matching: find.byIcon(icon),
  );
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void expectNearSpot(
  Offset? actual,
  Offset expected, {
  String? reason,
  double within = pathCellSize,
}) {
  expect(actual, isNotNull, reason: reason);
  expect(
    (actual! - expected).distance,
    lessThanOrEqualTo(within),
    reason: '${reason ?? 'spot'}: expected near $expected, got $actual',
  );
}

Future<void> waitForVictoryScreen(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> tapVictoryScreen(WidgetTester tester) async {
  await waitForVictoryScreen(tester);
  expect(
    find.byType(VictoryScreen),
    findsOneWidget,
    reason: 'a won battle shows the victory screen',
  );
  await tester.tap(find.byType(VictoryScreen));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

String get victoryHeadline => GameStrings.victoryHeadline.text;

Future<void> dismissAiAttackWarning(WidgetTester tester) async {
  if (find.byType(AiAttackWarningDialog).evaluate().isEmpty) {
    return;
  }
  await tester.tap(find.widgetWithText(ElevatedButton, GameStrings.ok.text));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> waitOutTheIntro(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(seconds: 10));
  }
  await tester.pump(introFadeOut);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}
