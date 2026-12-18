import 'dart:async';

import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';

import '../audio/screen_music.dart';
import '../battle/attack_result.dart';
import '../battle/battle_aftermath.dart';
import '../battle/battle_state.dart';
import '../battle/battle_survivors.dart';
import '../game/battle_game.dart';
import '../game/field_backdrop.dart';
import '../game/field_camera.dart';
import '../widgets/battle_hud.dart';
import '../widgets/field_minimap.dart';
import '../widgets/no_retreat_message.dart';
import '../state/campaign_progress.dart';
import '../state/enemy_ai.dart';
import '../state/game_state.dart';
import 'campaign_select_screen.dart';
import 'credit_roll_screen.dart';
import 'main_menu_screen.dart';
import 'victory_screen.dart';
import '../widgets/retreat_dialog.dart';
import 'deployment_screen.dart';

class BattleScreen extends StatefulWidget {
  const BattleScreen({
    required this.battle,
    this.progress,
    this.ai,
    this.gameState,
    this.noRetreat,
    this.attackResult,
    this.leaveInstead,
    super.key,
  });

  final BattleState battle;

  final CampaignProgress? progress;

  final EnemyAi? ai;

  final GameState? gameState;

  final NoRetreatMessage? noRetreat;

  final AttackResult? attackResult;

  final VoidCallback? leaveInstead;

  static const Duration gameOverFadeOut = Duration(milliseconds: 700);

