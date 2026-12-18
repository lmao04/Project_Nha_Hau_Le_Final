import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/placeholder_images.dart';

({int width, int height}) pngSize(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(Uint8List.fromList(bytes));
  return (width: data.getUint32(16), height: data.getUint32(20));
}

void main() {
  group('the full-screen pictures are there, and are the shape we think', () {
    const expected = <String, ({int width, int height, double aspect})>{
      PlaceholderImages.mainMenuBackground: (
        width: 1280,
        height: 720,
        aspect: PlaceholderImages.mainMenuBackgroundAspect,
      ),
      PlaceholderImages.introPortrait: (
        width: 1254,
        height: 1254,
        aspect: PlaceholderImages.introPortraitAspect,
      ),
      PlaceholderImages.introCourt: (
        width: 1672,
        height: 941,
        aspect: PlaceholderImages.introCourtAspect,
      ),
      PlaceholderImages.creditsStoryBackground: (
        width: 1280,
        height: 720,
        aspect: PlaceholderImages.creditsBackgroundAspect,
      ),
      PlaceholderImages.creditsNamesBackground: (
        width: 1280,
        height: 720,
        aspect: PlaceholderImages.creditsBackgroundAspect,
      ),
    };

    for (final entry in expected.entries) {
      test('${entry.key} is ${entry.value.width}x${entry.value.height}', () {
        expect(
          File(entry.key).existsSync(),
          isTrue,
          reason: '${entry.key} is missing from the project',
        );
        final size = pngSize(entry.key);
        expect(size.width, entry.value.width);
        expect(size.height, entry.value.height);
        expect(
          size.width / size.height,
          closeTo(entry.value.aspect, 0.0001),
          reason: 'the shape written down in PlaceholderImages is wrong',
        );
      });
    }

    test('every picture folder is registered in pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('- assets/images/'));
      expect(pubspec, contains('- assets/audio/'));
    });
  });
}
