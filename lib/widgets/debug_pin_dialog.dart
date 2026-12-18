import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings/debug_pin.dart';
import '../text/game_strings.dart';

class DebugPinDialog extends StatefulWidget {
  const DebugPinDialog({
    this.expectedHash = pinHash,
    this.salt = pinSalt,
    super.key,
  });

  final String expectedHash;
  final String salt;

  static Future<bool> show({
    required BuildContext context,
    String expectedHash = pinHash,
    String salt = pinSalt,
  }) async {
    final unlocked = await showDialog<bool>(
      context: context,
      builder: (context) =>
          DebugPinDialog(expectedHash: expectedHash, salt: salt),
    );
    return unlocked ?? false;
  }

  @override
  State<DebugPinDialog> createState() => _DebugPinDialogState();
}

class _DebugPinDialogState extends State<DebugPinDialog> {
  final TextEditingController _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  void _onChanged(String digits) {
    setState(() {});
    if (digits.length < pinLength) {
      return;
    }
    if (isCorrectPin(
      digits,
      salt: widget.salt,
      expectedHash: widget.expectedHash,
    )) {
      Navigator.of(context).pop(true);
      return;
    }
    _typed.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(GameStrings.pleaseEnterYourBirthday.text),
      content: TextField(
        controller: _typed,
        autofocus: true,
        keyboardType: TextInputType.number,
        maxLength: pinLength,
        obscureText: false,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 28, letterSpacing: 18),
        inputFormatters: <TextInputFormatter>[
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(pinLength),
        ],
        decoration: const InputDecoration(hintText: '— — — —', counterText: ''),
        onChanged: _onChanged,
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(GameStrings.cancel.text),
        ),
      ],
    );
  }
}
