import 'package:flutter/material.dart';

import '../screens/ui_config.dart';

class ContainedImage extends StatelessWidget {
  const ContainedImage({
    required this.assetPath,
    required this.imageAspectRatio,
    this.background = const Color(gameBackgroundColourValue),
    this.featherWidth = backgroundFeatherWidth,
    this.featherOpacity = 1,
    this.scale = 1,
    this.focusX = 0.5,
    this.focusY = 0.5,
    this.saturation = 1,
    this.brightness = 1,
    super.key,
  });

  final String assetPath;

  final double imageAspectRatio;

  final Color background;

  final double featherWidth;

  final double featherOpacity;

  final double scale;

  final double focusX;
  final double focusY;

  final double saturation;

  final double brightness;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = Size(constraints.maxWidth, constraints.maxHeight);
        final shown = shownRect(
          screen: screen,
          imageAspectRatio: imageAspectRatio,
          scale: scale,
          focusX: focusX,
          focusY: focusY,
        );
        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ColoredBox(color: background),
              Positioned.fromRect(rect: shown, child: _picture()),
              ..._feathers(screen, shown),
            ],
          ),
        );
      },
    );
  }

  Widget _picture() {
    final image = Image.asset(
      assetPath,
      fit: BoxFit.fill,
      errorBuilder: (context, error, stack) => ColoredBox(color: background),
    );
    if (saturation == 1 && brightness == 1) {
      return image;
    }
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(
        pictureFilterMatrix(saturation: saturation, brightness: brightness),
      ),
      child: image,
    );
  }

  List<Widget> _feathers(Size screen, Rect shown) {
    if (featherOpacity <= 0 || featherWidth <= 0) {
      return const <Widget>[];
    }
    final width = featherWidth.clamp(0.0, shown.shortestSide / 2);
    if (width <= 0) {
      return const <Widget>[];
    }
    final fade = background.withValues(alpha: featherOpacity);
    final clear = background.withValues(alpha: 0);
    final visible = shown.intersect(Offset.zero & screen);
    if (visible.isEmpty) {
      return const <Widget>[];
    }

    const touching = 1.0;
    return <Widget>[
      if (shown.left > touching)
        _band(
          Rect.fromLTWH(shown.left, visible.top, width, visible.height),
          Alignment.centerLeft,
          Alignment.centerRight,
          fade,
          clear,
        ),
      if (shown.right < screen.width - touching)
        _band(
          Rect.fromLTWH(
            shown.right - width,
            visible.top,
            width,
            visible.height,
          ),
          Alignment.centerRight,
          Alignment.centerLeft,
          fade,
          clear,
        ),
      if (shown.top > touching)
        _band(
          Rect.fromLTWH(visible.left, shown.top, visible.width, width),
          Alignment.topCenter,
          Alignment.bottomCenter,
          fade,
          clear,
        ),
      if (shown.bottom < screen.height - touching)
        _band(
          Rect.fromLTWH(
            visible.left,
            shown.bottom - width,
            visible.width,
            width,
          ),
          Alignment.bottomCenter,
          Alignment.topCenter,
          fade,
          clear,
        ),
    ];
  }

  Widget _band(
    Rect rect,
    Alignment from,
    Alignment to,
    Color fade,
    Color clear,
  ) {
    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: from,
              end: to,
              colors: <Color>[fade, clear],
            ),
          ),
        ),
      ),
    );
  }
}

Rect shownRect({
  required Size screen,
  required double imageAspectRatio,
  double scale = 1,
  double focusX = 0.5,
  double focusY = 0.5,
}) {
  var width = screen.width;
  var height = width / imageAspectRatio;
  if (height > screen.height) {
    height = screen.height;
    width = height * imageAspectRatio;
  }
  width *= scale;
  height *= scale;
  return Rect.fromLTWH(
    screen.width / 2 - focusX * width,
    screen.height / 2 - focusY * height,
    width,
    height,
  );
}

List<double> pictureFilterMatrix({
  required double saturation,
  required double brightness,
}) {
  const double redWeight = 0.2126;
  const double greenWeight = 0.7152;
  const double blueWeight = 0.0722;

  final grey = 1 - saturation;
  final red = grey * redWeight * brightness;
  final green = grey * greenWeight * brightness;
  final blue = grey * blueWeight * brightness;
  final keep = saturation * brightness;

  return <double>[
    red + keep,
    green,
    blue,
    0,
    0,
    red,
    green + keep,
    blue,
    0,
    0,
    red,
    green,
    blue + keep,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}
