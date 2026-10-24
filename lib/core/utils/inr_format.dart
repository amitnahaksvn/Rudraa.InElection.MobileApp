/// Indian-rupee formatting helpers for the affidavit/finance screens.
///
/// Affidavit values are large and are conventionally read in the Indian
/// crore/lakh scale (as MyNeta/ADR present them), so we offer a compact form
/// ("₹1.23 Cr") for headline figures and a full Indian-grouped form
/// ("₹1,23,45,678") for exact amounts.
library;

import '../localization/app_localizations.dart';

/// Compact crore/lakh/thousand rendering, e.g. ₹4.12 Cr, ₹56.3 L, ₹8,500.
/// Returns "—" for null so callers can drop it straight into the UI.
String inrCompact(num? value) {
  if (value == null) return '—';
  final v = value.abs();
  final sign = value < 0 ? '-' : '';
  if (v >= 10000000) {
    return '$sign₹${_trim(v / 10000000)} ${tr('Cr')}';
  }
  if (v >= 100000) {
    return '$sign₹${_trim(v / 100000)} ${tr('L')}';
  }
  return '$sign₹${inrGroup(value)}';
}

/// Full amount with Indian digit grouping (3 then 2s), e.g. 1,23,45,678.
String inrGroup(num? value) {
  if (value == null) return '—';
  final isNeg = value < 0;
  // Whole rupees; affidavit paise are rarely meaningful for display.
  final digits = value.abs().round().toString();
  if (digits.length <= 3) return '${isNeg ? '-' : ''}$digits';

  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${isNeg ? '-' : ''}${groups.join(',')},$last3';
}

/// Full rupee amount with the ₹ prefix, e.g. ₹1,23,45,678.
String inrFull(num? value) => value == null ? '—' : '₹${inrGroup(value)}';

String _trim(double d) {
  // Two decimals, but drop trailing ".00" / ".x0" noise.
  var s = d.toStringAsFixed(2);
  if (s.endsWith('0')) s = s.substring(0, s.length - 1);
  if (s.endsWith('.0')) s = s.substring(0, s.length - 2);
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  return s;
}
