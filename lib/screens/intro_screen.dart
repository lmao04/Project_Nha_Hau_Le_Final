import 'dart:async';

import 'package:flutter/material.dart';

import '../audio/screen_music.dart';
import '../game/placeholder_images.dart';
import '../settings/settings_store.dart';
import '../state/campaign_progress.dart';
import '../text/game_strings.dart';
import '../widgets/contained_image.dart';
import '../widgets/hold_to_skip.dart';
import '../widgets/skip_button.dart';
import 'campaign_select_screen.dart';
import 'intro_crawl.dart';
import 'ui_config.dart';

class IntroScreen extends StatefulWidget {
  const IntroScreen({this.progress, this.settings, super.key});

  final CampaignProgress? progress;

  final SettingsStore? settings;

  static const String routeName = '/intro';

  static Route<void> route({
    CampaignProgress? progress,
    SettingsStore? settings,
  }) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: routeName),
      builder: (context) => IntroScreen(progress: progress, settings: settings),
    );
  }

  static String get paragraphOne => GameStrings.introParagraphOne.text;
  static String get paragraphTwo => GameStrings.introParagraphTwo.text;

  static int get timingWordCount =>
      countWords(GameStrings.introParagraphOne.en) +
      countWords(GameStrings.introParagraphTwo.en);

  static const TextStyle textStyle = TextStyle(
    fontSize: crawlStoryTextSize,
    height: 1.45,
    color: Color(0xFFEDE3CC),
    shadows: <Shadow>[Shadow(blurRadius: 8, color: Color(0xCC000000))],
  );

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with TickerProviderStateMixin, ScreenMusicMixin<IntroScreen> {
  @override
  ScreenMusic get screenMusic => ScreenMusic.intro;

  late final AnimationController _textFade = AnimationController(
    vsync: this,
    duration: introTextFadeIn,
  );

  late final AnimationController _crawl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  late final AnimationController _crossFade = AnimationController(
    vsync: this,
    duration: introCrossFade,
  );

  late final AnimationController _zoomOut = AnimationController(
    vsync: this,
    duration: introZoomOut,
  );

  late final AnimationController _exitFade = AnimationController(
    vsync: this,
    duration: introFadeOut,
  );

  Timer? _startWriting;
  Timer? _changePicture;

  bool _leaving = false;

  double _blockHeight = 0;
  double _startTop = 0;

  @override
  void initState() {
    super.initState();
    _startWriting = Timer(introFirstImageAlone, _fadeTheWritingIn);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _measureTheWriting();
  }

  @override
  void dispose() {
    _startWriting?.cancel();
    _changePicture?.cancel();
    _textFade.dispose();
    _crawl.dispose();
    _crossFade.dispose();
    _zoomOut.dispose();
    _exitFade.dispose();
    super.dispose();
  }

  void _measureTheWriting() {
    final screen = MediaQuery.sizeOf(context);
    final width = screen.width * crawlTextWidthFraction;
    final first = _heightOf(IntroScreen.paragraphOne, width);
    final second = _heightOf(IntroScreen.paragraphTwo, width);

    _blockHeight = first + introParagraphGap + second;
    _startTop = crawlStartTop(
      screenHeight: screen.height,
      firstParagraphHeight: first,
      secondParagraphHeight: second,
      paragraphGap: introParagraphGap,
    );
    _crawl.duration = crawlTimeFor(
      blockHeight: _blockHeight,
      startTop: _startTop,
      words: IntroScreen.timingWordCount,
    );
  }

  double _heightOf(String text, double width) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: IntroScreen.textStyle),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width);
    final height = painter.height;
    painter.dispose();
    return height;
  }

  void _fadeTheWritingIn() {
    _startWriting = null;
    if (!mounted) {
      return;
    }
    _textFade.forward().whenComplete(_startTheCrawl);
  }

  void _startTheCrawl() {
    if (!mounted) {
      return;
    }
    _changePicture = Timer(introImageSwapDelay, _changeToTheCourt);
    _crawl.forward().whenComplete(_endOfTheCrawl);
  }

  void _changeToTheCourt() {
    _changePicture = null;
    if (!mounted) {
      return;
    }
    _crossFade.forward().whenComplete(() {
      if (mounted) {
        _zoomOut.forward();
      }
    });
  }

  void _endOfTheCrawl() {
    if (_leaving || !mounted) {
      return;
    }
    _exitFade.forward().whenComplete(_goToCampaignSelect);
  }

  void _skip() => _goToCampaignSelect();

  void _goToCampaignSelect() {
    if (_leaving || !mounted) {
      return;
    }
    _leaving = true;
    _stopEverything();
    Navigator.of(context).pushReplacement(
      CampaignSelectScreen.route(
        progress: widget.progress ?? CampaignProgress(),
        settings: widget.settings,
      ),
    );
  }

  void _stopEverything() {
    _startWriting?.cancel();
    _startWriting = null;
    _changePicture?.cancel();
    _changePicture = null;
    _textFade.stop();
    _crawl.stop();
    _crossFade.stop();
    _zoomOut.stop();
    _exitFade.stop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(gameBackgroundColourValue),
      body: HoldToSkip(
        onSkip: _skip,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            _background(),
            _scrim(),
            _writing(),
            SkipButton(onSkip: _skip),
            _blackout(),
          ],
        ),
      ),
    );
  }

  Widget _background() {
    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[_crossFade, _zoomOut]),
      builder: (context, child) {
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            const ContainedImage(
              assetPath: PlaceholderImages.introPortrait,
              imageAspectRatio: PlaceholderImages.introPortraitAspect,
            ),
            if (_crossFade.value > 0)
              Opacity(opacity: _crossFade.value, child: _courtPicture()),
          ],
        );
      },
    );
  }

  Widget _courtPicture() {
    final pull = Curves.easeInOutCubic.transform(_zoomOut.value);
    final scale = introZoomInScale + (1 - introZoomInScale) * pull;
    final focusX = introZoomFocusX + (0.5 - introZoomFocusX) * pull;
    final focusY = introZoomFocusY + (0.5 - introZoomFocusY) * pull;
    final feather =
        ((pull - introFeatherFadeInFrom) / (1 - introFeatherFadeInFrom)).clamp(
          0.0,
          1.0,
        );

    return ContainedImage(
      assetPath: PlaceholderImages.introCourt,
      imageAspectRatio: PlaceholderImages.introCourtAspect,
      scale: scale,
      focusX: focusX,
      focusY: focusY,
      featherOpacity: feather,
    );
  }

  Widget _scrim() {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              const Color(0x00000000),
              Color(0xFF000000).withValues(alpha: introTextScrimOpacity),
              const Color(0x00000000),
            ],
            stops: const <double>[0.0, 0.5, 1.0],
          ),
        ),
      ),
    );
  }

  Widget _writing() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth * crawlTextWidthFraction;
        return AnimatedBuilder(
          animation: Listenable.merge(<Listenable>[_textFade, _crawl]),
          builder: (context, child) {
            final top = _startTop + (-_blockHeight - _startTop) * _crawl.value;
            return ClipRect(
              child: Stack(
                children: <Widget>[
                  Positioned(
                    top: top,
                    left: 0,
                    right: 0,
                    child: Opacity(
                      opacity: _textFade.value,
                      child: Center(
                        child: SizedBox(width: width, child: child),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                IntroScreen.paragraphOne,
                textAlign: TextAlign.center,
                style: IntroScreen.textStyle,
              ),
              const SizedBox(height: introParagraphGap),
              Text(
                IntroScreen.paragraphTwo,
                textAlign: TextAlign.center,
                style: IntroScreen.textStyle,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _blackout() {
    return AnimatedBuilder(
      animation: _exitFade,
      builder: (context, child) => IgnorePointer(
        child: Opacity(
          opacity: _exitFade.value,
          child: const ColoredBox(color: Color(0xFF000000)),
        ),
      ),
    );
  }
}
