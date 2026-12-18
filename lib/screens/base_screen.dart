import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../audio/screen_music.dart';
import '../battle/battle_config.dart';
import '../battle/attack_result.dart';
import '../battle/battle_setup.dart';
import '../battle/campaign_ai.dart';
import '../battle/debug_battle.dart';
import '../game/base_game.dart';
import '../game/earn_gold_config.dart' show currentCampaign;
import '../game/earn_gold_debug.dart';
import '../settings/debug_mode.dart';
import '../settings/settings_store.dart';
import '../state/campaign_progress.dart';
import '../state/enemy_ai.dart';
import '../state/game_state.dart';
import '../text/game_strings.dart';
import '../widgets/ai_attack_warning_dialog.dart';
import '../widgets/base_hud.dart';
import '../widgets/debug_options_row.dart';
import '../widgets/launch_attack_dialog.dart';
import '../widgets/view_army_dialog.dart';
import 'battle_screen.dart';
import 'credit_roll_screen.dart';
import 'day_transition_screen.dart';
import 'deployment_screen.dart';
import 'earn_gold_screen.dart';
import 'raise_army_screen.dart';
import 'settings_screen.dart';

class BaseScreen extends StatefulWidget {
  BaseScreen({
    required this.gameState,
    this.progress,
    this.ai,
    SettingsStore? settings,
    super.key,
  }) : settings = settings ?? SettingsStore();

  final GameState gameState;

  final SettingsStore settings;

  final EnemyAi? ai;

  final CampaignProgress? progress;

  @override
  State<BaseScreen> createState() => _BaseScreenState();
}

class _BaseScreenState extends State<BaseScreen>
    with ScreenMusicMixin<BaseScreen> {
  late final BaseGame _game = BaseGame();

  @override
  ScreenMusic get screenMusic => ScreenMusic.base;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAiDay());
    DebugMode.isOn.addListener(_onDebugModeChanged);
  }

  @override
  void dispose() {
    DebugMode.isOn.removeListener(_onDebugModeChanged);
    super.dispose();
  }

  void _onDebugModeChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  static const Duration messageDuration = Duration(seconds: 2);

  static const double messageWidth = 360;

  void _showMessage(String message, {Color? background}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: messageDuration,
          behavior: SnackBarBehavior.floating,
          width: messageWidth,
          backgroundColor: background,
        ),
      );
  }

  static const Color messageBlack = Color(0xFF000000);

  Future<void> _earnGold() async {
    if (!widget.gameState.canEarnGold) {
      _showMessage(GameStrings.noEarnGoldAttemptsLeft.text);
      return;
    }
    widget.gameState.useEarnGoldAttempt();
    await Navigator.of(context).push(
      EarnGoldScreen.route(
        gameState: widget.gameState,
        settings: widget.settings,
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      SettingsScreen.route(
        settings: widget.settings,
        gameState: widget.gameState,
      ),
    );
  }

  Future<void> _viewArmy() {
    return ViewArmyDialog.show(context: context, army: widget.gameState.army);
  }

  Future<void> _raiseArmy() async {
    await Navigator.of(
      context,
    ).push(RaiseArmyScreen.route(gameState: widget.gameState));
  }

  Future<void> _launchAttack() async {
    if (widget.gameState.hasRetreatedToday) {
      _showMessage(GameStrings.armyExhausted.text, background: messageBlack);
      return;
    }
    playerBattleRole = BattleRole.offense;
    final enemyRoster =
        widget.ai?.homeRoster ?? knownEnemyRosterFor(currentCampaign);
    if (enemyRoster != null) {
      final confirmed = await LaunchAttackDialog.show(
        context: context,
        playerUnits: widget.gameState.totalTroops,
        enemyRoster: enemyRoster,
      );
      if (!confirmed || !mounted) {
        return;
      }
    }
    final result = AttackResult();
    await Navigator.of(context).push(
      DeploymentScreen.route(
        gameState: widget.gameState,
        progress: widget.progress,
        ai: widget.ai,
        attackResult: result,
      ),
    );
    await _applyTheDayRule(result);
  }

  Future<void> _applyTheDayRule(AttackResult result) async {
    if (!mounted) {
      return;
    }
    if (!result.endsTheDay) {
      return;
    }
    await _announceTheNewDay();
  }

  Future<void> _endTurn() async {
    widget.gameState.advanceToNextDay();
    await _announceTheNewDay();
  }

  Future<void> _announceTheNewDay() async {
    await Navigator.of(
      context,
    ).push(DayTransitionScreen.route(day: widget.gameState.day));
    if (!mounted) {
      return;
    }
    await _runAiDay();
  }

  Future<void> _runAiDay() async {
    final ai = widget.ai;
    if (ai == null || !mounted) {
      return;
    }
    final isAttacking = ai.startDay(
      widget.gameState.day,
      playerUnits: widget.gameState.totalUnits,
      playerRoster: widget.gameState.roster,
    );
    if (!isAttacking || !mounted) {
      return;
    }
    await _defendAgainstAi(ai);
  }

  Future<void> _defendAgainstAi(EnemyAi ai) async {
    await AiAttackWarningDialog.show(context: context);
    if (!mounted) {
      return;
    }
    playerBattleRole = BattleRole.defense;
    await Navigator.of(context).push(
      DeploymentScreen.route(
        gameState: widget.gameState,
        progress: widget.progress,
        ai: ai,
      ),
    );
  }

  void _toggleGoldInfo() {
    setState(() => debugShowGoldNumbers = !debugShowGoldNumbers);
  }

  Future<void> _startTestBattle() async {
    await Navigator.of(context).push(
      BattleScreen.route(
        battle: buildDebugBattle(),
        leaveInstead: () {
          ScreenMusic.base.play();
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _healEveryUnit() {
    final healed = widget.gameState.healEveryUnit();
    _showMessage(
      healed == 0
          ? GameStrings.nothingToHeal.text
          : GameStrings.unitsHealed.fill(<Object?>[healed]),
    );
  }

  Future<void> _playCredits() async {
    await Navigator.of(context).push(
      CreditRollScreen.route(
        progress: widget.progress,
        onFinished: () => Navigator.of(context).pop(),
      ),
    );
  }

  Widget? _debugOptions() {
    if (!DebugMode.isOn.value) {
      return null;
    }
    return DebugOptionsRow(
      showGoldNumbers: debugShowGoldNumbers,
      onGoldInfo: _toggleGoldInfo,
      onTestBattle: _startTestBattle,
      onHealAllUnits: _healEveryUnit,
      onCredits: _playCredits,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GameWidget<BaseGame>(
        game: _game,
        overlayBuilderMap: {
          BaseGame.hudOverlay: (context, game) => BaseHud(
            gameState: widget.gameState,
            onViewArmy: _viewArmy,
            onEarnGold: _earnGold,
            onRaiseArmy: _raiseArmy,
            onEndTurn: _endTurn,
            onLaunchAttack: _launchAttack,
            onSettings: _openSettings,
            debugOptions: _debugOptions(),
          ),
        },
        initialActiveOverlays: const [BaseGame.hudOverlay],
      ),
    );
  }
}
