library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

const String pinSalt = '8688e1fc25352c5075ab663e09fc4479';

const String pinHash =
    '26ad804ca68d1cf83e61e1188bf6bfa9e9514a17c50b9cf412f43c4ded93d173';

const int pinLength = 4;

String hashOfPin(String digits, {required String salt}) =>
    sha256.convert(utf8.encode(salt + digits)).toString();

bool isCorrectPin(
  String digits, {
  String salt = pinSalt,
  String expectedHash = pinHash,
}) {
  if (digits.length != pinLength) {
    return false;
  }
  return hashOfPin(digits, salt: salt) == expectedHash;
}
