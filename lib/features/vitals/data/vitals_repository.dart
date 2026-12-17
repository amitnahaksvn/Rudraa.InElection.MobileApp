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

  /// Today's chance of rain in per cent, the day's highest UV index, and now's
  /// humidity (per cent) and wind (km/h).
  final int? rain;
  final double? uv;
  final int? humidity;
  final double? wind;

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
    this.rain,
    this.uv,
    this.humidity,
    this.wind,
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
    'rain': rain,
    'uv': uv,
    'humidity': humidity,
    'wind': wind,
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
    rain: (json['rain'] as num?)?.toInt(),
    uv: (json['uv'] as num?)?.toDouble(),
    humidity: (json['humidity'] as num?)?.toInt(),
    wind: (json['wind'] as num?)?.toDouble(),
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
/// and diesel, which the server's daily jobs read too.
class VitalsRepository {
  static const refreshEvery = Duration(hours: 1);

  /// How long a reading that is missing the fuel prices stands: it is read
  /// again soon, rather than showing a dash for the rest of the hour.
  static const incompleteFor = Duration(minutes: 5);

  /// A figure that could not be read again is shown no longer than this.
  static const keepFor = Duration(hours: 24);

  static const _cacheKey = 'vitals_cache';
  static const _daysKey = 'vitals_days';
  static const _agent = 'Civix/1.0 (in.civix.app)';

  /// Tests replace these.
  static http.Client client = http.Client();
  static Future<VitalsPlace> Function({required bool ask}) locate =
      ({required ask}) => VitalsPlace.read(ask: ask, name: false);
  static Future<(String?, String?)> Function(double, double) nameOf =
      VitalsPlace.nameOf;
  static DateTime Function() now = DateTime.now;
  static Future<dynamic> Function() server = () => const ApiClient()
      .getPublic('/api/Vitals/rates')
      .timeout(const Duration(seconds: 6));

  /// Everything for a place in one call: the weather, air and fuel the server
  /// keeps in its database for the reader's place, and the shared rates. The
  /// server refreshes them every 30 minutes, so this never waits on a source.
  static Future<dynamic> Function(double latitude, double longitude)
  overviewServer = (latitude, longitude) => const ApiClient()
      .getPublic('/api/Vitals/overview?lat=$latitude&lon=$longitude')
      .timeout(const Duration(seconds: 8));

  /// The server's petrol and diesel by state, read daily into its database.
  static Future<dynamic> Function() fuelServer = () => const ApiClient()
      .getPublic('/api/Vitals/fuel')
      .timeout(const Duration(seconds: 6));

