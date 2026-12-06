import 'dart:convert';
import 'dart:ui';

import 'package:http/http.dart' as http;

/// A state's constituency outlines, by seat number, as longitude and latitude.
class ElectionMap {
  final Map<int, List<List<Offset>>> seats;
  final String attribution;

  const ElectionMap(this.seats, this.attribution);

  static ElectionMap parse(String body) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    return ElectionMap({
      for (final e in (json['seats'] as Map<String, dynamic>).entries)
        int.parse(e.key): [
          for (final ring in e.value as List)
            [
              for (final p in ring as List)
                Offset(
                  ((p as List)[0] as num).toDouble(),
                  (p[1] as num).toDouble(),
                ),
            ],
        ],
    }, json['attribution'] as String? ?? '');
  }

  /// Reads a map file; tests replace it.
  static Future<ElectionMap> Function(String url) load = fetch;

  static Future<ElectionMap> fetch(String url) async {
    final response = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw http.ClientException('Map: ${response.statusCode}');
    }
    return parse(utf8.decode(response.bodyBytes));
  }
}