  static Route<void> route({
    required BattleState battle,
    CampaignProgress? progress,
    EnemyAi? ai,
    GameState? gameState,
    NoRetreatMessage? noRetreat,
    AttackResult? attackResult,
    VoidCallback? leaveInstead,
  }) {
    return MaterialPageRoute<void>(
      builder: (context) => BattleScreen(
        battle: battle,
        progress: progress,
        ai: ai,
        gameState: gameState,
        noRetreat: noRetreat,
        attackResult: attackResult,
        leaveInstead: leaveInstead,
      ),
    );
  }

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen>
    with SingleTickerProviderStateMixin {
  late final NoRetreatMessage _noRetreat =
      widget.noRetreat ?? NoRetreatMessage();

  late final AnimationController _gameOverFade;

  bool _leavingGameOver = false;

  late final FieldCamera _camera = FieldCamera.forTheField();

  late final BattleGame _game = BattleGame(
    battle: widget.battle,
    fieldCamera: _camera,
  );

  @override
  void initState() {
    super.initState();
    ScreenMusic.battleEarly.play();
    _gameOverFade = AnimationController(
      vsync: this,
      duration: BattleScreen.gameOverFadeOut,
    );
    widget.battle.addListener(_onBattleChanged);
  }

  void _onBattleChanged() {
    if (mounted) {
      setState(() {});
    }
    _switchToLateBattleMusicIfDesperate();
    _silenceTheMusicIfTheBattleIsLost();
    _recordVictoryIfWon();
    _recordTheResults();
    _endTheDayIfOwnAttackIsFinished();
    _showTheVictoryScreenIfWon();
  }

  bool _lateBattleMusicStarted = false;

  void _switchToLateBattleMusicIfDesperate() {
    if (_lateBattleMusicStarted ||
        !widget.battle.hasTurnedDesperate ||
        widget.battle.isStopped) {
      return;
    }
    _lateBattleMusicStarted = true;
    ScreenMusic.battleLate.play();
  }

  bool _silencedForDefeat = false;

  void _silenceTheMusicIfTheBattleIsLost() {
    if (_silencedForDefeat ||
        !widget.battle.isOver ||
        widget.battle.playerWon) {
      return;
    }
    _silencedForDefeat = true;
    silenceForADefeat();
  }

  bool _dayEnded = false;

  void _endTheDayIfOwnAttackIsFinished() {
    if (_dayEnded ||
        !widget.battle.isOver ||
        !widget.battle.playerIsAttacking) {
      return;
    }
    _dayEnded = true;
    widget.attackResult?.ending = widget.battle.playerWon
        ? AttackEnding.victory
        : AttackEnding.defeat;
    widget.gameState?.advanceToNextDay();
  }

  bool _victoryShown = false;

  void _showTheVictoryScreenIfWon() {
    if (_victoryShown || !widget.battle.isOver || !widget.battle.playerWon) {
      return;
    }
    _victoryShown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      Navigator.of(
        context,
      ).push(VictoryScreen.route(onContinue: _continueFromVictory));
    });
  }

  bool _leavingVictory = false;

  void _continueFromVictory() {
    if (_leavingVictory) {
      return;
    }
    _leavingVictory = true;
    Navigator.of(context).pop();
    if (_leftByTheCaller()) {
      return;
    }
    if (!widget.battle.playerIsAttacking) {
      _returnToBase();
      return;
    }
    if (CampaignProgress.isFinalCampaign(widget.battle.campaign)) {
      _rollTheCredits();
      return;
    }
    _returnToCampaignSelect();
  }

  void _rollTheCredits() {
    ScreenMusic.creditsAndGameOver.play();
    Navigator.of(context).pushAndRemoveUntil(
      CreditRollScreen.route(progress: widget.progress),
      (route) => false,
    );
  }

  void _recordVictoryIfWon() {
    final progress = widget.progress;
    if (progress == null ||
        !widget.battle.isOver ||
        !widget.battle.playerWon ||
        !widget.battle.playerIsAttacking) {
      return;
    }
    progress.recordVictory(widget.battle.campaign);
  }

  bool _resultsRecorded = false;

  void _recordTheResults() {
    if (_resultsRecorded || !widget.battle.isStopped) {
      return;
    }
    _resultsRecorded = true;

    final game = widget.gameState;
    if (game != null) {
      game.applyBattleResult(
        aftermathOf(
          widget.battle,
          widget.battle.playerSide,
          owned: game.armyUnits,
        ),
      );
    }

    final ai = widget.ai;
    if (ai == null) {
      return;
    }
    if (widget.battle.playerIsAttacking) {
      ai.recordDefenceResult(
        aftermathOf(
          widget.battle,
          BattleState.castleOwner,
          owned: ai.homeArmyUnits,
        ),
      );
    } else {
      ai.recordAttackSurvivors(
        survivorsOf(widget.battle, BattleState.attackerSide),
      );
    }
  }

  @override
  void dispose() {
    stopBattleMusicIfStillPlaying();
    _gameOverFade.dispose();
    _recordTheResults();
    widget.battle.removeListener(_onBattleChanged);
    widget.battle.dispose();
    _camera.dispose();
    super.dispose();
  }

  List<MinimapDot> _minimapDots() => <MinimapDot>[
    for (final unit in widget.battle.units)
      MinimapDot(
        at: unit.position,
        colour: widget.battle.isPlayerUnit(unit)
            ? FieldMinimap.playerDotColour
            : FieldMinimap.enemyDotColour,
      ),
  ];

  bool _askingToRetreat = false;

  bool _leftByTheCaller() {
    final leave = widget.leaveInstead;
    if (leave == null) {
      return false;
    }
    leave();
    return true;
  }

  void _leaveBattle() {
    if (_leftByTheCaller()) {
      return;
    }
    final battle = widget.battle;
    if (battle.isOver && battle.playerWon) {
      return;
    }
    if (isGameOver) {
      _leaveGameOver();
      return;
    }
    _returnToBase();
  }

  bool get isGameOver =>
      widget.battle.isOver &&
      !widget.battle.playerWon &&
      widget.battle.playerIsDefending;

  void _leaveGameOver() {
    if (_leavingGameOver) {
      return;
    }
    if (_leftByTheCaller()) {
      return;
    }
    setState(() => _leavingGameOver = true);
    _gameOverFade.forward().whenComplete(() {
      if (mounted) {
        _returnToTitleScreen();
      }
    });
  }

  void _returnToTitleScreen() {
    ScreenMusic.mainMenu.play();
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (context) => MainMenuScreen(progress: widget.progress),
      ),
      (route) => false,
    );
  }

  void _returnToBase() {
    ScreenMusic.base.play();
    Navigator.of(context).pop();
  }

  void _returnToCampaignSelect() {
    ScreenMusic.campaignSelect.play();
    Navigator.of(context).popUntil(
      (route) =>
          route.settings.name == CampaignSelectScreen.routeName ||
          route.isFirst,
    );
  }

  void _pauseInsteadOfRetreating() {
    widget.battle.togglePause();
    _noRetreat.showOnce(context);
  }

  Future<void> _askToRetreat() async {
    if (_askingToRetreat) {
      return;
    }
    _askingToRetreat = true;
    final confirmed = await RetreatDialog.show(context: context);
    _askingToRetreat = false;
    if (!mounted || !confirmed) {
      return;
    }
    if (widget.battle.isStopped) {
      return;
    }
    widget.battle.retreat();
    widget.gameState?.noteRetreat();
    widget.attackResult?.ending = AttackEnding.retreat;
    _returnToBase();
  }

  static const double trayFraction = DeploymentScreen.trayFraction;

  @override
  Widget build(BuildContext context) {
    final trayHeight = MediaQuery.sizeOf(context).height * trayFraction;

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        if (widget.battle.isOver) {
          _leaveBattle();
          return;
        }
        if (widget.battle.playerIsDefending) {
          _pauseInsteadOfRetreating();
          return;
        }
        unawaited(_askToRetreat());
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildBattle(trayHeight),
          if (_leavingGameOver)
            IgnorePointer(
              child: FadeTransition(
                opacity: _gameOverFade,
                child: const ColoredBox(color: Color(0xFF000000)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBattle(double trayHeight) {
    return Scaffold(
      backgroundColor: FieldBackdrop.skyColour,
      body: GameWidget<BattleGame>(
        game: _game,
        overlayBuilderMap: {
          BattleGame.hudOverlay: (context, game) => BattleHud(
            battle: widget.battle,
            onLeaveBattle: _leaveBattle,
            camera: _camera,
            minimapDots: _minimapDots(),
            trayHeight: trayHeight,
          ),
        },
        initialActiveOverlays: const [BattleGame.hudOverlay],
      ),
    );
  }
}
