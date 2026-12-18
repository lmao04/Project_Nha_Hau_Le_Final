import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';
import 'package:nha_hau_le/audio/music_player.dart';

class PlayRequest {
  PlayRequest({
    required this.fileName,
    required this.loops,
    required this.volume,
  });

  final String fileName;

  final bool loops;

  final double volume;
}

class FakeMusicPlayer extends MusicPlayer {
  final List<PlayRequest> requests = [];
  final List<double> volumeChanges = [];
  int watchStarts = 0;
  int stops = 0;
  List<String> loadedFiles = [];

  @override
  bool isMusicPlaying = false;

  @override
  Future<void> startWatchingTheApp() async => watchStarts++;

  @override
  Future<void> loadFiles(List<String> fileNames) async =>
      loadedFiles = List.of(fileNames);

  @override
  Future<void> playMusicLooping(
    String fileName, {
    required double volume,
  }) async {
    requests.add(PlayRequest(fileName: fileName, loops: true, volume: volume));
    isMusicPlaying = true;
  }

  @override
  Future<void> stopMusic() async {
    stops++;
    isMusicPlaying = false;
  }

  @override
  Future<void> setMusicVolume(double volume) async => volumeChanges.add(volume);

  @override
  Future<void> playEffectOnce(String fileName, {required double volume}) async {
    requests.add(PlayRequest(fileName: fileName, loops: false, volume: volume));
  }
}

void main() {
  final audio = AudioManager.instance;
  late FakeMusicPlayer fake;

  setUp(() async {
    fake = FakeMusicPlayer();
    audio.enabled = true;
    audio.player = fake;
    await audio.setMasterVolume(100);
    await audio.stop();
    fake.requests.clear();
    fake.volumeChanges.clear();
    fake.stops = 0;
  });

  tearDown(() {
    audio.player = const FlameMusicPlayer();
    audio.enabled = false;
  });

  group('music loops', () {
    test('every track in the game is asked for as looping music', () async {
      for (final track in MusicTrack.values) {
        await audio.stop();
        await audio.playTrack(track);
      }

      expect(
        fake.requests.length,
        MusicTrack.values.length,
        reason: 'every track should have been played once',
      );
      for (var i = 0; i < MusicTrack.values.length; i++) {
        final track = MusicTrack.values[i];
        expect(fake.requests[i].fileName, track.fileName);
        expect(
          fake.requests[i].loops,
          isTrue,
          reason: '${track.name} must loop for ever, not play once',
        );
      }
    });

    test('the screen hooks all play looping music too', () async {
      await audio.playBattleMusic();
      expect(audio.currentTrack, MusicTrack.battleEarly);

      await audio.playLateBattleMusic();
      expect(audio.currentTrack, MusicTrack.battleLate);

      await audio.playGameOverMusic();
      expect(audio.currentTrack, MusicTrack.gameOverCredits);

      expect(fake.requests.map((r) => r.loops), everyElement(isTrue));
    });

    test('a sound effect plays once and never loops', () async {
      await audio.playEffect(SoundEffect.placeholder);

      expect(fake.requests, hasLength(1));
      expect(fake.requests.single.loops, isFalse);
      expect(fake.requests.single.fileName, SoundEffect.placeholder.fileName);
    });
  });

  group('changing screens', () {
    test('asking for the track already playing does not restart it', () async {
      await audio.playTrack(MusicTrack.baseAndGold);
      await audio.playTrack(MusicTrack.baseAndGold);
      await audio.playTrack(MusicTrack.baseAndGold);

      expect(
        fake.requests,
        hasLength(1),
        reason: 'the music should carry on, not start again from the top',
      );
    });

    test('a different track replaces it, so two never play at once', () async {
      await audio.playTrack(MusicTrack.mainMenu);
      await audio.playTrack(MusicTrack.battleEarly);

      expect(fake.requests.map((r) => r.fileName), [
        MusicTrack.mainMenu.fileName,
        MusicTrack.battleEarly.fileName,
      ]);
      expect(audio.currentTrack, MusicTrack.battleEarly);
    });

    test('stopping clears the track and the music really stops', () async {
      await audio.playTrack(MusicTrack.mainMenu);
      await audio.stop();

      expect(audio.currentTrack, isNull);
      expect(fake.stops, 1);
      expect(fake.isMusicPlaying, isFalse);
    });
  });

  group('master volume', () {
    test('the slider reaches the music while it is looping', () async {
      await audio.playTrack(MusicTrack.mainMenu);
      fake.volumeChanges.clear();

      await audio.setMasterVolume(50);

      expect(audio.masterVolume, 50);
      expect(fake.volumeChanges, [musicVolume * 0.5]);
      expect(
        fake.requests,
        hasLength(1),
        reason: 'changing the volume must not restart the track',
      );
    });

    test('a new track starts at the volume the player chose', () async {
      await audio.setMasterVolume(20);
      await audio.playTrack(MusicTrack.mainMenu);

      expect(fake.requests.single.volume, closeTo(musicVolume * 0.2, 0.0001));
    });

    test('the slider is pulled into 0..100', () async {
      await audio.setMasterVolume(-10);
      expect(audio.masterVolume, 0);
      await audio.setMasterVolume(400);
      expect(audio.masterVolume, 100);
    });

    test('silence means no effect is played at all', () async {
      await audio.setMasterVolume(0);
      await audio.playEffect(SoundEffect.placeholder);

      expect(fake.requests, isEmpty);
    });
  });

  test('init loads every track and starts watching the app', () async {
    await audio.init();

    expect(fake.watchStarts, 1);
    expect(fake.loadedFiles, MusicTrack.values.map((t) => t.fileName));
  });
}
