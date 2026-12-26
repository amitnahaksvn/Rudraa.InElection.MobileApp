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
///   "sections": {"keyStories": {"title": "Key Stories", "link": "See All"},
///                "milestones": {"hidden": true}},
///   "tiles": {"seats": {"caption": "Seats"},
///             "polls": {"hidden": true}}
/// }
/// ```
///
/// Sections, on the roadmap page: keyStories, milestones. Tiles: parties,
/// manifestos and polls are pages, and seats and results are ways in from the
/// cover. What is marked `hidden` is not drawn, or not a way in.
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
}
