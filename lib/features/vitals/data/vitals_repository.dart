import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_client.dart';

import 'vitals_location.dart';

/// The sky, as far as the weather card draws it.
enum Sky { clear, partly, cloudy, fog, rain, storm, snow }

/// One figure as last read.
class Reading {
  final double value;

  /// Since the day before, in percent; null until that is known.
  final double? change;

  /// The day's course, where the source gives one.
  final List<double> line;
  final DateTime at;

  const Reading(this.value, this.at, {this.change, this.line = const []});

  Map<String, dynamic> toJson() => {
    'v': value,
    'c': change,
    'l': line,
    'at': at.toIso8601String(),
  };

  static Reading? fromJson(Object? json) {
    if (json is! Map) return null;
    final value = json['v'], at = DateTime.tryParse('${json['at']}');
    if (value is! num || at == null) return null;
    return Reading(
      value.toDouble(),
      at,
      change: (json['c'] as num?)?.toDouble(),
      line: [for (final p in json['l'] as List? ?? []) (p as num).toDouble()],
    );
  }
}

/// Everything the Vitals page shows that comes from outside the app.
class Vitals {
  final String? city;
  final PlaceStatus place;
  final double? temperature;
  final Sky? sky;
  final bool night;

  /// US AQI.
  final int? aqi;

  /// By name: see [VitalsRepository]'s sources.
  final Map<String, Reading> readings;

  /// When anything was last read.
  final DateTime? at;

  const Vitals({
    this.city,
    this.place = PlaceStatus.unknown,
    this.temperature,
    this.sky,
    this.night = false,
    this.aqi,
    this.readings = const {},
    this.at,
  });

  Map<String, dynamic> toJson() => {
    'city': city,
    'place': place.name,
    'temp': temperature,
    'sky': sky?.name,
    'night': night,
    'aqi': aqi,
    'readings': {for (final e in readings.entries) e.key: e.value.toJson()},
    'at': at?.toIso8601String(),
  };

  factory Vitals.fromJson(Map<String, dynamic> json) => Vitals(
    city: json['city'] as String?,
    place: PlaceStatus.values.asNameMap()[json['place']] ?? PlaceStatus.unknown,
    temperature: (json['temp'] as num?)?.toDouble(),
    sky: Sky.values.asNameMap()[json['sky']],
    night: json['night'] == true,
    aqi: (json['aqi'] as num?)?.toInt(),
    readings: {
      for (final e in (json['readings'] as Map? ?? {}).entries)
        '${e.key}': ?Reading.fromJson(e.value),
    },
    at: DateTime.tryParse('${json['at']}'),
  );
}

/// Reads the Vitals, keeps the answer on the device, and asks again once it is
/// an hour old. Nothing here is written or guessed by AI: each figure is the
/// source's own, or plain arithmetic on it.
///
/// Weather (MET Norway, CC BY 4.0) and air quality (Open-Meteo, free for
/// non-commercial use) are read for where the phone is. The rates are the same
/// for everyone and come from the server, which collects them hourly
/// (`/api/Vitals/rates`). Where the server has none, they are read here:
/// open.er-api.com, Coinbase and Yahoo Finance's unofficial chart feed, and the
/// Indian retail rates of gold and silver (groww.in) and petrol
/// (mypetrolprice.com), which the server's daily jobs read too.
class VitalsRepository {
  static const refreshEvery = Duration(hours: 1);

  /// A figure that could not be read again is shown no longer than this.
  static const keepFor = Duration(hours: 24);

  static const _cacheKey = 'vitals_cache';
  static const _daysKey = 'vitals_days';
  static const _askedKey = 'vitals_location_asked';
  static const _agent = 'Civix/1.0 (in.civix.app)';

  /// Tests replace these.
  static http.Client client = http.Client();
  static Future<VitalsPlace> Function({required bool ask}) locate =
      VitalsPlace.read;
  static DateTime Function() now = DateTime.now;
  static Future<dynamic> Function() server = () => const ApiClient()
      .getPublic('/api/Vitals/rates')
      .timeout(const Duration(seconds: 10));

