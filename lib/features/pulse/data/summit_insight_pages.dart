import 'pulse_event.dart';
import 'pulse_story.dart';

/// The insight pages after a summit's dashboard, made from the summit's
/// own record when the server has no story cards for it.
///
/// Every Summit-type Pulse (G20, BRICS and every future summit) gets the
/// same sequence — cover, why it matters, in numbers, on the agenda, who
/// was in the room, key moments and a closing share page — with a page
/// left out where the record has nothing for it. Nothing here is worded
/// for one summit: a new summit needs only its data. The dashboard first
/// page is untouched; these pages follow it in the reader. Where the
/// server does send story cards, the reader uses those instead.
PulseStory? summitInsightStory(PulseEvent event) {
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

  // Moments arrive newest first; the page reads them as a journey, so
  // they are turned around and, where there are many, spread across the
  // whole run rather than stopping before the summit itself.
  final moments = [
    for (final row in rows('moments').reversed)
      if (field(row, 'text') != null)
        StoryItem(
          icon: 'done',
          title: field(row, 'date'),
          text: field(row, 'text')!,
        ),
  ];
  List<StoryItem> spread(List<StoryItem> items, int cap) {
    if (items.length <= cap) return items;
    return [
      for (var i = 0; i < cap; i++)
        items[(i * (items.length - 1) / (cap - 1)).round()],
    ];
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
    if (participants.isNotEmpty || guests.isNotEmpty)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'who',
        title: 'Who was in the room',
        kicker: venue,
        imageUrl: photo,
        paragraphs: [
          [
            if (participants.isNotEmpty)
              '${participants.length} participants',
            if (guests.isNotEmpty) '${guests.length} guests listed',
          ].join(' · '),
        ],
        participants: participants,
        guests: guests,
      ),
    if (moments.isNotEmpty)
      StoryCard(
        template: StoryTemplate.summit,
        variant: 'moments',
        title: 'Key moments',
        kicker: event.name,
        imageUrl: whyPhoto,
        items: spread(moments, 6),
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
