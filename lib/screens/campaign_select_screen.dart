import 'package:flutter/material.dart';

import '../audio/screen_music.dart';
import '../battle/battle_config.dart';
import '../battle/battle_setup.dart';
import '../game/earn_gold_config.dart' show currentCampaign;
import '../state/campaign_progress.dart';
import '../settings/settings_store.dart';
import '../state/enemy_ai.dart';
import '../state/game_state.dart';
import '../widgets/campaign_circle.dart';
import 'base_screen.dart';
import '../text/game_strings.dart';

class CampaignSelectScreen extends StatefulWidget {
  CampaignSelectScreen({
    required this.progress,
    SettingsStore? settings,
    super.key,
  }) : settings = settings ?? SettingsStore();

  final CampaignProgress progress;

  final SettingsStore settings;

  static String get title => GameStrings.chooseACampaign.text;

  static String labelFor(int campaign) =>
      GameStrings.campaignNumber.fill(<Object?>[campaign]);

  static String lockedHintFor(int campaign) =>
      GameStrings.winCampaignToOpen.fill(<Object?>[campaign - 1]);

  static const String routeName = '/campaign-select';

  static Route<void> route({
    required CampaignProgress progress,
    SettingsStore? settings,
  }) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: routeName),
      builder: (context) =>
          CampaignSelectScreen(progress: progress, settings: settings),
    );
  }

  @override
  State<CampaignSelectScreen> createState() => _CampaignSelectScreenState();
}

class _CampaignSelectScreenState extends State<CampaignSelectScreen>
    with ScreenMusicMixin<CampaignSelectScreen> {
  @override
  ScreenMusic get screenMusic => ScreenMusic.campaignSelect;

  @override
  void initState() {
    super.initState();
    if (!widget.progress.isLoaded) {
      _reload();
    }
  }

  Future<void> _reload() async {
    await widget.progress.load();
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _play(int campaign) async {
    currentCampaign = campaign;
    playerBattleRole = BattleRole.offense;

    final gameState = GameState.newCampaign(campaign: campaign);
    final ai = enemyAiFor(campaign);

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => BaseScreen(
          gameState: gameState,
          progress: widget.progress,
          ai: ai,
          settings: widget.settings,
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E141B),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 6),
              child: Text(
                CampaignSelectScreen.title,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFEDE3CC),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final campaign in CampaignProgress.allCampaigns)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          child: CampaignCircle(
                            campaign: campaign,
                            label: CampaignSelectScreen.labelFor(campaign),
                            isUnlocked: widget.progress.isUnlocked(campaign),
                            lockedHint: CampaignSelectScreen.lockedHintFor(
                              campaign,
                            ),
                            onPressed: () => _play(campaign),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
