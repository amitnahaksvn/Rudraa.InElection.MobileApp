import '../../../core/localization/news_language.dart';
import '../../../core/network/api_client.dart';

/// The editorial pages of a Pulse topic, which follow its dashboard in the
/// story reader. The server makes them from the topic's record and articles
/// (see its `PulseStoryBuilder`); the app only draws what it is given, in one
/// of five templates, so a new topic or page needs no app update.
class PulseStory {
  final String incidentId, title;
  final List<StoryCard> cards;

  const PulseStory({
    required this.incidentId,
    required this.title,
    required this.cards,
  });

  factory PulseStory.fromJson(Map<String, dynamic> json) => PulseStory(
    incidentId: json['incidentId'] as String? ?? '',
    title: json['title'] as String? ?? '',
    cards: [
      for (final card in json['cards'] as List? ?? const [])
        if (card is Map<String, dynamic>) StoryCard.fromJson(card),
    ],
  );

  /// Reads a topic's story; tests replace it. A topic with none is an error.
  static Future<PulseStory> Function(String incidentId) load = fetch;

  static Future<PulseStory> fetch(String incidentId) async {
    final body = await const ApiClient().getPublic(
      withNewsLanguage('/api/NewsFeed/pulse/$incidentId/story'),
      cacheFor: const Duration(minutes: 10),
    );
    return PulseStory.fromJson(body as Map<String, dynamic>);
  }
}

/// The five ways a page is drawn.
///
/// [summit] is the template for Summit-type Pulses (G20, BRICS and every
/// future summit): the pages after the dashboard are drawn as dark,
/// full-bleed insight pages over the summit's photograph. A summit's
/// pages are made from its own record (see `summit_insight_pages`) and
/// take precedence over generic server story cards, whose latest
/// developments are folded into the insight pages instead; a server
/// card with `"template": "summit"` also uses it. A new summit needs
/// only its data, never new code. The dashboard first page is not part
/// of this template and is left exactly as it was.
enum StoryTemplate { editorial, numbers, impact, timeline, summit }

/// One line of a page: an icon name (on a timeline `done` or `upcoming`), an
/// optional lead-in (a date, a figure or a heading) and the words.
class StoryItem {
  final String icon;
  final String? title;
  final String text;
  final String? imageUrl;
  const StoryItem({
    required this.icon,
    this.title,
    required this.text,
    this.imageUrl,
  });

  factory StoryItem.fromJson(Map<String, dynamic> json) => StoryItem(
    icon: json['icon'] as String? ?? '',
    title: _clean(json['title']),
    text: _clean(json['text']) ?? '',
    imageUrl: _clean(json['imageUrl']),
  );
}

/// A photograph on a page, and what it shows.
class StoryImage {
  final String url;
  final String? caption;
  const StoryImage({required this.url, this.caption});
}

/// One editorial page.
class StoryCard {
  final StoryTemplate template;

  /// The page's own headline, and the fixed heading the app words and
  /// translates itself ("Why it matters") when the page has no headline.
  final String? title, heading, imageUrl, kicker;
  final List<String> paragraphs, sources;

  /// The one big figure of a page.
  final ({String value, String label})? stat;
  final List<StoryItem> items;
  final List<StoryImage> images;

  /// "explore" or "end": the buttons at the foot of a timeline.
  final String? action;

  /// Which summit insight page this is — "cover", "why", "numbers",
  /// "agenda", "who", "moments", "developments" or "closing" — where
  /// the page was made from a summit's record or the server names it.
  /// Optional and
  /// additive: a summit card without one is drawn as a narrative page.
  final String? variant;

  /// The two halves of an impact page's cause-and-effect split, where the
  /// page has them: a small label, the words that carry it, and an icon
  /// name. Optional and additive — a server that never sends them simply
  /// gets the photographic or illustrated panels instead.
  final ({String label, String value, String icon})? cause, effect;

  /// Who is in the room, on a summit page: the member countries and the
  /// invited guests, each with its flag emoji where the record has one.
  /// Optional and additive — a card without them simply has no chips.
  final List<({String name, String? flag})> participants, guests;

  /// What a summit is about, on a summit page: an icon name, the focus
  /// area as the item's title and a short detail as its text. The server
  /// may send them as `{icon, label, detail}` (the event record's shape)
  /// or as ordinary items; both are read.
  final List<StoryItem> focus;

  /// The part of the photograph to keep in view where it is cropped, -1 to 1
  /// as in [Alignment].
  final double focusX;

  const StoryCard({
    required this.template,
    this.title,
    this.heading,
    this.imageUrl,
    this.kicker,
    this.paragraphs = const [],
    this.sources = const [],
    this.stat,
    this.items = const [],
    this.images = const [],
    this.action,
    this.variant,
    this.cause,
    this.effect,
    this.participants = const [],
    this.guests = const [],
    this.focus = const [],
    this.focusX = 0,
  });

  factory StoryCard.fromJson(Map<String, dynamic> json) {
    List<String> words(String key) => [
      for (final w in json[key] as List? ?? const [])
        if (_clean(w) != null) _clean(w)!,
    ];
    final stat = json['stat'];
    final value = stat is Map ? _clean(stat['value']) : null;
    ({String label, String value, String icon})? half(String key) {
      final raw = json[key];
      if (raw is! Map) return null;
      final words = _clean(raw['value']);
      if (words == null) return null;
      return (
        label: _clean(raw['label']) ?? '',
        value: words,
        icon: _clean(raw['icon']) ?? '',
      );
    }

    List<({String name, String? flag})> countries(String key) => [
      for (final c in json[key] as List? ?? const [])
        if (c is Map && _clean(c['name']) != null)
          (name: _clean(c['name'])!, flag: _clean(c['flag'])),
    ];

    return StoryCard(
      // An unknown template (a newer server) is drawn as the editorial one.
      template: StoryTemplate.values.firstWhere(
        (t) => t.name == json['template'],
        orElse: () => StoryTemplate.editorial,
      ),
      title: _clean(json['title']),
      heading: _clean(json['heading']),
      imageUrl: _clean(json['imageUrl']),
      kicker: _clean(json['kicker']),
      paragraphs: words('paragraphs'),
      sources: words('sources'),
      stat: value == null
          ? null
          : (value: value, label: _clean((stat as Map)['label']) ?? ''),
      items: [
        for (final i in json['items'] as List? ?? const [])
          if (i is Map<String, dynamic> &&
              (_clean(i['text']) != null || _clean(i['title']) != null))
            StoryItem.fromJson(i),
      ],
      images: [
        for (final i in json['images'] as List? ?? const [])
          if (i is Map<String, dynamic> && _clean(i['url']) != null)
            StoryImage(url: _clean(i['url'])!, caption: _clean(i['caption'])),
      ],
      action: _clean(json['action']),
      variant: _clean(json['variant']),
      cause: half('cause'),
      effect: half('effect'),
      participants: countries('participants'),
      guests: countries('guests'),
      focus: [
        for (final f in json['focus'] as List? ?? const [])
          if (f is Map &&
              (_clean(f['label']) != null || _clean(f['title']) != null))
            StoryItem(
              icon: _clean(f['icon']) ?? '',
              title: _clean(f['label']) ?? _clean(f['title']),
              text: _clean(f['detail']) ?? _clean(f['text']) ?? '',
            ),
      ],
      focusX: ((json['focusX'] as num?)?.toDouble() ?? 0).clamp(-1.0, 1.0),
    );
  }
}

String? _clean(Object? value) {
  final text = value is String ? value.trim() : '';
  return text.isEmpty ? null : text;
}
