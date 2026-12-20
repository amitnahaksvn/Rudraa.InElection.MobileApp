import 'pulse_event.dart';
import 'pulse_story.dart';

/// The insight pages after a summit's dashboard, made from the summit's
/// own record — whether or not the server also sent story cards.
///
/// Every Summit-type Pulse (G20, BRICS and every future summit) gets the
/// same sequence — cover, why it matters, in numbers, on the agenda, the
/// India angle where the record has one, who was in the room, key
/// moments and a closing share page — with a page left out where the
/// record has nothing for it. A data-rich record earns more pages: a
/// long room splits into participants and guests, and the moments are
/// chunked five to a page, so G20's record makes eleven pages after the
/// dashboard. A bare record still gets only cover and closing; pages
/// are never padded to a count. Nothing here is worded for one summit:
/// a new summit needs only its data. The dashboard first page is
/// untouched; these pages follow it in the reader. They take
/// precedence over generic server story cards for a summit — a summit
/// reader must never fall back to the cream editorial templates just
/// because the server also made cards — but the server's latest
/// developments are not lost: they are folded in as dark insight
/// pages of their own, before the closing page.
PulseStory? summitInsightStory(PulseEvent event, {PulseStory? serverStory}) {
  if (!event.isSummit) return null;
  final details = event.details;

  String? words(String key) {
    final value = details[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  List<Map<String, dynamic>> rows(String key) => [
    for (final row in details[key] as List? ?? const [])
      if (row is Map) Map<String, dynamic>.from(row),
  ];

  String? field(Map<String, dynamic> row, String key) {
    final value = row[key];
    return value is String && value.trim().isNotEmpty ? value.trim() : null;
  }

  List<({String name, String? flag})> countries(String key) => [
    for (final row in rows(key))
      if (field(row, 'name') != null)
        (name: field(row, 'name')!, flag: field(row, 'flag')),
  ];

  final venue = words('venue');
  final category = words('category');
  final about = words('about');
  final why = words('why');
  final didYouKnow = words('didYouKnow');
  final tagline = event.tagline?.trim();
  final photo = event.picture;
  final whyPhoto = words('whyImage') ?? photo;

  final highlights = [
    for (final row in rows('highlights'))
      if (field(row, 'value') != null)
        StoryItem(
          icon: field(row, 'icon') ?? '',
          title: field(row, 'value'),
          text: [
            field(row, 'label'),
            field(row, 'sub'),
          ].whereType<String>().join(' · '),
        ),
  ];
  final focus = [
    for (final row in rows('focus'))
      if (field(row, 'label') != null)
        StoryItem(
          icon: field(row, 'icon') ?? '',
          title: field(row, 'label'),
          text: field(row, 'detail') ?? '',
        ),
  ];
  final participants = countries('participants');
  final guests = countries('guests');

  // Moments arrive newest first; the pages read them as a journey, so
  // they are turned around and chunked five to a page — every moment in
  // the record is shown, oldest first, none spread or dropped.
  final moments = [
    for (final row in rows('moments').reversed)
      if (field(row, 'text') != null)
        StoryItem(
          icon: 'done',
          title: field(row, 'date'),
          text: field(row, 'text')!,
        ),
  ];
  List<List<StoryItem>> chunked(List<StoryItem> items, int cap) {
    if (items.isEmpty) return const [];
    final pages = (items.length + cap - 1) ~/ cap;
    final size = (items.length + pages - 1) ~/ pages;
    return [
      for (var start = 0; start < items.length; start += size)
        items.sublist(
          start,
          start + size > items.length ? items.length : start + size,
        ),
    ];
  }

  final momentPages = chunked(moments, 5);

  // The India angle, where the record itself tells one: the moments
  // that name India or PM Modi, in journey order. A summit whose
  // record says nothing of India simply has no such page.
  final indiaMoments = [
    for (final moment in moments)
      if (moment.text.toLowerCase().contains('india') ||
          moment.text.toLowerCase().contains('modi'))
        moment,
  ];

  // Where the highlight figure for guest countries and the guest list
  // disagree, the guests page says so rather than picking one quietly.
  String? guestNote;
  for (final row in rows('highlights')) {
    final label = field(row, 'label')?.toLowerCase() ?? '';
    final value = int.tryParse(field(row, 'value') ?? '');
    if (label.contains('guest') &&
        value != null &&
        guests.isNotEmpty &&
        value != guests.length) {
      final sub = field(row, 'sub');
      guestNote =
          'The highlight says $value guest countries'
          '${sub == null ? '' : ' $sub'}; the guest list itself '
          'names ${guests.length}.';
    }
  }

  // A long room splits into its own participants and guests pages; a
  // short one stays together on a single who-was-there page.
  final splitRoom = participants.length >= 8 && guests.length >= 8;

  // The server's latest developments, where it sent any: a card that
  // names itself developments (the G20 server story's "Latest
  // Developments" impact page, for one) carries news items — a
  // headline, a summary and the sources. Those actual headlines are
  // kept, as insight pages before the closing page, chunked three to
  // a page and capped at three pages; the generic server cards around
  // them are not shown for a summit. Nothing is invented: a server
  // story with no developments card adds no page.
  final developmentItems = <StoryItem>[];
  final developmentSources = <String>[];
  String? developmentKicker;
  String? developmentPhoto;
  final seenDevelopments = <String>{};
  for (final card in serverStory?.cards ?? const <StoryCard>[]) {
    final name = '${card.title ?? ''} ${card.heading ?? ''}'.toLowerCase();
    if (card.variant != 'developments' && !name.contains('development')) {
      continue;
    }
    developmentKicker ??= card.kicker;
    developmentPhoto ??= card.imageUrl;
    for (final source in card.sources) {
      if (!developmentSources.contains(source)) {
        developmentSources.add(source);
      }
    }
    for (final item in card.items) {
      final headline = item.title?.trim();
      final summary = item.text.trim();
      if ((headline == null || headline.isEmpty) && summary.isEmpty) continue;
      final key = '${headline ?? ''}|$summary'.toLowerCase();
      if (!seenDevelopments.add(key)) continue;
      developmentPhoto ??= item.imageUrl;
      developmentItems.add(item);
    }
  }
  final cappedDevelopments = developmentItems.take(9).toList();
  final developmentPages = <List<StoryItem>>[];
  if (cappedDevelopments.isNotEmpty) {
    final pageCount = (cappedDevelopments.length + 2) ~/ 3;
    var start = 0;
    for (var page = 0; page < pageCount; page++) {
      final remaining = cappedDevelopments.length - start;
      final size = (remaining + (pageCount - page) - 1) ~/ (pageCount - page);
      developmentPages.add(cappedDevelopments.sublist(start, start + size));
      start += size;
    }
  }

  final cards = <StoryCard>[
    // The cover: the summit's name as the display word, where and when,
    // and the invitation to swipe — the dashboard stays page one.
    StoryCard(
      template: StoryTemplate.summit,
      variant: 'cover',
      title: event.name,
      kicker: [category, venue].whereType<String>().join(' · '),
      imageUrl: photo,
      paragraphs: [
        if (tagline != null && tagline.isNotEmpty) tagline,
        if (about != null) about,
      ],
    ),
    if (why != null || about != null)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'why',
        title: 'Why it matters',
        kicker: category,
        imageUrl: whyPhoto,
        paragraphs: [
          if (why != null) why,
          if (about != null && about != why) about,
          if (didYouKnow != null) didYouKnow,
        ],
      ),
    if (highlights.isNotEmpty)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'numbers',
        title: 'In numbers',
        kicker: event.name,
        imageUrl: photo,
        paragraphs: [
          if (event.developments > 0)
            '${event.developments} developments tracked for this Pulse.',
        ],
        items: highlights,
      ),
    if (focus.isNotEmpty)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'agenda',
        title: 'On the agenda',
        kicker: venue,
        imageUrl: whyPhoto,
        paragraphs: [if (tagline != null && tagline.isNotEmpty) tagline],
        focus: focus,
      ),
    if (indiaMoments.length >= 3)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'india',
        title: 'The India angle',
        kicker: venue,
        imageUrl: photo,
        paragraphs: [if (tagline != null && tagline.isNotEmpty) tagline],
        items: indiaMoments.take(5).toList(),
      ),
    if (splitRoom) ...[
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'participants',
        title: 'The participants',
        kicker: venue,
        imageUrl: photo,
        paragraphs: [
          '${participants.length} participants listed in the record.',
        ],
        participants: participants,
      ),
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'guests',
        title: 'The guests',
        kicker: venue,
        imageUrl: whyPhoto,
        paragraphs: [
          '${guests.length} guests listed in the record.',
          if (guestNote != null) guestNote,
        ],
        guests: guests,
      ),
    ] else if (participants.isNotEmpty || guests.isNotEmpty)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'who',
        title: 'Who was in the room',
        kicker: venue,
        imageUrl: photo,
        paragraphs: [
          [
            if (participants.isNotEmpty) '${participants.length} participants',
            if (guests.isNotEmpty) '${guests.length} guests listed',
          ].join(' · '),
        ],
        participants: participants,
        guests: guests,
      ),
    for (final (index, chunk) in momentPages.indexed)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'moments',
        title: 'Key moments',
        kicker: momentPages.length == 1
            ? event.name
            : 'Part ${index + 1} of ${momentPages.length} · '
                  '${chunk.first.title ?? ''} – ${chunk.last.title ?? ''}',
        imageUrl: whyPhoto,
        items: chunk,
      ),
    for (final (index, chunk) in developmentPages.indexed)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'developments',
        title: 'Latest developments',
        kicker: developmentPages.length == 1
            ? developmentKicker ?? event.name
            : 'Part ${index + 1} of ${developmentPages.length}'
                  '${developmentKicker == null ? '' : ' · $developmentKicker'}',
        imageUrl: developmentPhoto ?? photo,
        items: chunk,
        sources: developmentSources,
      ),
    StoryCard(
      template: StoryTemplate.summit,
      variant: 'closing',
      title: 'Found this insightful?',
      kicker: event.name,
      imageUrl: photo,
      paragraphs: [
        if (tagline != null && tagline.isNotEmpty) tagline,
        'Spread the word to show your support.',
      ],
      action: 'end',
    ),
  ];
  return PulseStory(
    incidentId: event.incidentId,
    title: event.name,
    cards: cards,
  );
}
