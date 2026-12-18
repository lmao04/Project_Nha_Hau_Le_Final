import 'dart:async';

import 'package:flutter/material.dart';
import '../audio/screen_music.dart';
import '../text/game_strings.dart';

class DayTransitionScreen extends StatefulWidget {
  const DayTransitionScreen({required this.day, super.key});

  final int day;

  static const Duration visibleFor = Duration(milliseconds: 1200);

  static Route<void> route({required int day}) {
    return PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 250),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (context, animation, secondaryAnimation) =>
          DayTransitionScreen(day: day),
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  @override
  State<DayTransitionScreen> createState() => _DayTransitionScreenState();
}

class _DayTransitionScreenState extends State<DayTransitionScreen>
    with ScreenMusicMixin<DayTransitionScreen> {
  @override
  ScreenMusic get screenMusic => ScreenMusic.dayCard;

  Timer? _closeTimer;

  @override
  void initState() {
    super.initState();
    _closeTimer = Timer(DayTransitionScreen.visibleFor, _close);
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    super.dispose();
  }

  void _close() {
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E141B),
      body: Center(
        child: Text(
          GameStrings.dayNumber.fill(<Object?>[widget.day]),
          style: const TextStyle(
            fontSize: 56,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            letterSpacing: 2,
          ),
        ),
      ),
    );
  }
}
