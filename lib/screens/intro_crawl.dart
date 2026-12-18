library;

import 'ui_config.dart';

int countWords(String text) {
  final pieces = text.split(RegExp(r'[\s\u2013\u2014]+'));
  return pieces.where((piece) => piece.isNotEmpty).length;
}

Duration readingTimeFor(int words) {
  if (words <= 0) {
    return Duration.zero;
  }
  final seconds = words / crawlWordsPerMinute * 60;
  return Duration(microseconds: (seconds * 1000000).round());
}

double crawlPixelsPerSecond({required double blockHeight, required int words}) {
  final reading = readingTimeFor(words);
  if (blockHeight <= 0 || reading == Duration.zero) {
    return 0;
  }
  return blockHeight / (reading.inMicroseconds / 1000000);
}

Duration crawlTimeFor({
  required double blockHeight,
  required double startTop,
  required int words,
}) {
  final speed = crawlPixelsPerSecond(blockHeight: blockHeight, words: words);
  if (speed <= 0) {
    return Duration.zero;
  }
  final distance = startTop + blockHeight;
  return Duration(microseconds: (distance / speed * 1000000).round());
}

double crawlStartTop({
  required double screenHeight,
  required double firstParagraphHeight,
  required double secondParagraphHeight,
  required double paragraphGap,
}) {
  final visible =
      firstParagraphHeight +
      paragraphGap +
      secondParagraphHeight * introSecondParagraphVisibleFraction;
  final top = (screenHeight - visible) / 2;
  return top < 0 ? 0 : top;
}
