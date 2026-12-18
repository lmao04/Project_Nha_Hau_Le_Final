import 'package:flutter/foundation.dart';

import 'audio_tracks.dart';
import 'music_player.dart';

class AudioManager {
  AudioManager._();

  static final AudioManager instance = AudioManager._();

  bool enabled = true;

  MusicPlayer player = const FlameMusicPlayer();

  int get masterVolume => _masterVolume;
  int _masterVolume = 100;

  double get _masterFraction => _masterVolume / 100;

  double get musicVolumeNow => musicVolume * _masterFraction;

  Future<void> setMasterVolume(int volume) async {
    _masterVolume = volume.clamp(0, 100);
    if (!enabled) {
      return;
    }
    try {
      await player.setMusicVolume(musicVolumeNow);
    } catch (error) {
      _reportProblem('could not change the volume', error);
    }
  }

  MusicTrack? get currentTrack => _currentTrack;
  MusicTrack? _currentTrack;

  bool _isInitialised = false;

  final Set<String> _missingFiles = <String>{};

  Set<String> get missingFiles => Set<String>.unmodifiable(_missingFiles);

  bool isMissing(MusicTrack track) => _missingFiles.contains(track.fileName);

  void forgetMissingFiles() => _missingFiles.clear();

  Future<void> init() async {
    if (_isInitialised || !enabled) {
      return;
    }
    _isInitialised = true;
    final fileNames = MusicTrack.values.map((track) => track.fileName).toList();
    try {
      await player.startWatchingTheApp();
      await player.loadFiles(fileNames);
    } catch (error) {
      _reportProblem('could not start the music system', error);
      await _findTheMissingFiles(fileNames);
    }
  }

  Future<void> _findTheMissingFiles(List<String> fileNames) async {
    for (final fileName in fileNames) {
      try {
        await player.loadFiles(<String>[fileName]);
      } catch (error) {
        _missingFiles.add(fileName);
        _reportProblem('$fileName is not in assets/audio/ yet', error);
      }
    }
  }

  Future<void> playTrack(MusicTrack track) async {
    if (!enabled) {
      _currentTrack = track;
      return;
    }
    if (_currentTrack == track && player.isMusicPlaying) {
      return;
    }
    if (_missingFiles.contains(track.fileName)) {
      _reportProblem(
        '${track.fileName} is not in assets/audio/ yet, so '
            '${_currentTrack?.fileName ?? 'nothing'} keeps playing',
        'no file',
      );
      return;
    }
    final wasPlaying = _currentTrack;
    _currentTrack = track;
    try {
      await player.playMusicLooping(track.fileName, volume: musicVolumeNow);
    } catch (error) {
      _missingFiles.add(track.fileName);
      _currentTrack = wasPlaying;
      _reportProblem('could not play ${track.fileName}', error);
    }
  }

  Future<void> stop() async {
    _currentTrack = null;
    if (!enabled) {
      return;
    }
    try {
      await player.stopMusic();
    } catch (error) {
      _reportProblem('could not stop the music', error);
    }
  }

  Future<void> playEffect(SoundEffect effect) async {
    if (!enabled || _masterVolume == 0) {
      return;
    }
    try {
      await player.playEffectOnce(effect.fileName, volume: _masterFraction);
    } catch (error) {
      _reportProblem('could not play ${effect.fileName}', error);
    }
  }

  Future<void> playBattleMusic() => playTrack(MusicTrack.battleEarly);

  Future<void> playLateBattleMusic() => playTrack(MusicTrack.battleLate);

  Future<void> playGameOverMusic() => playTrack(MusicTrack.gameOverCredits);

  void _reportProblem(String what, Object error) {
    debugPrint('AudioManager: $what ($error)');
  }
}
