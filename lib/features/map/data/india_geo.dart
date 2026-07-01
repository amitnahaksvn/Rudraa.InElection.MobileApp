import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// A single state's outline, as one or more polygon rings in lng/lat space.
/// Stored as [Offset] where `dx` = longitude and `dy` = latitude.
class StateShape {
  final String name;
  final List<List<Offset>> rings;
  const StateShape(this.name, this.rings);
}

/// Loads and parses the bundled, simplified India-states outline asset.
Future<List<StateShape>> loadIndiaStates() async {
  final raw = await rootBundle.loadString('assets/geo/india_states.json');
  final data = jsonDecode(raw) as Map<String, dynamic>;
  final states = data['states'] as List<dynamic>;

  return states.map((s) {
    final m = s as Map<String, dynamic>;
    final rings = (m['polys'] as List<dynamic>).map((ring) {
      return (ring as List<dynamic>).map((pt) {
        final p = pt as List<dynamic>;
        return Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());
      }).toList();
    }).toList();
    return StateShape(m['name'] as String, rings);
  }).toList();
}

/// Normalises a state name so the geographic outline (which uses some older
/// spellings) lines up with the names the API returns.
String normaliseStateName(String name) {
  final n = name.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  const aliases = {
    'orissa': 'odisha',
    'uttaranchal': 'uttarakhand',
    'pondicherry': 'puducherry',
    'nctofdelhi': 'delhi',
  };
  return aliases[n] ?? n;
}
