import '../../../core/network/api_client.dart';

/// A film or a web series on the Watch Next tab, as the server keeps it
/// (gathered from TMDB by Civix.LiveStream, posters copied to our own Supabase
/// bucket), with what its details sheet shows.
class WatchFilm {
  /// A rating from fewer votes than this is not shown: one or two votes say
  /// little (the server does not pick such a title either).
  static const minVotes = 5;

  final int id;
  final String title;

  /// The release day, `yyyy-MM-dd`; for a series, the day of its newest
  /// episode (or of its next, where none is out this week); on the trending
  /// and gems shelves, a series' first episode.
  final String date;
  final String? provider;
  final String? poster;
  final String? backdrop;

  /// `movie` or `tv`.
  final String kind;

  /// A series' newest (or next) episode: its season and its number in that
  /// season.
  final int? season, episode;

  /// TMDB's rating out of 10, and how many voted for it.
  final double? rating;
  final int votes;

  final List<String> genres;

  /// The languages spoken in it, by name, its own first.
  final List<String> languages;

  /// Its own language, as TMDB codes it: `te`.
  final String? language;

  /// The story, its tagline, its Indian certificate (U, U/A 13+, A) and its
  /// trailer's YouTube key (only ever a real key: see [parse]).
  final String? overview, tagline, certificate, trailer;

  /// A film's length, or a series' episode's, in minutes.
  final int? runtime;

  /// A series' seasons and episodes so far.
  final int? seasonCount, episodeCount;

  final List<String> cast, directors, creators;

  const WatchFilm({
    required this.id,
    required this.title,
    required this.date,
    this.provider,
    this.poster,
    this.backdrop,
    this.kind = 'movie',
    this.season,
    this.episode,
    this.rating,
    this.votes = 0,
    this.genres = const [],
    this.languages = const [],
    this.language,
    this.overview,
    this.tagline,
    this.certificate,
    this.trailer,
    this.runtime,
    this.seasonCount,
    this.episodeCount,
    this.cast = const [],
    this.directors = const [],
    this.creators = const [],
  });

  /// A YouTube video's key: eleven letters, digits, `-` or `_`.
  static final _youtubeKey = RegExp(r'^[A-Za-z0-9_-]{11}$');