  /// Drops what was read for a place the reader has since changed.
  static Future<void> forget() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_cacheKey);
    } catch (_) {}
  }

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
    if (at == null) return false;
    final age = now().difference(at);
    // A reading missing what the page now shows (fuel, rain, humidity) is
    // read again soon, whatever version of the app saved it.
    final whole =
        vitals!.readings.containsKey('petrol') &&
        vitals.readings.containsKey('diesel') &&
        vitals.rain != null &&
        vitals.humidity != null;
    return age < (whole ? refreshEvery : incompleteFor);
  }

  /// Reads everything in the background for a reader who has already shared
  /// their location, so the Vitals tab is already filled in when it is opened.
  /// Never asks for the permission: it does nothing for a reader who has not.
  static Future<void> prewarm() async {
    try {
      final last = await cached();
      if (last?.place != PlaceStatus.found || isFresh(last)) return;
      await refresh();
    } catch (_) {}
  }

  /// Reads everything again. With [askLocation] the permission prompt may
  /// show; on its own it never does.
  ///
  /// [onUpdate] is called as each part arrives - the place first, then the
  /// weather, the air and the rates as each is read - so the page can fill in
  /// as it goes instead of waiting for the slowest source. Without a place,
  /// [ratesWithoutPlace] false returns as soon as that is known.
  static Future<Vitals> refresh({
    bool askLocation = false,
    bool ratesWithoutPlace = true,
    void Function(Vitals vitals)? onUpdate,
  }) async {
    final old = await cached() ?? const Vitals();
    SharedPreferences? prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    // The phone's permission prompt is shown only when the reader taps to
    // share: opening the page asked at once, and the page waited behind the
    // prompt for as long as the reader took to answer it.
    final place = await locate(ask: askLocation);
    final at = now();

    final latitude = place.latitude, longitude = place.longitude;
    final here = latitude != null && longitude != null;
    // Weather read elsewhere, or long ago, is not this place's weather.
    final recent = old.at != null && at.difference(old.at!) < keepFor;
    final keep = here && recent;
    var city = place.city, state = place.state;

    ({double temperature, Sky sky, bool night})? weather;
    int? air;
    ({int? rain, double? uv, int? humidity, double? wind})? sky2;
    var reads = <String, Reading>{};

    Map<String, Reading> merged() {
      final readings = <String, Reading>{};
      for (final name in {...old.readings.keys, ...reads.keys}) {
        final reading = reads[name] ?? old.readings[name];
        if (reading != null && at.difference(reading.at) < keepFor) {
          readings[name] = reading;
        }
      }
      return readings;
    }

    Vitals assemble(Map<String, Reading> readings) => Vitals(
      city: city ?? (keep ? old.city : null),
      place: place.status,
      temperature: weather?.temperature ?? (keep ? old.temperature : null),
      sky: weather?.sky ?? (keep ? old.sky : null),
      night: weather?.night ?? (keep && old.night),
      aqi: air ?? (keep ? old.aqi : null),
      rain: sky2?.rain ?? (keep ? old.rain : null),
      uv: sky2?.uv ?? (keep ? old.uv : null),
      humidity: sky2?.humidity ?? (keep ? old.humidity : null),
      wind: sky2?.wind ?? (keep ? old.wind : null),
      readings: readings,
      at: (weather != null || air != null || sky2 != null || reads.isNotEmpty)
          ? at
          : old.at,
    );

    void publish() => onUpdate?.call(assemble(merged()));
    // The place is known now: the page can say so before anything is fetched.
    publish();
    // A page that has nothing to show without a place need not read the rates.
    if (!here && !ratesWithoutPlace) return assemble(merged());

    // The server has it all, from its database: one call. Only where it cannot
    // answer (or has no weather yet) is each source read from here, below.
    var fromServer = false;
    if (here) {
      final body = await _try(
        () async => await overviewServer(latitude, longitude),
      );
      final w = body is Map ? body['weather'] : null;
      final temp = w is Map ? (w['temp'] as num?)?.toDouble() : null;
      if (body is Map && w is Map && temp != null) {
        fromServer = true;
        final where = body['place'];
        if (where is Map) {
          city = (where['city'] as String?) ?? city;
          state = (where['state'] as String?) ?? state;
        }
        weather = (
          temperature: temp,
          sky: Sky.values.asNameMap()['${w['sky']}'] ?? Sky.clear,
          night: w['night'] == true,
        );
        air = (w['aqi'] as num?)?.round();
        sky2 = (
          rain: (w['rain'] as num?)?.round(),
          uv: (w['uv'] as num?)?.toDouble(),
          humidity: (w['humidity'] as num?)?.round(),
          wind: (w['wind'] as num?)?.toDouble(),
        );
        final fuel = fuelFrom(body['fuel'], city, state, at);
        final served = await _try(
          () async => ratesFrom(body['rates'], city, state, at),
        );
        reads = {...?served, ...?fuel};
        publish();
        // Rates the server has not gathered yet are read from here.
        if (served == null) {
          final rest = await _direct(
            city,
            state,
            found: (name, reading) {
              reads = {...reads, name: reading};
              publish();
            },
            fuelKnown: fuel != null,
            have: {...?fuel?.keys},
          );
          reads = {...rest, ...reads};
        } else {
          // The cylinder and CNG are the state's, which the server's rates are
          // not: where its fuel list has none, they are read from here.
          final gas = await _gas(
            city,
            state,
            have: {...reads.keys},
            found: (name, reading) {
              reads = {...reads, name: reading};
              publish();
            },
          );
          reads = {...gas, ...reads};
        }
      }
    }

    // The place's name can take a moment: the weather does not wait for it.
    final named = !fromServer && here && city == null
        ? nameOf(latitude, longitude).then((name) {
            city = name.$1 ?? city;
            state = name.$2 ?? state;
            publish();
          })
        : Future<void>.value();
    final weatherRead = here && !fromServer
        ? _weather(latitude, longitude).then((w) {
            weather = w;
            publish();
          })
        : Future<void>.value();
    final skyRead = here && !fromServer
        ? _atmosphere(latitude, longitude).then((a) {
            sky2 = a;
            publish();
          })
        : Future<void>.value();
    final airRead = here && !fromServer
        ? _air(latitude, longitude).then((a) {
            air = a;
            publish();
          })
        : Future<void>.value();
    final fuelBody = fromServer
        ? Future<dynamic>.value()
        : _try(() async => await fuelServer());
    final ratesRead = fromServer
        ? Future<void>.value()
        : () async {
            final body = await _try(() async => await server());
            await named;
            // The server's fuel prices for the reader's state, where it has them:
            // the sites are only read for what it lacks.
            final fuel = fuelFrom(await fuelBody, city, state, at);
            final served = body == null
                ? null
                : await _try(() async => ratesFrom(body, city, state, at));
            if (fuel != null) {
              reads = {...reads, ...fuel};
              publish();
            }
            final rest =
                served ??
                await _direct(
                  city,
                  state,
                  found: (name, reading) {
                    reads = {...reads, name: reading};
                    publish();
                  },
                  fuelKnown: fuel != null,
                  have: {...?fuel?.keys},
                );
            // Where the server's rates were had but its fuel list has no
            // cylinder or CNG for the state, those are read from here.
            final gas = served == null
                ? const <String, Reading>{}
                : await _gas(
                    city,
                    state,
                    have: {...?fuel?.keys, ...served.keys},
                    found: (name, reading) {
                      reads = {...reads, name: reading};
                      publish();
                    },
                  );
            reads = {...gas, ...rest, ...?fuel};
            publish();
          }();
    await Future.wait([weatherRead, airRead, skyRead, ratesRead, named]);

    final readings = merged();
    await _addChanges(prefs, readings, at);
    final vitals = assemble(readings);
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
        .timeout(const Duration(seconds: 10));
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

  /// Today's chance of rain and highest UV index, and now's humidity and wind.
  static Future<({int? rain, double? uv, int? humidity, double? wind})?>
  _atmosphere(double latitude, double longitude) => _try(() async {
    final body = await _get(
      'https://api.open-meteo.com/v1/forecast?latitude=$latitude'
      '&longitude=$longitude&current=relative_humidity_2m,wind_speed_10m'
      '&daily=precipitation_probability_max,uv_index_max'
      '&timezone=auto&forecast_days=1&wind_speed_unit=kmh',
    );
    final now = body['current'] as Map?;
    final day = body['daily'] as Map?;
    num? first(Object? list) =>
        list is List && list.isNotEmpty ? list.first as num? : null;
    return (
      rain: first(day?['precipitation_probability_max'])?.round(),
      uv: first(day?['uv_index_max'])?.toDouble(),
      humidity: (now?['relative_humidity_2m'] as num?)?.round(),
      wind: (now?['wind_speed_10m'] as num?)?.toDouble(),
    );
  });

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

  /// Petrol and diesel for [state] from the server's list, or null where it has
  /// no row for the state (then the sites are read, as before).
  static Map<String, Reading>? fuelFrom(
    Object? body,
    String? city,
    String? state,
    DateTime at,
  ) {
    final list = body is Map ? body['states'] : null;
    if (list is! List) return null;
    // The phone's own spelling of a state, and the older names for some.
    String name(Object? value) {
      final text = '$value'
          .trim()
          .toLowerCase()
          .replaceAll('&', 'and')
          .replaceAll(RegExp(r'\s+'), ' ');
      return switch (text) {
        'orissa' => 'odisha',
        'pondicherry' => 'puducherry',
        'uttaranchal' => 'uttarakhand',
        'nct of delhi' ||
        'national capital territory of delhi' ||
        'new delhi' => 'delhi',
        _ => text,
      };
    }

    bool same(Object? a, String? b) => b != null && name(a) == name(b);
    final rows = list.whereType<Map>();
    final row =
        rows.where((r) => same(r['state'], state)).firstOrNull ??
        rows.where((r) => same(r['city'], city)).firstOrNull;
    if (row == null) return null;
    final when = DateTime.tryParse('${row['at']}') ?? at;
    final out = <String, Reading>{
      for (final name in const ['petrol', 'diesel', 'lpg', 'cng'])
        if (row[name] case final num price when price > 0)
          name: Reading(price.toDouble(), when),
    };
    return out.isEmpty ? null : out;
  }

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
    final fuel = cityOf(body['Fuel'], 'Delhi');
    for (final name in const ['petrol', 'diesel']) {
      if (fuel?[name] case final num price) {
        out[name] = Reading(price.toDouble(), read(body['Fuel']));
      }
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

  /// The rates read from their sources by this phone. Each is passed to
  /// [found] as soon as it is read, so the page need not wait for the slowest.
  static Future<Map<String, Reading>> _direct(
    String? city,
    String? state, {
    void Function(String name, Reading reading)? found,
    bool fuelKnown = false,
    Set<String> have = const {},
  }) async {
    final out = <String, Reading>{};
    void keep(String name, Reading? reading) {
      if (reading == null) return;
      out[name] = reading;
      found?.call(name, reading);
    }

    await Future.wait([
      _chart('%5EBSESN').then((r) => keep('sensex', r)),
      _chart('%5ENSEI').then((r) => keep('nifty', r)),
      _chart('BZ=F').then((r) => keep('crude', r)),
      _dollar().then((r) => keep('usdInr', r)),
      if (!fuelKnown) ...[
        _petrol(city, state).then((r) => keep('petrol', r)),
        _fuel('diesel', city, state).then((r) => keep('diesel', r)),
      ],
      _gold(city, state).then((gold) {
        keep('gold24', gold.$1);
        keep('gold22', gold.$2);
      }),
      _silver().then((r) => keep('silver', r)),
      _gas(city, state, have: have, found: keep).then((_) {}),
    ]);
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
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) {
      throw http.ClientException('${response.statusCode}', Uri.parse(url));
    }
    return utf8.decode(response.bodyBytes, allowMalformed: true);
  }

  /// bankbazaar.com's names for the cities whose page is not their own name.
  static const _fuelPages = {
    'Bengaluru': 'bangalore',
    'Gurugram': 'gurgaon',
    'Thiruvananthapuram': 'trivandrum',
    'Kochi': 'kochi',
    'Visakhapatnam': 'visakhapatnam',
  };

  /// The price of a litre of petrol in [city]; failing that in the state's
  /// main city, and failing that in the state itself. bankbazaar.com answers quickly, where
  /// the site tried before it was slow, or turned the app away.
  static Future<Reading?> _petrol(String? city, String? state) async =>
      await _fuel('petrol', city, state) ?? await _petrolElsewhere(city, state);

  /// The price of a litre of [kind] ('petrol' or 'diesel'), as above.
  static Future<Reading?> _fuel(
    String kind,
    String? city,
    String? state,
  ) async {
    // The reader's city, then their state's main city, then the state's own
    // page (bankbazaar.com has one for Sikkim, whose city pages are not all
    // there). Delhi's price stands in only where the place is not known: it is
    // not another state's price.
    final places = <String>{
      ?city,
      ?_stateCity[state],
      ?state,
      if (state == null) 'Delhi',
    };
    for (final place in places) {
      final slug =
          _fuelPages[place] ?? place.toLowerCase().trim().replaceAll(' ', '-');
      final reading = await _try(() async {
        final words = _words(
          await _page('https://www.bankbazaar.com/fuel/$kind-price-$slug.html'),
        );
        final price = litrePrice(words, kind);
        // Anything outside this is some other number on the page.
        return price != null && price > 50 && price < 200
            ? Reading(price, now())
            : null;
      });
      if (reading != null) return reading;
    }
    return null;
  }

  /// The price of a litre in a bankbazaar.com page's [words]: the figure after
  /// "Price Change 1 ltr". A diesel page may give that row as petrol, diesel
  /// and the gap between them ("₹ 115.34 ₹ 104.15 ₹ 11.19", as Kerala's does),
  /// and then the diesel price is the second figure, not the first.
  static double? litrePrice(String words, String kind) {
    final match = RegExp(
      r'Price Change 1 ltr ₹ ?([\d,]+(?:\.\d+)?)'
      r'(?: ₹ ?([\d,]+(?:\.\d+)?))?(?: ₹ ?([\d,]+(?:\.\d+)?))?',
    ).firstMatch(words);
    if (match == null) return null;
    double? figure(int group) =>
        double.tryParse((match.group(group) ?? '').replaceAll(',', ''));
    final first = figure(1), second = figure(2), gap = figure(3);
    // A day's move is never rupees; the gap between petrol and diesel always
    // is, and is exactly the difference of the two figures before it.
    if (kind == 'diesel' &&
        first != null &&
        second != null &&
        gap != null &&
        gap > 3 &&
        (first - second - gap).abs() < 0.02) {
      return second;
    }
    return first;
  }

  /// bankbazaar.com's cylinder pages, by state: the cities whose page gives the
  /// price of a 14.2 kg cylinder, tried in order. The server reads every state
  /// from one list; these are for a phone the server has not answered.
  static const _lpgPages = {
    'andhra pradesh': ['visakhapatnam'],
    'assam': ['guwahati'],
    'bihar': ['patna', 'muzaffarpur'],
    'chandigarh': ['chandigarh'],
    'chhattisgarh': ['raipur'],
    'delhi': ['delhi'],
    'gujarat': ['ahmedabad', 'vadodara', 'surat'],
    'haryana': ['gurgaon', 'faridabad'],
    'jammu and kashmir': ['srinagar'],
    'jharkhand': ['ranchi'],
    'karnataka': ['bangalore'],
    'kerala': ['trivandrum'],
    'madhya pradesh': ['bhopal', 'indore', 'jabalpur'],
    'maharashtra': ['mumbai', 'pune', 'nagpur'],
    'odisha': ['bhubaneshwar'],
    'puducherry': ['pondicherry'],
    'punjab': ['ludhiana', 'amritsar'],
    'rajasthan': ['jodhpur', 'kota'],
    'tamil nadu': ['chennai'],
    'telangana': ['hyderabad'],
    'uttar pradesh': ['kanpur', 'agra', 'aligarh'],
    'west bengal': ['kolkata'],
  };

  /// The cities bankbazaar.com's one CNG list has for a state, as it spells
  /// them (it writes Vijayawada "Vijaywada" and Bengaluru "Bangalore").
  static const _cngCities = {
    'andhra pradesh': ['Vijaywada'],
    'telangana': ['Hyderabad'],
    'haryana': ['Gurgaon', 'Faridabad'],
    'delhi': ['Delhi'],
    'gujarat': ['Ahmedabad', 'Gandhinagar', 'Vadodara'],
    'madhya pradesh': ['Indore', 'Ujjain', 'Gwalior'],
    'maharashtra': ['Mumbai', 'Pune', 'Nashik'],
    'punjab': ['Amritsar'],
    'rajasthan': ['Kota', 'Ajmer'],
    'uttar pradesh': ['Lucknow', 'Noida', 'Kanpur', 'Agra'],
    'karnataka': ['Bangalore'],
  };

  static String _stateKey(String? state) {
    final text = (state ?? '')
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return switch (text) {
      'orissa' => 'odisha',
      'pondicherry' => 'puducherry',
      'uttaranchal' => 'uttarakhand',
      'nct of delhi' || 'national capital territory of delhi' => 'delhi',
      _ => text,
    };
  }

  /// A 14.2 kg cylinder in [state], from bankbazaar.com's page for one of its
  /// cities ("Today's LPG Price ... Rs.944.50"); null where it has no page.
  static Future<Reading?> _lpg(String? state) async {
    for (final page in _lpgPages[_stateKey(state)] ?? const <String>[]) {
      final reading = await _try(() async {
        final words = _words(
          await _page(
            'https://www.bankbazaar.com/gas-connection/lpg-price-$page.html',
          ),
        ).replaceAll('&#x27;', "'");
        final match = RegExp(
          r"Today's LPG Price[^R]{0,60}Rs\.?\s?([\d,]+(?:\.\d+)?)",
        ).firstMatch(words);
        final price = double.tryParse(
          (match?.group(1) ?? '').replaceAll(',', ''),
        );
        // Anything outside this is not what a cylinder costs.
        return price != null && price > 500 && price < 2000
            ? Reading(price, now())
            : null;
      });
      if (reading != null) return reading;
    }
    return null;
  }

  /// CNG per kg in the reader's city where bankbazaar.com's list has it, else in
  /// one of their state's cities; null where the state has none listed.
  static Future<Reading?> _cng(String? city, String? state) => _try(() async {
    const spelling = {'Bengaluru': 'Bangalore', 'Vijayawada': 'Vijaywada'};
    final places = <String>{
      if (city != null) spelling[city] ?? city,
      ...?_cngCities[_stateKey(state)],
    };
    if (places.isEmpty) return null;
    final words = _words(
      await _page(
        'https://www.bankbazaar.com/gas-connection/cng-price-india.html',
      ),
    );
    for (final place in places) {
      final match = RegExp(
        '\\b${RegExp.escape(place)}\\s+Rs\\.?\\s?(\\d{2,3}(?:\\.\\d+)?)',
      ).firstMatch(words);
      final price = double.tryParse(match?.group(1) ?? '');
      if (price != null && price > 40 && price < 150) {
        return Reading(price, now());
      }
    }
    return null;
  });

  /// The cylinder and CNG the server did not give ([have] names what it did),
  /// each passed to [found] as soon as it is read.
  static Future<Map<String, Reading>> _gas(
    String? city,
    String? state, {
    Set<String> have = const {},
    void Function(String name, Reading reading)? found,
  }) async {
    final out = <String, Reading>{};
    void keep(String name, Reading? reading) {
      if (reading == null) return;
      out[name] = reading;
      found?.call(name, reading);
    }

    await Future.wait([
      if (!have.contains('lpg')) _lpg(state).then((r) => keep('lpg', r)),
      if (!have.contains('cng')) _cng(city, state).then((r) => keep('cng', r)),
    ]);
    return out;
  }

  /// The same, from mypetrolprice.com, where the first has no answer.
  static Future<Reading?> _petrolElsewhere(String? city, String? state) =>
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
}
