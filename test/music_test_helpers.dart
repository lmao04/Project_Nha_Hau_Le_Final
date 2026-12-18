import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_manager.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';
import 'package:nha_hau_le/audio/music_player.dart';

class RecordingMusicPlayer extends MusicPlayer {
  final List<String> musicAsked = <String>[];

  final List<String> effectsAsked = <String>[];

  int stops = 0;

  final List<double> volumeChanges = <double>[];

  final Set<String> brokenFiles = <String>{};

  bool failToLoad = false;

  @override
  bool isMusicPlaying = false;

  @override
  Future<void> startWatchingTheApp() async => watchStarts++;

  int watchStarts = 0;

  @override
  Future<void> loadFiles(List<String> fileNames) async {
    if (failToLoad && fileNames.any(brokenFiles.contains)) {
      throw StateError('no such file');
    }
  }

  @override
  Future<void> playMusicLooping(
    String fileName, {
    required double volume,
  }) async {
    if (brokenFiles.contains(fileName)) {
      throw StateError('no such file: $fileName');
    }
    musicAsked.add(fileName);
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
    effectsAsked.add(fileName);
  }

  List<MusicTrack> get tracksAsked => <MusicTrack>[
    for (final fileName in musicAsked)
      MusicTrack.values.firstWhere((track) => track.fileName == fileName),
  ];

  void clearTheRecord() {
    musicAsked.clear();
    effectsAsked.clear();
    volumeChanges.clear();
    stops = 0;
  }
}

RecordingMusicPlayer useRecordingMusicPlayer() {
  final audio = AudioManager.instance;
  final fake = RecordingMusicPlayer();
  audio.enabled = true;
  audio.player = fake;
  audio.forgetMissingFiles();
  unawaited(audio.stop());
  fake.clearTheRecord();
  addTearDown(() {
    audio.player = const FlameMusicPlayer();
    audio.enabled = false;
    audio.forgetMissingFiles();
  });
  return fake;
}
