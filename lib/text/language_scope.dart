import 'package:flutter/widgets.dart';

import 'game_strings.dart';

class LanguageScope extends StatelessWidget {
  const LanguageScope({required this.builder, super.key});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<GameLanguage>(
      valueListenable: languageNotifier,
      builder: (context, language, child) => builder(context),
    );
  }
}
