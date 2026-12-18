import 'package:flutter/material.dart';

class GameButton extends StatelessWidget {
  const GameButton({
    required this.label,
    required this.onPressed,
    this.width = 190,
    super.key,
  });

  final String label;

  final VoidCallback onPressed;

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 46,
      child: ElevatedButton(onPressed: onPressed, child: Text(label)),
    );
  }
}
