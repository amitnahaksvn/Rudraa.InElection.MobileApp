import '../../../core/network/api_client.dart';

/// A film on the Watch Next tab, as the server keeps it (gathered from TMDB by
/// Civix.LiveStream, posters copied to our own Supabase bucket).
class WatchFilm {
  final int id;
  final String title;

  /// The release day, `yyyy-MM-dd`.
  final String date;
  final String? provider;
  final String? poster;
  final String? backdrop;

  const WatchFilm({
    required this.id,
    required this.title,
    required this.date,
    this.provider,
    this.poster,
    this.backdrop,
  });

  static WatchFilm? parse(Object? json) {
    if (json is! Map) return null;
    final id = json['id'], title = json['title'], date = json['date'];
    if (id is! num || title is! String || date is! String) return null;
    String? text(String key) {
      final value = json[key];
      return value is String && value.isNotEmpty ? value : null;
    }

    return WatchFilm(
      id: id.toInt(),
      title: title,
      date: date,
      provider: text('provider'),
      poster: text('poster'),
      backdrop: text('backdrop'),
    );
  }

  /// "Dec 20": the release day without its year.
  String get day {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
    ];
    final parts = date.split('-');
    final month = parts.length == 3 ? int.tryParse(parts[1]) : null;
    final day = parts.length == 3 ? int.tryParse(parts[2]) : null;
    if (month == null || day == null || month < 1 || month > 12) return date;
    return '${months[month - 1]} $day';
  }

  /// The wider picture where there is one, else the poster.
  String? get wide => backdrop ?? poster;
}

class WatchNextData {
  final List<WatchFilm> theatres, ott, soon;
  const WatchNextData({
    this.theatres = const [],
    this.ott = const [],
    this.soon = const [],
  });

  bool get isEmpty => theatres.isEmpty && ott.isEmpty && soon.isEmpty;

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
      soon: shelf('soon'),
    );
  }
}

class WatchNextRepository {
  /// What the server has, or null where it has nothing yet or cannot be
  /// reached: the tab then keeps its sample page.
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
