import '../../data/pulse_event.dart';

/// What a summit's five pages say, in the shape summits_template.dart reads.
///
/// All of it is the record's: what is written for a page (`Details.story.india`,
/// say), and for anything not written there, what its other fields have. A new
/// summit needs no app change. The facts are real: check any new one against
/// its source.
Map<String, dynamic> summitStory(PulseEvent event) {
  final pages = _fromRecord(event);
  if (event.details['story'] case final Map<String, dynamic> own) {
    for (final MapEntry(key: name, value: page) in own.entries) {
      if (page is Map) pages[name] = {...?(pages[name] as Map?), ...page};
    }
  }
  return pages;
}

/// The same pages from the fields every record has.
Map<String, dynamic> _fromRecord(PulseEvent event) {
  final d = event.details;
  List<Map<String, dynamic>> list(String key) => [
    if (d[key] case final List<dynamic> raw)
      for (final e in raw)
        if (e is Map) Map<String, dynamic>.from(e),
  ];
  final name = event.title.replaceFirst(RegExp(r'\s+Summit$'), '');
  final focus = list('focus');
  final outcomes = [
    if (d['outcomes'] case final List<dynamic> raw)
      for (final o in raw) '$o',
  ];
  final why = d['why'] ?? d['about'];
  return {
    'cover': {
      'stats': list('highlights'),
      if (why != null)
        'about': {
          'title': 'Why It Matters',
          'text': why,
          'more': why,
          'image': d['whyImage'],
        },
    },
    'india': {
      'title': 'India at $name',
      if (focus.isNotEmpty)
        'priorities': {'title': 'Key Priorities', 'items': focus},
    },
    'inside': {
      'title': 'Inside the Summit',
      'image': event.imageUrl ?? event.picture,
      'focus': focus,
      if (list('agenda').isNotEmpty)
        'agenda': {
          'title': 'Summit Agenda',
          'text': 'Key meetings and discussions.',
          'items': list('agenda'),
        },
    },
    'changed': {
      'title': 'What Changed',
      'text': outcomes.isEmpty
          ? 'Outcomes will appear here once they are announced.'
          : 'Key outcomes and agreements from the ${event.name}.',
      'items': [
        for (final o in outcomes)
          {'icon': 'institution', 'title': 'Outcome', 'text': o},
      ],
    },
    'timeline': {
      'title': 'Key Moments',
      'text': 'Key developments and updates around the ${event.name}.',
      'coverage': 'Latest Coverage',
      'items': list('moments'),
    },
  };
}
