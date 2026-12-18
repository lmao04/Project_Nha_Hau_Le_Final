import 'package:flame/game.dart' show GameWidget;
import 'package:flutter/material.dart';

import '../audio/screen_music.dart';
import '../battle/battle_config.dart';
import '../battle/battle_phase.dart';
import '../battle/battle_setup.dart';
import '../battle/battle_state.dart';
import '../battle/campaign_ai.dart';
import '../battle/deployment_state.dart';
import '../game/deployment_game.dart';
import '../game/earn_gold_config.dart' show currentCampaign;
import '../game/field_backdrop.dart';
import '../game/field_camera.dart';
import '../state/campaign_progress.dart';
import '../state/enemy_ai.dart';
import '../state/game_state.dart';
import '../widgets/deployment_hud.dart';
import '../widgets/field_minimap.dart';
import '../battle/attack_result.dart';
import '../widgets/no_retreat_message.dart';
import 'battle_screen.dart';
import '../text/game_strings.dart';

class DeploymentScreen extends StatefulWidget {
  const DeploymentScreen({
    required this.gameState,
    this.playerState,
    this.enemyState,
    this.progress,
    this.ai,
    this.attackResult,
    super.key,
  });

  final GameState gameState;

  final EnemyAi? ai;

  final CampaignProgress? progress;

  final AttackResult? attackResult;

  final DeploymentState? playerState;
  final DeploymentState? enemyState;

  static const double trayFraction = 0.31;

  static Route<void> route({
    required GameState gameState,
    CampaignProgress? progress,
    EnemyAi? ai,
    AttackResult? attackResult,
  }) {
    return MaterialPageRoute<void>(
      builder: (context) => DeploymentScreen(
        gameState: gameState,
        progress: progress,
        ai: ai,
        attackResult: attackResult,
      ),
    );
  }

  @override
  State<DeploymentScreen> createState() => _DeploymentScreenState();
}

class _DeploymentScreenState extends State<DeploymentScreen>
    with ScreenMusicMixin<DeploymentScreen> {
  @override
  ScreenMusic get screenMusic => ScreenMusic.deployment;

  final BattleRole playerRole = playerBattleRole;

  bool get playerIsDefendingHere => playerRole == BattleRole.defense;

  late final NoRetreatMessage _noRetreat = NoRetreatMessage();

  late final DeploymentState _player =
      widget.playerState ??
      DeploymentState.fromRoster(
        roster: widget.gameState.armyUnits,
        role: playerRole,
      );

  late final DeploymentState _enemy = widget.enemyState ?? _buildEnemy();

  DeploymentState _buildEnemy() {
    final ai = widget.ai;
    if (ai != null) {
      if (playerIsDefending) {
        return DeploymentState.fromArmy(
          army: ai.attackForce,
          role: attackerBattleRole,
        );
      }
      return DeploymentState.fromRoster(
        roster: ai.homeArmyUnits,
        role: attackerBattleRole,
      );
    }
    return DeploymentState(
      roster: playerIsDefending
          ? placeholderAttackerRoster
          : enemyRosterFor(currentCampaign),
      role: attackerBattleRole,
    );
  }

  late final FieldCamera _camera = FieldCamera.forTheField();

  late final DeploymentGame _game = DeploymentGame(
    player: _player,
    enemy: _enemy,
    fieldCamera: _camera,
  );

  late final int _clockSeconds = battleSeconds(
    campaign: currentCampaign,
    role: playerRole,
  );

  BattlePhase _phase = BattlePhase.deployment;

  @override
  void initState() {
    super.initState();
    _player.addListener(_onStateChanged);
  }

  @override
  void dispose() {
    _player.removeListener(_onStateChanged);
    _player.dispose();
    _enemy.dispose();
    _camera.dispose();
    super.dispose();
  }

  List<MinimapDot> _minimapDots() => <MinimapDot>[
    for (final unit in _enemy.deployed)
      if (unit.position != null)
        MinimapDot(at: unit.position!, colour: FieldMinimap.enemyDotColour),
    for (final unit in _player.deployed)
      if (unit.position != null)
        MinimapDot(at: unit.position!, colour: FieldMinimap.playerDotColour),
  ];

  void _onStateChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          width: 420,
        ),
      );
  }

  void _startBattle() {
    if (_player.deployed.isEmpty) {
      _showMessage(GameStrings.deployAtLeastOne.text);
      return;
    }
    setState(() => _phase = BattlePhase.battle);

    final battle = BattleState.fromDeployment(
      player: _player,
      enemy: _enemy,
      startingSeconds: _clockSeconds,
    );

    Navigator.of(context).pushReplacement(
      BattleScreen.route(
        gameState: widget.gameState,
        battle: battle,
        progress: widget.progress,
        ai: widget.ai,
        noRetreat: _noRetreat,
        attackResult: widget.attackResult,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trayHeight =
        MediaQuery.sizeOf(context).height * DeploymentScreen.trayFraction;

    return PopScope<void>(
      canPop: !playerIsDefendingHere,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          return;
        }
        _noRetreat.showOnce(context);
      },
      child: _buildField(trayHeight),
    );
  }

  Widget _buildField(double trayHeight) {
    return Scaffold(
      backgroundColor: FieldBackdrop.skyColour,
      body: DragTarget<int>(
        onAcceptWithDetails: (details) {
          final box = context.findRenderObject() as RenderBox?;
          final local = box?.globalToLocal(details.offset) ?? details.offset;
          _game.dropFromTray(details.data, local);
        },
        builder: (context, candidate, rejected) => Stack(
          fit: StackFit.expand,
          children: [
            GameWidget<DeploymentGame>(
              game: _game,
              overlayBuilderMap: {
                DeploymentGame.hudOverlay: (context, game) => DeploymentHud(
                  state: _player,
                  clockSeconds: _clockSeconds,
                  phase: _phase,
                  onDefault: _player.resetToDefault,
                  onStartBattle: _startBattle,
                  trayHeight: trayHeight,
                  camera: _camera,
                  minimapDots: _minimapDots(),
                ),
              },
              initialActiveOverlays: const [DeploymentGame.hudOverlay],
            ),
          ],
        ),
      ),
    );
  }
}
