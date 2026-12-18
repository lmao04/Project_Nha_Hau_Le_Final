import 'package:flutter/material.dart';

import '../audio/screen_music.dart';
import '../game/placeholder_images.dart';
import '../widgets/contained_image.dart';
import '../widgets/hold_to_skip.dart';
import '../state/campaign_progress.dart';
import '../text/game_strings.dart';
import 'game_over_screen.dart';
import 'ui_config.dart';

class CreditRollScreen extends StatefulWidget {
  const CreditRollScreen({this.progress, this.onFinished, super.key});

  final CampaignProgress? progress;

  final VoidCallback? onFinished;

  static const String routeName = '/credits';

  static const Duration rollSeconds = Duration(seconds: 32);

  static const double storyScreens = 1.0;

  static const double namesScreens = 1.6;

  static const double contentScreens = storyScreens + namesScreens;

  static const double travelScreens = contentScreens + 1;

  static const double backgroundSwapAt = storyScreens / travelScreens;

  static final double backgroundFadeShare =
      creditBackgroundFade.inMilliseconds / rollSeconds.inMilliseconds;

  static final double backgroundFadeEndsAt =
      backgroundSwapAt + backgroundFadeShare;

  static const Duration holdToSkip = creditSkipHold;

  static const Color textColour = Color(0xFFEDE3CC);

  static const double storyTextSize = crawlStoryTextSize;
  static const double nameTextSize = 20;

  static const double textWidthFraction = crawlTextWidthFraction;

  static Route<void> route({
    CampaignProgress? progress,
    VoidCallback? onFinished,
  }) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: routeName),
      builder: (context) =>
          CreditRollScreen(progress: progress, onFinished: onFinished),
    );
  }

  @override
  State<CreditRollScreen> createState() => _CreditRollScreenState();
}

class _CreditRollScreenState extends State<CreditRollScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _roll;

  bool _finished = false;

  @override
  void initState() {
    super.initState();
    ScreenMusic.creditsAndGameOver.play();
    _roll = AnimationController(
      vsync: this,
      duration: CreditRollScreen.rollSeconds,
    );
    _roll.addListener(_onRollMoved);
    _roll.forward().whenComplete(_finish);
  }

  void _onRollMoved() {
    if (mounted) {
      setState(() {});
    }
  }

  void _skip() {
    _roll.stop();
    _finish();
  }

  void _finish() {
    if (_finished || !mounted) {
      return;
    }
    _finished = true;
    final onFinished = widget.onFinished;
    if (onFinished != null) {
      onFinished();
      return;
    }
    Navigator.of(
      context,
    ).pushReplacement(GameOverScreen.route(progress: widget.progress));
  }

  @override
  void dispose() {
    _roll.removeListener(_onRollMoved);
    _roll.dispose();
    super.dispose();
  }

  double get _backgroundFade {
    const start = CreditRollScreen.backgroundSwapAt;
    final end = CreditRollScreen.backgroundFadeEndsAt;
    return ((_roll.value - start) / (end - start)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final travelled =
        _roll.value * CreditRollScreen.travelScreens * screen.height;
    final top = screen.height - travelled;

    return Scaffold(
      body: HoldToSkip(
        onSkip: _skip,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_backgroundFade > 0)
              const ContainedImage(
                key: ValueKey<String>('credits-names-background'),
                assetPath: PlaceholderImages.creditsNamesBackground,
                imageAspectRatio: PlaceholderImages.creditsBackgroundAspect,
              ),
            if (_backgroundFade < 1)
              Opacity(
                opacity: 1 - _backgroundFade,
                child: const ContainedImage(
                  key: ValueKey<String>('credits-story-background'),
                  assetPath: PlaceholderImages.creditsStoryBackground,
                  imageAspectRatio: PlaceholderImages.creditsBackgroundAspect,
                ),
              ),
            const ColoredBox(color: Color(0x80000000)),
            ClipRect(
              child: Stack(
                children: [
                  Positioned(
                    top: top,
                    left: 0,
                    right: 0,
                    child: _buildColumn(screen),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColumn(Size screen) {
    final width = screen.width * CreditRollScreen.textWidthFraction;
    return Column(
      children: [
        _block(
          height: screen.height * CreditRollScreen.storyScreens,
          width: width,
          children: <Widget>[
            _line(
              GameStrings.creditStory.text,
              size: CreditRollScreen.storyTextSize,
            ),
          ],
        ),
        _block(
          height: screen.height * CreditRollScreen.namesScreens,
          width: width,
          children: <Widget>[
            _line(
              GameStrings.creditDesigner.text,
              size: CreditRollScreen.nameTextSize,
            ),
            _line(
              GameStrings.creditDeveloper.text,
              size: CreditRollScreen.nameTextSize,
            ),
            _line(
              GameStrings.creditThanks.text,
              size: CreditRollScreen.nameTextSize,
            ),
            _line(
              GameStrings.creditThanksForPlaying.text,
              size: CreditRollScreen.nameTextSize,
            ),
          ],
        ),
      ],
    );
  }

  Widget _block({
    required double height,
    required double width,
    required List<Widget> children,
  }) {
    return SizedBox(
      height: height,
      child: Center(
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: children,
          ),
        ),
      ),
    );
  }

  Widget _line(String words, {required double size}) {
    return Text(
      words,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: size,
        height: 1.4,
        color: CreditRollScreen.textColour,
      ),
    );
  }
}
