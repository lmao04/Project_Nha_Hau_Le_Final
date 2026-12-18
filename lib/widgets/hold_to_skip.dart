import 'dart:async';

import 'package:flutter/material.dart';

import '../screens/ui_config.dart';

class HoldToSkip extends StatefulWidget {
  const HoldToSkip({
    required this.onSkip,
    required this.child,
    this.hold = creditSkipHold,
    super.key,
  });

  final VoidCallback onSkip;

  final Duration hold;

  final Widget child;

  @override
  State<HoldToSkip> createState() => _HoldToSkipState();
}

class _HoldToSkipState extends State<HoldToSkip> {
  Timer? _hold;

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  void _started(PointerDownEvent event) {
    _hold?.cancel();
    _hold = Timer(widget.hold, _finished);
  }

  void _ended(PointerEvent event) {
    _hold?.cancel();
    _hold = null;
  }

  void _finished() {
    _hold = null;
    if (mounted) {
      widget.onSkip();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _started,
      onPointerUp: _ended,
      onPointerCancel: _ended,
      child: widget.child,
    );
  }
}
