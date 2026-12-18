import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'game_area.dart';

class FieldCamera extends ChangeNotifier {
  FieldCamera({required this.view, required this.zoomedInWidth})
    : _centre = view.center;

  factory FieldCamera.forTheField() => FieldCamera(
    view: Rect.fromLTWH(0, 0, fieldViewWidth, fieldViewHeight),
    zoomedInWidth: gameWidth,
  );

  final Rect view;

  final double zoomedInWidth;

  static const double minZoom = 1;

  double get maxZoom => view.width / zoomedInWidth;

  double get zoom => _zoom;
  double _zoom = minZoom;

  Offset get centre => _centre;
  Offset _centre;

  Size get visibleSize => Size(view.width / _zoom, view.height / _zoom);

  Rect get visible => Rect.fromCenter(
    center: _centre,
    width: visibleSize.width,
    height: visibleSize.height,
  );

  bool get isZoomedOut => _zoom <= minZoom + _closeEnough;

  bool get isZoomedIn => _zoom >= maxZoom - _closeEnough;

  static const double _closeEnough = 0.0001;

  void zoomTo(double wanted, {Offset? around}) {
    final next = wanted.clamp(minZoom, maxZoom);
    if (next == _zoom) {
      return;
    }

    final before = visible;
    final acrossView = around == null
        ? const Offset(0.5, 0.5)
        : Offset(
            (around.dx - before.left) / before.width,
            (around.dy - before.top) / before.height,
          );

    _zoom = next;

    final after = visibleSize;
    final anchor = around ?? _centre;
    _settle(
      Offset(
        anchor.dx - after.width * acrossView.dx + after.width / 2,
        anchor.dy - after.height * acrossView.dy + after.height / 2,
      ),
    );
  }

  void zoomBy(double change, {Offset? around}) =>
      zoomTo(_zoom + change, around: around);

  void panBy(Offset delta) => _settle(_centre + delta);

  void lookAt(Offset point) => _settle(point);

  void reset() {
    _zoom = minZoom;
    _settle(view.center);
  }

  void _settle(Offset wanted) {
    final half = visibleSize;
    final settled = Offset(
      _between(
        wanted.dx,
        view.left + half.width / 2,
        view.right - half.width / 2,
      ),
      _between(
        wanted.dy,
        view.top + half.height / 2,
        view.bottom - half.height / 2,
      ),
    );
    if (settled == _centre) {
      notifyListeners();
      return;
    }
    _centre = settled;
    notifyListeners();
  }

  static double _between(double value, double lowest, double highest) =>
      highest <= lowest ? (lowest + highest) / 2 : value.clamp(lowest, highest);
}
