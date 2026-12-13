import '../../../core/localization/app_localizations.dart';

/// How a state election's page words and arranges itself, from the `template`
/// object of the election's data file. Every part is optional: what the file
/// leaves out is the app's usual wording, so a new election needs only the
/// parts that differ.
///
/// ```json
/// "template": {
///   "stateName": "Uttar Pradesh",
///   "keyImpacts": ["critical"],
///   "pages": {"seats": "{state} seats", "results": "{state} results",
///             "polls": "{state} Polls", "manifestos": "{state} manifestos"},
///   "sections": {"keyStories": {"title": "Key Stories", "link": "See all"},
///                "explore": {"title": "Explore"},
///                "milestones": {"title": "Milestones", "link": "Full timeline"}},
///   "tiles": {"seats": {"caption": "Seats", "title": "Constituencies",
///                       "icon": "map", "colors": ["#3B82F6", "#8B5CF6"]},
///             "results": {"caption": "Won in {year}"},
///             "polls": {"hidden": true}}
/// }
/// ```
///
/// Sections: keyStories, explore, milestones. Tiles: seats, parties, results,
/// manifestos, polls. A tile or section marked `hidden` is not drawn.
class ElectionTemplate {
  final Map<String, dynamic> _json;

  const ElectionTemplate([this._json = const {}]);

  factory ElectionTemplate.fromJson(Object? json) => ElectionTemplate(
    json is Map ? json.map((k, v) => MapEntry('$k', v)) : const {},
  );

  Object? _at(String path) {
    Object? node = _json;
    for (final part in path.split('.')) {
      if (node is! Map) return null;
      node = node[part];
    }
    return node;
  }

  /// The short name the pages are titled with, where the event's own name does
  /// not give it by dropping " Assembly Election".
  String? get stateName => _text('stateName');

  /// Impact levels that make a development a key story.
  Set<String> get keyImpacts => switch (_at('keyImpacts')) {
    final List list => {
      for (final i in list)
        if (i is String) i.trim().toLowerCase(),
    },
    _ => const {},
  };

  String? _text(String path) =>
      _at(path) is String && (_at(path) as String).isNotEmpty
      ? _at(path) as String
      : null;

  String text(String path, String fallback) => _text(path) ?? fallback;

  bool hidden(String path) => _at('$path.hidden') == true;

  /// A page's title, with {state} replaced.
  String pageTitle(String page, String state, String fallback) =>
      tr(text('pages.$page', fallback)).replaceAll('{state}', state);

  /// An icon's name, if the file names one.
  String? icon(String tile) => _text('tiles.$tile.icon');

  /// A tile's two colours, as 0xAARRGGBB, if the file gives both.
  List<int>? colors(String tile) {
    final list = _at('tiles.$tile.colors');
    if (list is! List || list.length != 2) return null;
    final parsed = [
      for (final c in list)
        if (c is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(c))
          0xFF000000 | int.parse(c.substring(1), radix: 16),
    ];
    return parsed.length == 2 ? parsed : null;
  }
}
