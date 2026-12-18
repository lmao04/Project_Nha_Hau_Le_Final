import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/audio/audio_tracks.dart';

void main() {
  group('MusicTrack', () {
    test('the game has the five tracks the design asks for', () {
      expect(MusicTrack.values, hasLength(5));
      expect(
        MusicTrack.values,
        containsAll(<MusicTrack>[
          MusicTrack.mainMenu,
          MusicTrack.baseAndGold,
          MusicTrack.battleEarly,
          MusicTrack.battleLate,
          MusicTrack.gameOverCredits,
        ]),
      );
    });

    test('every track points at a file that really exists', () {
      for (final track in MusicTrack.values) {
        final file = File('assets/audio/${track.fileName}');
        expect(
          file.existsSync(),
          isTrue,
          reason:
              'MusicTrack.${track.name} names "${track.fileName}", but '
              'assets/audio/${track.fileName} was not found.',
        );
      }
    });

    test('no two tracks share the same file name', () {
      final names = MusicTrack.values.map((track) => track.fileName).toList();

      expect(names.toSet(), hasLength(names.length));
    });

    test('the music volume is a sensible level', () {
      expect(musicVolume, inInclusiveRange(0.0, 1.0));
    });
  });
}
