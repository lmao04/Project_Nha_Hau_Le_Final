import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:nha_hau_le/game/field_camera.dart';

FieldCamera cameraForTesting() =>
    FieldCamera(view: const Rect.fromLTWH(0, 0, 1180, 450), zoomedInWidth: 800);

bool staysOnTheField(FieldCamera camera) {
  final seen = camera.visible;
  return seen.left >= camera.view.left - 0.0001 &&
      seen.right <= camera.view.right + 0.0001 &&
      seen.top >= camera.view.top - 0.0001 &&
      seen.bottom <= camera.view.bottom + 0.0001;
}

void main() {
  group('where it starts', () {
    test('zoomed right out, with the whole field on screen', () {
      final camera = cameraForTesting();

      expect(camera.zoom, FieldCamera.minZoom);
      expect(camera.isZoomedOut, isTrue);
      expect(camera.visible, camera.view);
      expect(camera.centre, camera.view.center);
    });

    test('its zoom limits come from the two widths', () {
      final camera = cameraForTesting();

      expect(FieldCamera.minZoom, 1);
      expect(camera.maxZoom, 1180 / 800);
    });
  });

  group('zooming', () {
    test('it will not zoom further out than the whole field', () {
      final camera = cameraForTesting();

      camera.zoomTo(0.2);

      expect(camera.zoom, FieldCamera.minZoom);
      expect(camera.visible, camera.view);
    });

    test('it will not zoom further in than the limit', () {
      final camera = cameraForTesting();

      camera.zoomTo(99);

      expect(camera.zoom, camera.maxZoom);
      expect(camera.visible.width, closeTo(800, 0.0001));
    });

    test('zoomed in, less of the field is on screen', () {
      final camera = cameraForTesting();

      camera.zoomTo(camera.maxZoom);

      expect(camera.visible.width, lessThan(camera.view.width));
      expect(camera.visible.height, lessThan(camera.view.height));
      expect(staysOnTheField(camera), isTrue);
    });

    test('it keeps the spot it was asked to zoom around still', () {
      final camera = cameraForTesting();
      const spot = Offset(600, 225);
      final before = camera.visible;
      final acrossBefore = (spot.dx - before.left) / before.width;

      camera.zoomTo(1.3, around: spot);

      final after = camera.visible;
      expect(
        (spot.dx - after.left) / after.width,
        closeTo(acrossBefore, 0.001),
      );
    });

    test('zooming around a far corner still leaves the view on the field', () {
      final camera = cameraForTesting();

      camera.zoomTo(camera.maxZoom, around: camera.view.topLeft);

      expect(staysOnTheField(camera), isTrue);
      expect(camera.visible.left, camera.view.left);
      expect(camera.visible.top, camera.view.top);
    });

    test('zoomBy steps in and out from where it is', () {
      final camera = cameraForTesting();

      camera.zoomBy(0.25);
      expect(camera.zoom, closeTo(1.25, 0.0001));

      camera.zoomBy(-0.1);
      expect(camera.zoom, closeTo(1.15, 0.0001));
    });
  });

  group('panning', () {
    test('zoomed out there is nothing to pan, so the view stays put', () {
      final camera = cameraForTesting();

      camera.panBy(const Offset(400, 200));

      expect(camera.centre, camera.view.center);
      expect(camera.visible, camera.view);
    });

    test('zoomed in it slides by what it is given', () {
      final camera = cameraForTesting();
      camera.zoomTo(camera.maxZoom);
      final from = camera.centre;

      camera.panBy(const Offset(40, 20));

      expect(camera.centre.dx, closeTo(from.dx + 40, 0.0001));
      expect(camera.centre.dy, closeTo(from.dy + 20, 0.0001));
    });

    test('it stops at the edge of the field rather than sliding past it', () {
      final camera = cameraForTesting();
      camera.zoomTo(camera.maxZoom);

      camera.panBy(const Offset(-9999, -9999));

      expect(camera.visible.left, closeTo(camera.view.left, 0.0001));
      expect(camera.visible.top, closeTo(camera.view.top, 0.0001));
      expect(staysOnTheField(camera), isTrue);

      camera.panBy(const Offset(9999, 9999));

      expect(camera.visible.right, closeTo(camera.view.right, 0.0001));
      expect(camera.visible.bottom, closeTo(camera.view.bottom, 0.0001));
      expect(staysOnTheField(camera), isTrue);
    });

    test('a long walk about never slides off the field', () {
      final camera = cameraForTesting();
      final random = Random(11);

      for (var step = 0; step < 300; step++) {
        camera.zoomTo(1 + random.nextDouble() * 0.8);
        camera.panBy(
          Offset(
            random.nextDouble() * 900 - 450,
            random.nextDouble() * 500 - 250,
          ),
        );
        expect(staysOnTheField(camera), isTrue, reason: 'step $step');
      }
    });
  });

  group('jumping with the minimap', () {
    test('it puts the spot tapped in the middle of the view', () {
      final camera = cameraForTesting();
      camera.zoomTo(camera.maxZoom);

      camera.lookAt(const Offset(600, 225));

      expect(camera.centre.dx, closeTo(600, 0.0001));
      expect(camera.centre.dy, closeTo(225, 0.0001));
    });

    test('a tap near a corner gets as close as the field allows', () {
      final camera = cameraForTesting();
      camera.zoomTo(camera.maxZoom);

      camera.lookAt(camera.view.bottomRight);

      expect(staysOnTheField(camera), isTrue);
      expect(camera.visible.right, closeTo(camera.view.right, 0.0001));
      expect(camera.visible.bottom, closeTo(camera.view.bottom, 0.0001));
    });
  });

  group('putting it back', () {
    test('reset shows the whole field again', () {
      final camera = cameraForTesting();
      camera.zoomTo(camera.maxZoom);
      camera.panBy(const Offset(300, 100));

      camera.reset();

      expect(camera.isZoomedOut, isTrue);
      expect(camera.visible, camera.view);
    });
  });

  group('telling the screen', () {
    test('zooming, panning and jumping each ask for a redraw', () {
      final camera = cameraForTesting();
      var redraws = 0;
      camera.addListener(() => redraws++);

      camera.zoomTo(1.2);
      camera.panBy(const Offset(10, 0));
      camera.lookAt(const Offset(700, 200));
      camera.reset();

      expect(redraws, 4);
    });
  });
}
