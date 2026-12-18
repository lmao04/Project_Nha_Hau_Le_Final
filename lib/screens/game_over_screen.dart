import 'package:flutter/material.dart';

import '../audio/screen_music.dart';
import '../state/campaign_progress.dart';
import '../text/game_strings.dart';
import 'main_menu_screen.dart';
import 'victory_screen.dart';

class GameOverScreen extends StatefulWidget {
  const GameOverScreen({this.progress, super.key});

  final CampaignProgress? progress;

  static const String routeName = '/game-over';

  static const Color background = Color(0xFF101820);
  static const Color headlineColour = Color(0xFFE2756B);
  static const Color subtitleColour = Color(0xFFEDE3CC);

  static Route<void> route({CampaignProgress? progress}) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: routeName),
      builder: (context) => GameOverScreen(progress: progress),
    );
  }

  @override
  State<GameOverScreen> createState() => _GameOverScreenState();
}

class _GameOverScreenState extends State<GameOverScreen> {
  @override
  void initState() {
    super.initState();
    ScreenMusic.creditsAndGameOver.play();
  }

  void _toTitleScreen(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (context) => MainMenuScreen(progress: widget.progress),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameOverScreen.background,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _toTitleScreen(context),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                GameStrings.gameOverHeadline.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: VictoryScreen.headlineSize,
                  fontWeight: FontWeight.bold,
                  color: GameOverScreen.headlineColour,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                GameStrings.pressAnywhereToContinue.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: VictoryScreen.subtitleSize,
                  color: GameOverScreen.subtitleColour,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
