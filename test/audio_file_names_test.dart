import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';

void main() {
  const expectedFileNames = <MusicTrack, String>{
    MusicTrack.mainMenu: 'main_menu.mp3',
    MusicTrack.baseAndGold: 'base_and_gold.mp3',
    MusicTrack.battleEarly: 'battle_early.mp3',
    MusicTrack.battleLate: 'battle_late.mp3',
    MusicTrack.gameOverCredits: 'game_over_credits.wav',
  };

  group('the file each track points at', () {
    test('every track names the file it is meant to', () {
      for (final track in MusicTrack.values) {
        expect(
          track.fileName,
          expectedFileNames[track],
          reason:
              'MusicTrack.${track.name} should name '
              '"${expectedFileNames[track]}".',
        );
      }
    });

    test('the list covers every track and no more', () {
      expect(expectedFileNames.keys, containsAll(MusicTrack.values));
      expect(expectedFileNames, hasLength(MusicTrack.values.length));
    });

    test('the four music tracks are the MP3s', () {
      for (final track in <MusicTrack>[
        MusicTrack.mainMenu,
        MusicTrack.baseAndGold,
        MusicTrack.battleEarly,
        MusicTrack.battleLate,
      ]) {
        expect(track.fileName, endsWith('.mp3'));
      }
    });

    test('the credits track is still the WAV', () {
      expect(MusicTrack.gameOverCredits.fileName, endsWith('.wav'));
    });

    test('the WAV the MP3s replaced is gone from assets/audio/', () {
      for (final name in <String>[
        'main_menu.wav',
        'base_and_gold.wav',
        'battle_early.wav',
        'battle_late.wav',
      ]) {
        expect(
          File('assets/audio/$name').existsSync(),
          isFalse,
          reason:
              'assets/audio/$name was replaced by the .mp3 and should not '
              'be back.',
        );
      }
    });

    test('the sound effect placeholder names a file that exists', () {
      for (final effect in SoundEffect.values) {
        expect(
          File('assets/audio/${effect.fileName}').existsSync(),
          isTrue,
          reason:
              'SoundEffect.${effect.name} names "${effect.fileName}", which '
              'is not in assets/audio/.',
        );
      }
    });

    test('every file in assets/audio/ is a track the game asks for', () {
      final onDisk = Directory('assets/audio')
          .listSync()
          .whereType<File>()
          .map((file) => file.uri.pathSegments.last)
          .toSet();
      final asked = MusicTrack.values.map((track) => track.fileName).toSet();

      expect(onDisk, asked);
    });
  });
}
