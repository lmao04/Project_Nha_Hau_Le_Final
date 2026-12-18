import 'package:flutter/material.dart';

import '../audio/screen_music.dart';
import '../game/placeholder_images.dart';
import '../settings/settings_store.dart';
import '../state/campaign_progress.dart';
import '../widgets/contained_image.dart';
import '../widgets/game_button.dart';
import '../widgets/game_title_block.dart';
import 'intro_screen.dart';
import 'settings_screen.dart';
import 'ui_config.dart';
import '../text/game_strings.dart';

class MainMenuScreen extends StatefulWidget {
  MainMenuScreen({this.progress, SettingsStore? settings, super.key})
    : settings = settings ?? SettingsStore();

  final CampaignProgress? progress;

  final SettingsStore settings;

  static const Duration titleToMenu = Duration(milliseconds: 650);

  static String get tapPrompt => GameStrings.tapTheScreen.text;

  static String get newGameLabel => GameStrings.startTheGame.text;
  static String get settingsLabel => GameStrings.settings.text;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen>
    with SingleTickerProviderStateMixin, ScreenMusicMixin<MainMenuScreen> {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MainMenuScreen.titleToMenu,
  );

  late final Animation<double> _move = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOut,
  );

  late final CampaignProgress _progress = widget.progress ?? CampaignProgress();

  @override
  ScreenMusic get screenMusic => ScreenMusic.mainMenu;

  @override
  void initState() {
    super.initState();
    if (!_progress.isLoaded) {
      _progress.load();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showMenu() {
    if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  Future<void> _newGame() async {
    await Navigator.of(
      context,
    ).push(IntroScreen.route(progress: _progress, settings: widget.settings));
  }

  Future<void> _openSettings() async {
    await Navigator.of(
      context,
    ).push(SettingsScreen.route(settings: widget.settings));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E141B),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _showMenu,
        child: AnimatedBuilder(
          animation: _move,
          builder: (context, child) => Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ContainedImage(
                assetPath: PlaceholderImages.mainMenuBackground,
                imageAspectRatio: PlaceholderImages.mainMenuBackgroundAspect,
                saturation:
                    titleScreenStartSaturation +
                    (1 - titleScreenStartSaturation) * _move.value,
              ),
              _MenuLayout(
                move: _move.value,
                onNewGame: _newGame,
                onSettings: _openSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuLayout extends StatelessWidget {
  const _MenuLayout({
    required this.move,
    required this.onNewGame,
    required this.onSettings,
  });

  final double move;

  final VoidCallback onNewGame;
  final VoidCallback onSettings;

  static const double menuAppearsAfter = 0.55;

  static const double promptFadesBy = 3;

  static const double topGap = 20;

  static const double menuY = 0.45;

  static const double promptY = 0.88;

  @override
  Widget build(BuildContext context) {
    final style = TitleBlockStyle.lerp(
      TitleBlockStyle.titleState,
      TitleBlockStyle.menuState,
      move,
    );
    final menuOpacity = move <= menuAppearsAfter
        ? 0.0
        : (move - menuAppearsAfter) / (1 - menuAppearsAfter);

    return SafeArea(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.lerp(
              Alignment.center,
              Alignment.topCenter,
              move,
            )!,
            child: Padding(
              padding: EdgeInsets.only(top: topGap * move),
              child: GameTitleBlock(style: style),
            ),
          ),
          Align(
            alignment: const Alignment(0, menuY),
            child: Opacity(
              opacity: menuOpacity,
              child: IgnorePointer(
                ignoring: menuOpacity < 1,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GameButton(
                      label: MainMenuScreen.newGameLabel,
                      onPressed: onNewGame,
                      width: 260,
                    ),
                    const SizedBox(height: 14),
                    GameButton(
                      label: MainMenuScreen.settingsLabel,
                      onPressed: onSettings,
                      width: 260,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: const Alignment(0, promptY),
            child: Opacity(
              opacity: (1 - move * promptFadesBy).clamp(0.0, 1.0),
              child: Text(
                MainMenuScreen.tapPrompt,
                style: const TextStyle(
                  fontSize: 18,
                  color: Color(0xFFE0B330),
                  shadows: GameTitleBlock.readableOverPicture,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
