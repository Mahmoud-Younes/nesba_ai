/// Normalises digits typed on an Arabic keyboard to Latin ones.
///
/// An Arabic-first app cannot treat ٧٠ as unparseable: the user typed
/// seventy, and `int.parse` would throw. Both the Arabic-Indic block
/// (٠-٩) and the Eastern Arabic-Indic block (۰-۹) are accepted, because
/// which one a keyboard emits depends on the layout, not on the person.
///
/// Also strips the Arabic decimal separator onto a dot so a weight of
/// ٧٠٫٥ parses as 70.5.
String normalizeNumerals(String input) {
  const int arabicIndicZero = 0x0660;
  const int easternIndicZero = 0x06F0;
  const int latinZero = 0x0030;

  final StringBuffer buffer = StringBuffer();
  for (final int rune in input.runes) {
    if (rune >= arabicIndicZero && rune <= arabicIndicZero + 9) {
      buffer.writeCharCode(latinZero + (rune - arabicIndicZero));
    } else if (rune >= easternIndicZero && rune <= easternIndicZero + 9) {
      buffer.writeCharCode(latinZero + (rune - easternIndicZero));
    } else if (rune == 0x066B || rune == 0x060C) {
      // Arabic decimal separator and comma both stand in for a point.
      buffer.write('.');
    } else {
      buffer.writeCharCode(rune);
    }
  }
  return buffer.toString();
}

/// Parses a number the user typed, in either numeral system.
double? parseDecimal(String input) =>
    double.tryParse(normalizeNumerals(input).trim());

/// Parses a whole number the user typed, in either numeral system.
int? parseWhole(String input) {
  final double? value = parseDecimal(input);
  return value?.round();
}
