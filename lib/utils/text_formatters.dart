import 'package:flutter/services.dart';

/// Capitalizes the first letter of EVERY word (Title Case)
/// Example: "monstera deliciosa" -> "Monstera Deliciosa"
String capitalizeFirstWord(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return '';

  return trimmed
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');
}

/// TextInputFormatter that automatically capitalizes the first letter
/// of EVERY word as the user types so all inputs stay standardized.
class FirstLetterCapitalizer extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty) return newValue;

    final buffer = StringBuffer();
    bool capitalizeNext = true;

    for (int i = 0; i < text.length; i++) {
      final char = text[i];
      if (capitalizeNext && char != ' ') {
        buffer.write(char.toUpperCase());
        capitalizeNext = false;
      } else {
        buffer.write(char);
        if (char == ' ') {
          capitalizeNext = true;
        }
      }
    }

    return newValue.copyWith(
      text: buffer.toString(),
      selection: newValue.selection,
      composing: TextRange.empty,
    );
  }
}
