library;

import 'package:flutter/widgets.dart';

import 'audio_manager.dart';
import 'audio_tracks.dart';

enum ScreenMusic {
  mainMenu(MusicTrack.mainMenu),

  campaignSelect(MusicTrack.mainMenu),

  intro(MusicTrack.mainMenu),

  base(MusicTrack.baseAndGold),

  dayCard(MusicTrack.baseAndGold),

  deployment(MusicTrack.battleEarly),

  battleEarly(MusicTrack.battleEarly),

  battleLate(MusicTrack.battleLate),

  creditsAndGameOver(MusicTrack.gameOverCredits);

  const ScreenMusic(this.track);

  final MusicTrack track;

  Future<void> play() => AudioManager.instance.playTrack(track);
}

Future<void> silenceForADefeat() => AudioManager.instance.stop();

const Set<MusicTrack> battleMusicTracks = <MusicTrack>{
  MusicTrack.battleEarly,
  MusicTrack.battleLate,
};

Future<void> stopBattleMusicIfStillPlaying() async {
  final playing = AudioManager.instance.currentTrack;
  if (playing == null || !battleMusicTracks.contains(playing)) {
    return;
  }
  debugPrint(
    'ScreenMusic: the battle screen was taken down with ${playing.fileName} '
    'still playing and no screen asking for a track, so the music stopped.',
  );
  await AudioManager.instance.stop();
}

mixin ScreenMusicMixin<T extends StatefulWidget> on State<T> {
  ScreenMusic get screenMusic;

  Animation<double>? _coveredByAnother;

  @override
  void initState() {
    super.initState();
    screenMusic.play();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final covered = ModalRoute.of(context)?.secondaryAnimation;
    if (covered == _coveredByAnother) {
      return;
    }
    _coveredByAnother?.removeStatusListener(_onCoveringScreenMoved);
    _coveredByAnother = covered;
    covered?.addStatusListener(_onCoveringScreenMoved);
  }

  @override
  void dispose() {
    _coveredByAnother?.removeStatusListener(_onCoveringScreenMoved);
    super.dispose();
  }

  void _onCoveringScreenMoved(AnimationStatus status) {
    if (status != AnimationStatus.dismissed) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      screenMusic.play();
    });
  }
}