  /// The film [json] describes, or null where it lacks an id, title or date.
  /// A trailer key that is not a YouTube key is dropped, as the key goes into
  /// the page that plays the trailer.
  static WatchFilm? parse(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], title = json['title'], date = json['date'];
    if (id is! num || title is! String || date is! String) return null;
    String? text(String key) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty ? value.trim() : null;
    }

    int? number(String key) {
      final value = json[key];
      return value is num ? value.toInt() : null;
    }

    List<String> names(String key) {
      final value = json[key];
      return [
        if (value is List)
          for (final name in value)
            if (name is String && name.trim().isNotEmpty) name.trim(),
      ];
    }

    final rating = json['rating'];
    return WatchFilm(
      id: id.toInt(),
      title: title,
      date: date,
      provider: text('provider'),
      poster: text('poster'),
      backdrop: text('backdrop'),
      kind: text('kind') ?? 'movie',
      season: number('season'),
      episode: number('episode'),
      rating: rating is num ? rating.toDouble() : null,
      votes: number('votes') ?? 0,
      genres: names('genres'),
      languages: names('languages'),
      language: text('language'),
      overview: text('overview'),
      tagline: text('tagline'),
      certificate: text('certificate'),
      trailer: switch (text('trailer')) {
        final key? when _youtubeKey.hasMatch(key) => key,
        _ => null,
      },
      runtime: number('runtime'),
      seasonCount: number('seasonCount'),
      episodeCount: number('episodeCount'),
      cast: names('cast'),
      directors: names('directors'),
      creators: names('creators'),
    );
  }

  /// The film as the server sends it, which [parse] reads back: how a film is
  /// kept on the watchlist, details and all.
  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'date': date,
    'kind': kind,
    'provider': ?provider,
    'poster': ?poster,
    'backdrop': ?backdrop,
    'season': ?season,
    'episode': ?episode,
    'rating': ?rating,
    'votes': votes,
    if (genres.isNotEmpty) 'genres': genres,
    if (languages.isNotEmpty) 'languages': languages,
    'language': ?language,
    'overview': ?overview,
    'tagline': ?tagline,
    'certificate': ?certificate,
    'trailer': ?trailer,
    'runtime': ?runtime,
    'seasonCount': ?seasonCount,
    'episodeCount': ?episodeCount,
    if (cast.isNotEmpty) 'cast': cast,
    if (directors.isNotEmpty) 'directors': directors,
    if (creators.isNotEmpty) 'creators': creators,
  };

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
  ];

  DateTime? get _day {
    final parts = date.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    return DateTime(year, month, day);
  }

  /// "Dec 20": the release day without its year.
  String get day {
    final d = _day;
    return d == null ? date : '${_months[d.month - 1]} ${d.day}';
  }

  /// "Fri, Dec 18": the day of the week too, for what is due this week.
  String get weekday {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final d = _day;
    return d == null ? date : '${days[d.weekday - 1]}, $day';
  }

  /// "Fri, Dec 18, 2026".
  String get fullDay {
    final d = _day;
    return d == null ? date : '$weekday, ${d.year}';
  }

  String get year => date.length >= 4 ? date.substring(0, 4) : date;

  bool get isSeries => kind == 'tv';

  /// Not out yet on [now]'s day.
  bool comingAfter(DateTime now) {
    final today =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    return date.compareTo(today) > 0;
  }

  /// "S2 E5": a series' newest (or next) episode; null for a film.
  String? get episodeLabel =>
      season != null && episode != null ? 'S$season E$episode' : null;

  /// The rating, where enough voted for it to mean something.
  double? get shownRating =>
      rating != null && rating! > 0 && votes >= minVotes ? rating : null;

  /// "2h 57m", "45m": a film's length, a series' episode's.
  String? get length {
    final minutes = runtime;
    if (minutes == null || minutes <= 0) return null;
    final hours = minutes ~/ 60, rest = minutes % 60;
    if (hours == 0) return '${rest}m';
    return rest == 0 ? '${hours}h' : '${hours}h ${rest}m';
  }

  /// Its languages by name; its own language's name where TMDB lists none.
  List<String> get languageNames {
    if (languages.isNotEmpty) return languages;
    return [?_languageNames[language]];
  }

  /// Its page on TMDB, which also lists where it streams (JustWatch's data).
  String get tmdbUrl =>
      'https://www.themoviedb.org/${isSeries ? 'tv' : 'movie'}/$id';

  /// The wider picture where there is one, else the poster.
  String? get wide => backdrop ?? poster;

  /// The poster where there is one, else the wider picture.
  String? get tall => poster ?? backdrop;
}

/// The languages the tab carries (English and India's), by TMDB's code, with
/// their English names: used only where the server has no names for a
/// title's languages.
const _languageNames = {
  'en': 'English', 'hi': 'Hindi', 'ta': 'Tamil', 'te': 'Telugu',
  'ml': 'Malayalam', 'kn': 'Kannada', 'bn': 'Bengali', 'mr': 'Marathi',
  'pa': 'Punjabi', 'gu': 'Gujarati', 'or': 'Odia', 'as': 'Assamese',
  'ur': 'Urdu', 'sa': 'Sanskrit', 'ks': 'Kashmiri', 'sd': 'Sindhi',
  'ne': 'Nepali', //
};

class WatchNextData {
  final List<WatchFilm> theatres, ott, episodes, soon, trending, gems, picks;
  const WatchNextData({
    this.theatres = const [],
    this.ott = const [],
    this.episodes = const [],
    this.soon = const [],
    this.trending = const [],
    this.gems = const [],
    this.picks = const [],
  });

  bool get isEmpty => [
    theatres,
    ott,
    episodes,
    soon,
    trending,
    gems,
    picks,
  ].every((shelf) => shelf.isEmpty);

  static WatchNextData parse(Object? json) {
    List<WatchFilm> shelf(String name) {
      final list = json is Map ? json[name] : null;
      return [
        if (list is List)
          for (final item in list) ?WatchFilm.parse(item),
      ];
    }

    return WatchNextData(
      theatres: shelf('theatres'),
      ott: shelf('ott'),
      episodes: shelf('episodes'),
      soon: shelf('soon'),
      trending: shelf('trending'),
      gems: shelf('gems'),
      picks: shelf('picks'),
    );
  }
}

class WatchNextRepository {
  /// What the server has, or null where it has nothing yet or cannot be
  /// reached: the tab then says it has no films.
  static Future<WatchNextData?> Function() load = () async {
    try {
      final data = WatchNextData.parse(
        await const ApiClient().getPublic(
          '/api/WatchNext',
          cacheFor: const Duration(minutes: 10),
        ),
      );
      return data.isEmpty ? null : data;
    } catch (_) {
      return null;
    }
  };
}
