import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/placeholder_images.dart';
import 'package:nha_hau_le/screens/ui_config.dart';
import 'package:nha_hau_le/widgets/contained_image.dart';

const Map<String, double> fullScreenPictures = <String, double>{
  PlaceholderImages.mainMenuBackground:
      PlaceholderImages.mainMenuBackgroundAspect,
  PlaceholderImages.introPortrait: PlaceholderImages.introPortraitAspect,
  PlaceholderImages.introCourt: PlaceholderImages.introCourtAspect,
  PlaceholderImages.creditsStoryBackground:
      PlaceholderImages.creditsBackgroundAspect,
  PlaceholderImages.creditsNamesBackground:
      PlaceholderImages.creditsBackgroundAspect,
};

const Size widePhone = Size(960, 450);
const Size narrowPhone = Size(720, 540);

Future<void> pumpOn(
  WidgetTester tester,
  Size size,
  ContainedImage image,
) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SizedBox.expand(child: image)),
    ),
  );
  await tester.pump();
}

int featherBands(WidgetTester tester) {
  return tester
      .widgetList<DecoratedBox>(find.byType(DecoratedBox))
      .where((box) => (box.decoration as BoxDecoration).gradient != null)
      .length;
}

void main() {
  group('1. where the picture lands', () {
    test('it is never cropped and never stretched', () {
      for (final entry in fullScreenPictures.entries) {
        for (final screen in <Size>[widePhone, narrowPhone]) {
          final rect = shownRect(screen: screen, imageAspectRatio: entry.value);
          expect(
            rect.width / rect.height,
            closeTo(entry.value, 0.001),
            reason: '${entry.key} keeps its shape on $screen',
          );
          expect(
            rect.width,
            lessThanOrEqualTo(screen.width + 0.01),
            reason: '${entry.key} fits across on $screen',
          );
          expect(
            rect.height,
            lessThanOrEqualTo(screen.height + 0.01),
            reason: '${entry.key} fits down on $screen',
          );
          final touches =
              (rect.width - screen.width).abs() < 0.01 ||
              (rect.height - screen.height).abs() < 0.01;
          expect(touches, isTrue, reason: '${entry.key} fills $screen one way');
        }
      }
    });

    test('a picture squarer than the screen leaves bars at the sides', () {
      final rect = shownRect(
        screen: widePhone,
        imageAspectRatio: PlaceholderImages.introPortraitAspect,
      );
      expect(rect.height, widePhone.height);
      expect(rect.left, greaterThan(0));
      expect(rect.right, lessThan(widePhone.width));
    });

    test('a picture wider than the screen leaves bars above and below', () {
      final rect = shownRect(
        screen: narrowPhone,
        imageAspectRatio: PlaceholderImages.introCourtAspect,
      );
      expect(rect.width, narrowPhone.width);
      expect(rect.top, greaterThan(0));
      expect(rect.bottom, lessThan(narrowPhone.height));
    });

    test('zooming in puts the chosen point in the middle of the screen', () {
      final rect = shownRect(
        screen: widePhone,
        imageAspectRatio: PlaceholderImages.introCourtAspect,
        scale: introZoomInScale,
        focusX: introZoomFocusX,
        focusY: introZoomFocusY,
      );
      expect(
        rect.left + introZoomFocusX * rect.width,
        closeTo(widePhone.width / 2, 0.001),
      );
      expect(
        rect.top + introZoomFocusY * rect.height,
        closeTo(widePhone.height / 2, 0.001),
      );
      expect(rect.left, lessThan(0));
      expect(rect.right, greaterThan(widePhone.width));
      expect(rect.top, lessThan(0));
      expect(rect.bottom, greaterThan(widePhone.height));
    });
  });

  group('2. the soft edges', () {
    testWidgets('a square picture is feathered at its two side edges', (
      tester,
    ) async {
      await pumpOn(
        tester,
        widePhone,
        const ContainedImage(
          assetPath: PlaceholderImages.introPortrait,
          imageAspectRatio: PlaceholderImages.introPortraitAspect,
        ),
      );

      expect(
        featherBands(tester),
        2,
        reason: 'the two sides are inset; the top and bottom are not',
      );
    });

    testWidgets('a wide picture on a narrow screen is feathered top and '
        'bottom', (tester) async {
      await pumpOn(
        tester,
        narrowPhone,
        const ContainedImage(
          assetPath: PlaceholderImages.introCourt,
          imageAspectRatio: PlaceholderImages.introCourtAspect,
        ),
      );

      expect(featherBands(tester), 2);
    });

    testWidgets('a picture that exactly fits gets no soft edge at all', (
      tester,
    ) async {
      await pumpOn(
        tester,
        widePhone,
        ContainedImage(
          assetPath: PlaceholderImages.mainMenuBackground,
          imageAspectRatio: widePhone.width / widePhone.height,
        ),
      );

      expect(featherBands(tester), 0);
    });

    testWidgets('a picture zoomed past every edge gets none either', (
      tester,
    ) async {
      await pumpOn(
        tester,
        widePhone,
        const ContainedImage(
          assetPath: PlaceholderImages.introCourt,
          imageAspectRatio: PlaceholderImages.introCourtAspect,
          scale: introZoomInScale,
          focusX: introZoomFocusX,
          focusY: introZoomFocusY,
        ),
      );

      expect(featherBands(tester), 0);
    });

    testWidgets('and none when it is turned off', (tester) async {
      await pumpOn(
        tester,
        widePhone,
        const ContainedImage(
          assetPath: PlaceholderImages.introPortrait,
          imageAspectRatio: PlaceholderImages.introPortraitAspect,
          featherOpacity: 0,
        ),
      );

      expect(featherBands(tester), 0);
    });
  });

  group('3. turning the colour and the light down', () {
    test('a saturation of 1 and a brightness of 1 change nothing', () {
      final matrix = pictureFilterMatrix(saturation: 1, brightness: 1);
      expect(matrix[0], closeTo(1, 0.0001));
      expect(matrix[6], closeTo(1, 0.0001));
      expect(matrix[12], closeTo(1, 0.0001));
      expect(matrix[1], closeTo(0, 0.0001));
      expect(matrix[5], closeTo(0, 0.0001));
    });

    test('no colour leaves grey of the same lightness', () {
      final matrix = pictureFilterMatrix(saturation: 0, brightness: 1);
      for (var row = 0; row < 3; row++) {
        final start = row * 5;
        expect(
          matrix[start] + matrix[start + 1] + matrix[start + 2],
          closeTo(1, 0.0001),
        );
      }
      expect(matrix[0], closeTo(matrix[5], 0.0001));
      expect(matrix[0], closeTo(matrix[10], 0.0001));
    });

    test('brightness scales the whole thing and keeps the colour', () {
      final full = pictureFilterMatrix(saturation: 1, brightness: 1);
      final dim = pictureFilterMatrix(
        saturation: 1,
        brightness: settingsBackgroundBrightness,
      );
      for (var i = 0; i < 15; i++) {
        expect(dim[i], closeTo(full[i] * settingsBackgroundBrightness, 0.0001));
      }
      expect(dim[18], 1);
    });
  });
}
