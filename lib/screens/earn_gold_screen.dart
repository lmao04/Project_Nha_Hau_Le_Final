import 'dart:async';

import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';

import '../game/earn_gold_attempt.dart';
import '../game/earn_gold_config.dart'
    show currentCampaign, earnGoldGuidedSwipes, swipeGuideCampaign;
import '../game/earn_gold_game.dart';
import '../settings/settings_store.dart';
import '../state/game_state.dart';
import '../widgets/earn_gold_hud.dart';
import '../widgets/earn_gold_summary.dart';
import '../text/game_strings.dart';

class EarnGoldScreen extends StatefulWidget {
  EarnGoldScreen({
    required this.gameState,
    SettingsStore? settings,
    this.attempt,
    super.key,
  }) : settings = settings ?? SettingsStore();

  final GameState gameState;

  final SettingsStore settings;

  final EarnGoldAttempt? attempt;

  static const Duration summaryDuration = Duration(milliseconds: 1800);

  static const Duration rewardMessageDuration = Duration(milliseconds: 900);

  static Route<void> route({
    required GameState gameState,
    SettingsStore? settings,
  }) {
    return MaterialPageRoute<void>(
      builder: (context) =>
          EarnGoldScreen(gameState: gameState, settings: settings),
    );
  }

  @override
  State<EarnGoldScreen> createState() => _EarnGoldScreenState();
}

class _EarnGoldScreenState extends State<EarnGoldScreen> {
  late final EarnGoldAttempt _attempt = widget.attempt ?? EarnGoldAttempt();

  late final EarnGoldGame _game = EarnGoldGame(
    attempt: _attempt,
    onGoldEarned: _showReward,
    onAttemptFinished: _finishAttempt,
    guidedSwipes: _guidedSwipes,
  );

  int _guidedSwipes = 0;

  @override
  void initState() {
    super.initState();
    final isFirstEver =
        currentCampaign == swipeGuideCampaign &&
        widget.settings.isSwipeGuideDue;
    if (!isFirstEver) {
      return;
    }
    _guidedSwipes = earnGoldGuidedSwipes;
    widget.settings.markSwipeGuideUsed();
  }

  Timer? _returnTimer;
  Timer? _rewardTimer;

  int _earnedShown = 0;

  String? _rewardMessage;

  @override
  void dispose() {
    _returnTimer?.cancel();
    _rewardTimer?.cancel();
    _attempt.dispose();
    super.dispose();
  }

  void _showReward(int amount) {
    _rewardTimer?.cancel();
    setState(
      () => _rewardMessage = GameStrings.goldEarnedNow.fill(<Object?>[amount]),
    );
    _rewardTimer = Timer(EarnGoldScreen.rewardMessageDuration, () {
      if (mounted) {
        setState(() => _rewardMessage = null);
      }
    });
  }

  void _finishAttempt() {
    widget.gameState.addGold(_attempt.earned);
    _rewardTimer?.cancel();
    setState(() {
      _earnedShown = _attempt.earned;
      _rewardMessage = null;
    });
    _game.overlays.remove(EarnGoldGame.hudOverlay);
    _game.overlays.add(EarnGoldGame.summaryOverlay);
    _returnTimer = Timer(EarnGoldScreen.summaryDuration, _returnToBase);
  }

  void _returnToBase() {
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameWidget<EarnGoldGame>(
        game: _game,
        overlayBuilderMap: {
          EarnGoldGame.hudOverlay: (context, game) => EarnGoldHud(
            attempt: _attempt,
            attemptsLeft: widget.gameState.earnGoldAttemptsLeft,
            rewardMessage: _rewardMessage,
          ),
          EarnGoldGame.summaryOverlay: (context, game) =>
              EarnGoldSummary(earned: _earnedShown),
        },
        initialActiveOverlays: const [EarnGoldGame.hudOverlay],
      ),
    );
  }
}