  /// What was read last, however old.
  static Future<Vitals?> cached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final text = prefs.getString(_cacheKey);
      if (text == null) return null;
      return Vitals.fromJson(jsonDecode(text) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static bool isFresh(Vitals? vitals) {
    final at = vitals?.at;
    return at != null && now().difference(at) < refreshEvery;
  }

  /// Reads everything again. With [askLocation] the permission prompt may
  /// show; on its own it shows only the first time.
  static Future<Vitals> refresh({bool askLocation = false}) async {
    final old = await cached() ?? const Vitals();
    SharedPreferences? prefs;
    var ask = askLocation;
    try {
      prefs = await SharedPreferences.getInstance();
      ask = ask || !(prefs.getBool(_askedKey) ?? false);
      await prefs.setBool(_askedKey, true);
    } catch (_) {}
    final place = await locate(ask: ask);
    final at = now();

    final latitude = place.latitude, longitude = place.longitude;
    final here = latitude != null && longitude != null;
    final weatherRead = here
        ? _weather(latitude, longitude)
        : Future<({double temperature, Sky sky, bool night})?>.value();
    final airRead = here ? _air(latitude, longitude) : Future<int?>.value();
    final served = await _try(
      () async => ratesFrom(await server(), place.city, place.state, at),
    );
    final reads = served ?? await _direct(place.city, place.state);

    final weather = await weatherRead;
    final air = await airRead;
    final readings = <String, Reading>{};
    var any = weather != null || air != null || reads.isNotEmpty;
    for (final name in {...old.readings.keys, ...reads.keys}) {
      final reading = reads[name] ?? old.readings[name];
      if (reading != null && at.difference(reading.at) < keepFor) {
        readings[name] = reading;
      }
    }
    await _addChanges(prefs, readings, at);

    // Weather read elsewhere, or long ago, is not this place's weather.
    final recent = old.at != null && at.difference(old.at!) < keepFor;
    final keep = here && recent;
    final vitals = Vitals(
      city: place.city ?? (keep ? old.city : null),
      place: place.status,
      temperature: weather?.temperature ?? (keep ? old.temperature : null),
      sky: weather?.sky ?? (keep ? old.sky : null),
      night: weather?.night ?? (keep && old.night),
      aqi: air ?? (keep ? old.aqi : null),
      readings: readings,
      at: any ? at : old.at,
    );
    try {
      await prefs?.setString(_cacheKey, jsonEncode(vitals.toJson()));
    } catch (_) {}
    return vitals;
  }

  /// Sets each daily-less figure against the last one read the day before.
  static Future<void> _addChanges(
    SharedPreferences? prefs,
    Map<String, Reading> readings,
    DateTime at,
  ) async {
    if (prefs == null) return;
    const names = ['usdInr'];
    try {
      final days =
          jsonDecode(prefs.getString(_daysKey) ?? '{}') as Map<String, dynamic>;
      String day(DateTime d) => d.toIso8601String().substring(0, 10);
      final today = day(at);
      final before = days[day(at.subtract(const Duration(days: 1)))] as Map?;
      for (final name in names) {
        final reading = readings[name];
        final was = before?[name];
        if (reading == null || reading.change != null) continue;
        if (was is! num || was == 0) continue;
        readings[name] = Reading(
          reading.value,
          reading.at,
          change: (reading.value - was) / was * 100,
        );
      }
      days[today] = {
        ...?days[today] as Map?,
        for (final name in names)
          if (readings[name] case final reading?) name: reading.value,
      };
      final kept = (days.keys.toList()..sort()).reversed.take(3);
      await prefs.setString(
        _daysKey,
        jsonEncode({for (final k in kept) k: days[k]}),
      );
    } catch (_) {}
  }

  static Future<dynamic> _get(String url) async {
    final response = await client
        .get(Uri.parse(url), headers: const {'User-Agent': _agent})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw http.ClientException('${response.statusCode}', Uri.parse(url));
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  /// [read], or null when the source cannot be had or answers oddly.
  static Future<T?> _try<T>(Future<T?> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  static Future<({double temperature, Sky sky, bool night})?> _weather(
    double latitude,
    double longitude,
  ) => _try(() async {
    final body = await _get(
      'https://api.met.no/weatherapi/locationforecast/2.0/compact'
      '?lat=$latitude&lon=$longitude',
    );
    final data = body['properties']['timeseries'][0]['data'];
    final code =
        '${(data['next_1_hours'] ?? data['next_6_hours'])['summary']['symbol_code']}';
    final hour = now().hour;
    return (
      temperature: (data['instant']['details']['air_temperature'] as num)
          .toDouble(),
      sky: skyOf(code),
      night:
          code.endsWith('_night') ||
          (!code.endsWith('_day') && (hour < 6 || hour >= 19)),
    );
  });

  /// MET Norway's symbol names, such as `lightrainshowers_day`.
  static Sky skyOf(String code) {
    final name = code.split('_').first;
    if (name.contains('thunder')) return Sky.storm;
    if (name.contains('snow') || name.contains('sleet')) return Sky.snow;
    if (name.contains('rain')) return Sky.rain;
    if (name == 'fog') return Sky.fog;
    if (name == 'cloudy') return Sky.cloudy;
    if (name == 'partlycloudy' || name == 'fair') return Sky.partly;
    return Sky.clear;
  }

  static Future<int?> _air(double latitude, double longitude) => _try(() async {
    final body = await _get(
      'https://air-quality-api.open-meteo.com/v1/air-quality'
      '?latitude=$latitude&longitude=$longitude&current=us_aqi',
    );
    return (body['current']['us_aqi'] as num?)?.round();
  });

  static Future<Reading?> _chart(String symbol) => _try(() async {
    final body = await _get(
      'https://query1.finance.yahoo.com/v8/finance/chart/$symbol'
      '?range=1d&interval=15m',
    );
    final result = body['chart']['result'][0];
    final value = (result['meta']['regularMarketPrice'] as num).toDouble();
    final was = (result['meta']['chartPreviousClose'] as num?)?.toDouble();
    final closes = result['indicators']['quote'][0]['close'] as List?;
    return Reading(
      value,
      now(),
      change: was == null || was == 0 ? null : (value - was) / was * 100,
      line: [
        for (final close in closes ?? const [])
          if (close is num) close.toDouble(),
      ],
    );
  });

  /// The server's rates for where the phone is, or null where it has none.
  static Map<String, Reading>? ratesFrom(
    Object? body,
    String? city,
    String? state,
    DateTime at,
  ) {
    if (body is! Map) return null;
    final out = <String, Reading>{
      for (final e in (body['Readings'] as Map? ?? {}).entries)
        '${e.key}': ?Reading.fromJson(e.value),
    };

    /// The entry for the reader's city, else one of their state, else
    /// [otherwise]'s.
    Map? cityOf(Object? group, String? otherwise) {
      final list = (group is Map ? group['cities'] as List? : null) ?? const [];
      Map? named(String? name) =>
          list.whereType<Map>().where((c) => c['city'] == name).firstOrNull;
      return named(city) ??
          list.whereType<Map>().where((c) => c['state'] == state).firstOrNull ??
          named(_stateCity[state]) ??
          named(otherwise);
    }

    DateTime read(Object? group) =>
        DateTime.tryParse('${(group as Map?)?['at']}') ?? at;
    final gold = cityOf(body['Gold'], 'Delhi');
    if (gold != null) {
      for (final (name, price, change) in const [
        ('gold24', 'per10g24', 'change24'),
        ('gold22', 'per10g22', 'change22'),
      ]) {
        if (gold[price] case final num value) {
          out[name] = Reading(
            value.toDouble(),
            read(body['Gold']),
            change: (gold[change] as num?)?.toDouble(),
          );
        }
      }
    }
    if (Reading.fromJson(body['Silver']) case final silver?) {
      out['silver'] = silver;
    }
    if (cityOf(body['Fuel'], 'Delhi')?['petrol'] case final num petrol) {
      out['petrol'] = Reading(petrol.toDouble(), read(body['Fuel']));
    }
    return out.isEmpty ? null : out;
  }

  /// Where the server's city lists have one city for a state.
  static const _stateCity = {
    'Karnataka': 'Bengaluru',
    'Gujarat': 'Ahmedabad',
    'Rajasthan': 'Jaipur',
    'Maharashtra': 'Mumbai',
    'Tamil Nadu': 'Chennai',
    'West Bengal': 'Kolkata',
    'Telangana': 'Hyderabad',
    'Kerala': 'Kochi',
  };

  /// The rates read from their sources by this phone.
  static Future<Map<String, Reading>> _direct(
    String? city,
    String? state,
  ) async {
    final reads = <String, Future<Reading?>>{
      'sensex': _chart('%5EBSESN'),
      'nifty': _chart('%5ENSEI'),
      'crude': _chart('BZ=F'),
      'usdInr': _dollar(),
      'bitcoin': _bitcoin(),
      'petrol': _petrol(city, state),
    };
    final goldRead = _gold(city, state), silverRead = _silver();
    final out = <String, Reading>{};
    for (final e in reads.entries) {
      if (await e.value case final reading?) out[e.key] = reading;
    }
    final gold = await goldRead;
    if (gold.$1 != null) out['gold24'] = gold.$1!;
    if (gold.$2 != null) out['gold22'] = gold.$2!;
    if (await silverRead case final silver?) out['silver'] = silver;
    return out;
  }

  /// The cities groww.in has a gold page for, by their page's name.
  static const _goldPages = {
    'Delhi': 'delhi',
    'Mumbai': 'mumbai',
    'Chennai': 'chennai',
    'Kolkata': 'kolkata',
    'Bengaluru': 'bangalore',
    'Hyderabad': 'hyderabad',
    'Ahmedabad': 'ahmedabad',
    'Pune': 'pune',
    'Jaipur': 'jaipur',
    'Kochi': 'kochi',
  };

  /// The "price, move, move%" that follows [heading] in a page's [words].
  static Reading? _rateAfter(String heading, String words, [double times = 1]) {
    final match = RegExp(
      '$heading .{0,40}?₹ ?([\\d,]+(?:\\.\\d+)?) [+\\-]?[\\d,.]+ '
      r'\( ?([+\-]?[\d.]+)% ?\)',
    ).firstMatch(words);
    if (match == null) return null;
    final price = double.tryParse(match.group(1)!.replaceAll(',', ''));
    if (price == null || price <= 0) return null;
    return Reading(
      price * times,
      now(),
      change: double.tryParse(match.group(2)!),
    );
  }

  /// 24K and 22K gold per 10 g in the reader's city, else their state's, else
  /// Delhi.
  static Future<(Reading?, Reading?)> _gold(String? city, String? state) async {
    final page =
        _goldPages[city] ??
        _goldPages[_stateCity[state]] ??
        _goldPages['Delhi'];
    final words = await _try(
      () async => _words(
        await _page('https://groww.in/gold-rates/gold-rate-today-in-$page'),
      ),
    );
    if (words == null) return (null, null);
    return (
      _rateAfter('24K Gold / 10gm', words),
      _rateAfter('22K Gold / 10gm', words),
    );
  }

  /// Silver per kilogram in India.
  static Future<Reading?> _silver() => _try(() async {
    final words = _words(await _page('https://groww.in/silver-rates'));
    return _rateAfter('Silver / 10gm', words, 100);
  });

  /// A web page's words, tags and scripts left out.
  static String _words(String html) => html
      .replaceAll(RegExp(r'<(script|style).*?</\1>', dotAll: true), ' ')
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

  static Future<String> _page(String url) async {
    final response = await client
        .get(Uri.parse(url), headers: const {'User-Agent': _agent})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw http.ClientException('${response.statusCode}', Uri.parse(url));
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  /// The price of a litre in [city], from the page for [state]; the state's
  /// main city where the page does not list the reader's own.
  static Future<Reading?> _petrol(String? city, String? state) =>
      _try(() async {
        if (state == null) return null;
        const site = 'https://www.mypetrolprice.com';
        final name = RegExp.escape(state.replaceAll(' ', '_'));
        final link = RegExp(
          '$site/0/\\d+/Petrol-Prices-in-$name(?=["\'])',
        ).firstMatch(await _page('$site/'))?.group(0);
        if (link == null) return null;
        final words = _words(await _page(link));
        for (final place in [city, _stateCity[state]]) {
          if (place == null) continue;
          final match = RegExp(
            '${RegExp.escape(place)} ₹ ?([\\d.]+)',
          ).firstMatch(words);
          final price = double.tryParse(match?.group(1) ?? '');
          // Anything outside this is some other number on the page.
          if (price != null && price > 50 && price < 200) {
            return Reading(price, now());
          }
        }
        return null;
      });

  static Future<Reading?> _dollar() => _try(() async {
    final body = await _get('https://open.er-api.com/v6/latest/USD');
    return Reading((body['rates']['INR'] as num).toDouble(), now());
  });

  static Future<Reading?> _bitcoin() => _try(() async {
    final body = await _get('https://api.coinbase.com/v2/prices/BTC-USD/spot');
    return Reading(double.parse('${body['data']['amount']}'), now());
  });
}
