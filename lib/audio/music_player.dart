import 'package:flame_audio/flame_audio.dart';

abstract class MusicPlayer {
  const MusicPlayer();

  bool get isMusicPlaying;

  Future<void> startWatchingTheApp();

  Future<void> loadFiles(List<String> fileNames);

  Future<void> playMusicLooping(String fileName, {required double volume});

  Future<void> stopMusic();

  Future<void> setMusicVolume(double volume);

  Future<void> playEffectOnce(String fileName, {required double volume});
}

class FlameMusicPlayer extends MusicPlayer {
  const FlameMusicPlayer();

  @override
  bool get isMusicPlaying => FlameAudio.bgm.isPlaying;

  @override
  Future<void> startWatchingTheApp() => FlameAudio.bgm.initialize();

  @override
  Future<void> loadFiles(List<String> fileNames) =>
      FlameAudio.audioCache.loadAll(fileNames);

  @override
  Future<void> playMusicLooping(String fileName, {required double volume}) =>
      FlameAudio.bgm.play(fileName, volume: volume);

  @override
  Future<void> stopMusic() => FlameAudio.bgm.stop();

  @override
  Future<void> setMusicVolume(double volume) =>
      FlameAudio.bgm.audioPlayer.setVolume(volume);

  @override
  Future<void> playEffectOnce(String fileName, {required double volume}) =>
      FlameAudio.play(fileName, volume: volume);
}
