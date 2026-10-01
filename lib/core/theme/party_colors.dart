import 'package:flutter/material.dart';

/// Resolves a party's brand colour from the free-text `colors` field that the
/// API returns (e.g. "Saffron", "Sky blue (customary)", "Red and Green").
///
/// The backend stores colours as human descriptions rather than hex codes, so
/// we map the common Indian-politics colour words to a vivid, legible swatch.
/// When several colours are named we take the first recognised one; when none
/// match we fall back to [fallback] (usually the lean-based colour).
Color partyBrandColor(String? colorsText, {required Color fallback}) {
  if (colorsText == null || colorsText.trim().isEmpty) return fallback;
  final t = colorsText.toLowerCase();

  // The colour named first in the text wins ("Red and Green" is red). Where
  // two words start at the same place, the more specific one, listed first,
  // is kept ("sky blue" over "blue").
  Color? found;
  var foundAt = t.length;
  for (final entry in _colorWords) {
    final at = t.indexOf(entry.key);
    if (at >= 0 && at < foundAt) {
      found = entry.value;
      foundAt = at;
    }
  }
  return found ?? fallback;
}

/// A readable on-colour (text/icon) for a given brand colour, picked by luma.
Color onBrandColor(Color brand) {
  final luma = (0.299 * brand.r + 0.587 * brand.g + 0.114 * brand.b);
  return luma > 0.62 ? const Color(0xFF161B2E) : Colors.white;
}

/// A stable, politically-neutral fallback colour for a party with no
/// recognised [colors] description — picked deterministically from
/// [partyCode] so the same party always gets the same colour, with no
/// left/right/centre connotation.
Color partyFallbackColor(String partyCode) {
  final index = partyCode.hashCode.abs() % _fallbackPalette.length;
  return _fallbackPalette[index];
}

const List<Color> _fallbackPalette = [
  Color(0xFF2D7FF9),
  Color(0xFF1B9E4B),
  Color(0xFFF4663A),
  Color(0xFF8B5CF6),
  Color(0xFFEC4899),
  Color(0xFF0E8A86),
  Color(0xFFF2B705),
  Color(0xFF7A8699),
];

// Most → least specific. Multi-word keys ("sky blue") must precede their
// single-word counterparts ("blue") so the richer match wins.
const List<MapEntry<String, Color>> _colorWords = [
  MapEntry('saffron', Color(0xFFFF8C1A)),
  MapEntry('sky blue', Color(0xFF4FA3E3)),
  MapEntry('navy', Color(0xFF1F3A93)),
  MapEntry('green', Color(0xFF1B9E4B)),
  MapEntry('blue', Color(0xFF2D7FF9)),
  MapEntry('red', Color(0xFFE03B3B)),
  MapEntry('yellow', Color(0xFFF2B705)),
  MapEntry('orange', Color(0xFFF4663A)),
  MapEntry('pink', Color(0xFFEC4899)),
  MapEntry('violet', Color(0xFF7C5CFC)),
  MapEntry('purple', Color(0xFF8B5CF6)),
  MapEntry('maroon', Color(0xFF9B2D30)),
  MapEntry('brown', Color(0xFF8D5A2B)),
  MapEntry('black', Color(0xFF3A3F4B)),
  MapEntry('grey', Color(0xFF7A8699)),
  MapEntry('gray', Color(0xFF7A8699)),
];
