/// Western digits with thousands groups («1,240») — no intl dependency.
String formatCalories(int value) {
  final String digits = value.abs().toString();
  final StringBuffer grouped = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    grouped.write(digits[i]);
    final int remaining = digits.length - i;
    if (remaining > 1 && remaining % 3 == 1) {
      grouped.write(',');
    }
  }
  return value < 0 ? '-$grouped' : grouped.toString();
}

/// Wraps [value] in a bidi isolate so a Latin number keeps its own
/// direction inside an Arabic sentence.
///
/// Without it «1,240 سعرة» can render with the number and unit swapped,
/// because the surrounding right-to-left run drags the digits along with
/// it. Built from code points rather than `\u` escapes so the characters
/// stay visible to a reader of this file and cannot be silently mangled
/// by an editor that normalises invisible marks.
String isolateNumber(String value) {
  final String firstStrongIsolate = String.fromCharCode(0x2066);
  final String popDirectionalIsolate = String.fromCharCode(0x2069);
  return '$firstStrongIsolate$value$popDirectionalIsolate';
}
