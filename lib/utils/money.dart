/// Money travels as a whole number of the currency's smallest unit. No floating point is used.
library;

String formatAmount(int minor, int decimals) {
  if (decimals == 0) return '$minor';
  final digits = minor.abs().toString().padLeft(decimals + 1, '0');
  final cut = digits.length - decimals;
  return '${minor < 0 ? '-' : ''}${digits.substring(0, cut)}.${digits.substring(cut)}';
}

/// Turns Arabic-Indic and Persian digits and separators into the ASCII forms.
String toWesternDigits(String input) => String.fromCharCodes(
  input.runes.map((c) {
    if (c >= 0x0660 && c <= 0x0669) return c - 0x0660 + 0x30;
    if (c >= 0x06F0 && c <= 0x06F9) return c - 0x06F0 + 0x30;
    if (c == 0x066B) return 0x2E; // Arabic decimal separator
    return c;
  }),
);

/// Null if the text is not a non-negative amount with at most [decimals] decimal places.
int? parseAmount(String input, int decimals) {
  final match = RegExp(
    r'^(\d{1,9})(?:\.(\d*))?$',
  ).firstMatch(toWesternDigits(input.trim()));
  if (match == null) return null;
  final fraction = match.group(2) ?? '';
  if (fraction.length > decimals) return null;
  return int.parse('${match.group(1)}${fraction.padRight(decimals, '0')}');
}
