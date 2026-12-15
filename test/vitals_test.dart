import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:in_election/features/pulse/data/pulse_event.dart';
import 'package:in_election/features/vitals/data/vitals_location.dart';
import 'package:in_election/features/vitals/data/vitals_repository.dart';
import 'package:in_election/features/vitals/presentation/vitals_view.dart';

const _bengaluru = VitalsPlace(
  PlaceStatus.found,
  latitude: 12.97,
  longitude: 77.59,
  city: 'Bengaluru',
  state: 'Karnataka',
);

Object? _answer(Uri url) => switch (url.host) {
  'api.met.no' => {
    'properties': {
      'timeseries': [
        {
          'data': {
            'instant': {
              'details': {'air_temperature': 19.6},
            },
            'next_1_hours': {
              'summary': {'symbol_code': 'lightrainshowers_day'},
            },
          },
        },
      ],
    },
  },
  'api.open-meteo.com' => {
    'current': {'relative_humidity_2m': 89, 'wind_speed_10m': 13.1},
    'daily': {
      'precipitation_probability_max': [40],
      'uv_index_max': [7.35],
    },
  },
  'air-quality-api.open-meteo.com' => {
    'current': {'us_aqi': 162},
  },
  'open.er-api.com' => {
    'rates': {'INR': 90.0},
  },
  'api.coinbase.com' => {
    'data': {'amount': '45437.65'},
  },
  _ => {
    'chart': {
      'result': [
        {
          'meta': {'regularMarketPrice': 84350.4, 'chartPreviousClose': 84000},
          'indicators': {
            'quote': [
              {
                'close': [84000, null, 84350.4],
              },
            ],
          },
        },
      ],
    },
  },
};

const _served = {
  'Readings': {
    'usdInr': {'v': 90.5, 'c': 0.1, 'l': [], 'at': '2026-12-15T09:00:00Z'},
  },
  'Gold': {
    'at': '2026-12-15T03:30:00Z',
    'cities': [
      {
        'city': 'Delhi',
        'state': 'Delhi',
        'per10g24': 127450,
        'per10g22': 116820,
        'change24': -0.22,
        'change22': -0.2,
      },
      {
        'city': 'Bengaluru',
        'state': 'Karnataka',
        'per10g24': 127300,
        'per10g22': 116700,
      },
    ],
  },
  'Silver': {'v': 158000, 'c': 0.37, 'at': '2026-12-15T03:35:00Z'},
  'Fuel': {
    'at': '2026-12-15T03:30:00Z',
    'cities': [
      {'city': 'Delhi', 'petrol': 94.72, 'diesel': 87.62},
      {'city': 'Bengaluru', 'petrol': 102.94, 'diesel': 90.99},
    ],
  },
};

void main() {
  var now = DateTime(2026, 12, 15, 10);
  var asked = 0;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 12, 15, 10);
    asked = 0;
    VitalsRepository.now = () => now;
    VitalsRepository.locate = ({required ask}) async => _bengaluru;
    VitalsRepository.server = () async => throw Exception('not there yet');
    VitalsRepository.fuelServer = () async => throw Exception('not there yet');
    VitalsRepository.overviewServer = (_, _) async =>
        throw Exception('not there yet');
    VitalsRepository.client = MockClient((request) async {
      asked++;
      if (request.url.host == 'www.mypetrolprice.com') {
        final html = request.url.path == '/'
            ? '<a href="https://www.mypetrolprice.com/0/17/Petrol-Prices-in-Karnataka">K</a>'
            : '<div>Bengaluru</div> <b>&#8377;</b><b>Bengaluru ₹ 110.93</b>';
        return http.Response.bytes(utf8.encode(html), 200);
      }
      if (request.url.host == 'groww.in') {
        final html = request.url.path == '/silver-rates'
            ? "<td>Silver / 10gm</td> 14 Dec &#x27;26 ₹1,700.00 0.00 (0.00%)"
            : "<p>24K Gold / 10gm 15 Dec &#x27;26 ₹1,28,460.00 -320.00 ( -0.25% ) "
                  "22K Gold / 10gm 15 Dec &#x27;26 ₹1,17,760.00 +100.00 ( +0.08% )</p>";
        return http.Response.bytes(utf8.encode(html), 200);
      }
      return http.Response(jsonEncode(_answer(request.url)), 200);
    });
  });

  test('reads weather and air for the place, and the rates', () async {
    final vitals = await VitalsRepository.refresh();
    expect(vitals.city, 'Bengaluru');
    expect(vitals.temperature, 19.6);
    expect(vitals.sky, Sky.rain);
    expect(vitals.aqi, 162);
    expect(vitals.rain, 40);
    expect(vitals.uv, 7.35);
    expect(vitals.humidity, 89);
    expect(vitals.wind, 13.1);
    expect(vitals.readings['sensex']!.change, closeTo(0.417, 0.01));
    expect(vitals.readings['bitcoin'], isNull);
    expect(vitals.readings['gold24']!.value, 128460);
    expect(vitals.readings['gold24']!.change, -0.25);
    expect(vitals.readings['gold22']!.change, 0.08);
    expect(vitals.readings['silver']!.value, 170000);
    expect(vitals.readings['silver']!.change, 0);
    expect(vitals.readings['petrol']!.value, 110.93);
  });

  test(
    'the server\'s one overview fills everything, and no source is read',
    () async {
      final at = '2026-12-15T09:40:00Z';
      VitalsRepository.overviewServer = (_, _) async => {
        'place': {'city': 'Bengaluru', 'state': 'Karnataka'},
        'weather': {
          'temp': 21.5,
          'sky': 'cloudy',
          'night': true,
          'aqi': 88,
          'rain': 55,
          'uv': 6.2,
          'humidity': 70,
          'wind': 9.5,
          'at': at,
        },
        'fuel': {
          'states': [
            {
              'state': 'Karnataka',
              'city': 'Bengaluru',
              'petrol': 102.9,
              'diesel': 88.9,
              'lpg': 905,
              'cng': 85,
              'at': at,
            },
          ],
        },
        'rates': _served,
      };
      final vitals = await VitalsRepository.refresh();
      expect(asked, 0, reason: 'the phone reads no source itself');
      expect(vitals.city, 'Bengaluru');
      expect(vitals.temperature, 21.5);
      expect(vitals.sky, Sky.cloudy);
      expect(vitals.night, isTrue);
      expect(vitals.aqi, 88);
      expect(vitals.rain, 55);
      expect(vitals.humidity, 70);
      expect(vitals.readings['petrol']!.value, 102.9);
      expect(vitals.readings['diesel']!.value, 88.9);
      expect(vitals.readings['lpg']!.value, 905);
      expect(vitals.readings['cng']!.value, 85);
      expect(vitals.readings['usdInr'], isNotNull);
      expect(vitals.readings['gold24'], isNotNull);
    },
  );

  test('rates the server has not gathered yet are read from here', () async {
    VitalsRepository.overviewServer = (_, _) async => {
      'place': {'city': 'Bengaluru', 'state': 'Karnataka'},
      'weather': {'temp': 20.0, 'sky': 'clear', 'night': false, 'aqi': 50},
      'fuel': {'states': []},
      'rates': null,
    };
    final vitals = await VitalsRepository.refresh();
    expect(vitals.temperature, 20.0);
    expect(asked, greaterThan(0));
    expect(vitals.readings['sensex'], isNotNull);
    expect(vitals.readings['petrol']!.value, 110.93);
  });

  test('a server with no weather yet leaves the phone to read it', () async {
    VitalsRepository.overviewServer = (_, _) async => {
      'place': {'city': 'Bengaluru', 'state': 'Karnataka'},
      'weather': null,
      'fuel': {'states': []},
      'rates': null,
    };
    final vitals = await VitalsRepository.refresh();
    expect(vitals.temperature, 19.6);
    expect(vitals.aqi, 162);
  });

  test("the server's Indian rates are used for the reader's city", () async {
    VitalsRepository.server = () async => _served;
    final vitals = await VitalsRepository.refresh();
    expect(vitals.readings['gold24']!.value, 127300);
    expect(vitals.readings['petrol']!.value, 102.94);
    expect(vitals.readings['diesel']!.value, 90.99);
    expect(vitals.readings['silver']!.change, 0.37);
  });

  test('what was read stands for an hour', () async {
    VitalsRepository.fuelServer = () async => {
      'states': [
        {
          'state': 'Karnataka',
          'city': 'Bengaluru',
          'petrol': 110.93,
          'diesel': 98.8,
          'lpg': 944.5,
        },
      ],
    };
    final first = await VitalsRepository.refresh();
    now = now.add(const Duration(minutes: 59));
    expect(VitalsRepository.isFresh(await VitalsRepository.cached()), isTrue);
    now = now.add(const Duration(minutes: 2));
    expect(VitalsRepository.isFresh(first), isFalse);
  });

  test(
    'a reading without the fuel prices is read again within minutes',
    () async {
      final first = await VitalsRepository.refresh();
      expect(first.readings.containsKey('diesel'), isFalse);
      now = now.add(const Duration(minutes: 4));
      expect(VitalsRepository.isFresh(first), isTrue);
      now = now.add(const Duration(minutes: 2));
      expect(VitalsRepository.isFresh(first), isFalse);
    },
  );

  test('a source that fails keeps its last figure for a day', () async {
    await VitalsRepository.refresh();
    VitalsRepository.client = MockClient((_) async => http.Response('', 500));
    now = now.add(const Duration(hours: 2));
    expect((await VitalsRepository.refresh()).temperature, 19.6);
    now = now.add(const Duration(hours: 30));
    final later = await VitalsRepository.refresh();
    expect(later.temperature, isNull);
    expect(later.readings, isEmpty);
  });

  test('without permission there is no weather, only rates', () async {
    VitalsRepository.locate = ({required ask}) async =>
        const VitalsPlace(PlaceStatus.denied);
    final vitals = await VitalsRepository.refresh();
    expect(vitals.temperature, isNull);
    expect(vitals.aqi, isNull);
    expect(vitals.readings['usdInr']!.value, 90.0);
    expect(asked, greaterThan(0));
  });

  test("the iPhone's two-letter states are given their names", () {
    expect(VitalsPlace.stateName('KA'), 'Karnataka');
    expect(VitalsPlace.stateName('Kerala'), 'Kerala');
    expect(VitalsPlace.stateName(null), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('shows what was read on a small phone, ${brightness.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      VitalsRepository.server = () async => _served;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Scaffold(body: VitalsView(topInset: 58)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('20°C'), findsOneWidget);
      expect(find.text('Unhealthy'), findsOneWidget);
      expect(find.text('₹1,27,300'), findsOneWidget);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('without a location only the ask shows, and the page fills in '
      'by itself once location is on', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var place = const VitalsPlace(PlaceStatus.off);
    VitalsRepository.locate = ({required ask}) async => place;
    VitalsRepository.server = () async => _served;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VitalsView(topInset: 58))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Make Vitals Yours'), findsOneWidget);
    expect(find.text('Turn on location'), findsOneWidget);
    expect(find.text('Here’s what you’ll get'), findsOneWidget);
    expect(find.text('Your privacy is safe'), findsOneWidget);
    expect(find.text('Key updates at a glance'), findsNothing);
    expect(find.text('AQI'), findsNothing);
    expect(find.textContaining('°C'), findsNothing);

    place = _bengaluru;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('Make Vitals Yours'), findsNothing);
    expect(find.text('Key updates at a glance'), findsNothing);
    expect(find.text('20°C'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final brightness in Brightness.values) {
    testWidgets('the location ask fits one screen, ${brightness.name}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      VitalsRepository.locate = ({required ask}) async =>
          const VitalsPlace(PlaceStatus.denied);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Scaffold(body: VitalsView(topInset: 110)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Make Vitals Yours'), findsOneWidget);
      expect(find.text('Share My Location'), findsOneWidget);
      expect(find.text('Not now'), findsNothing);
      expect(find.text('Silver Price'), findsOneWidget);
      // The last of it is on screen, so nothing needs scrolling to.
      expect(
        tester.getBottomLeft(find.text('Your privacy is safe')).dy,
        lessThan(760),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('sharing the location from the ask fills in all of the page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var allowed = false;
    VitalsRepository.locate = ({required ask}) async {
      if (ask) {
        // The phone's prompt, answered after a moment.
        await Future<void>.delayed(const Duration(seconds: 2));
        allowed = true;
      }
      return allowed ? _bengaluru : const VitalsPlace(PlaceStatus.denied);
    };
    VitalsRepository.server = () async => _served;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VitalsView(topInset: 58))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Share My Location'), findsOneWidget);

    await tester.tap(find.text('Share My Location'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('Make Vitals Yours'), findsNothing);
    expect(find.text('20°C'), findsOneWidget);
    expect(find.text('Unhealthy'), findsOneWidget);
    expect(find.text('₹1,27,300'), findsOneWidget);
  });

  test(
    "the server's fuel prices for the state are used, and the sites left alone",
    () async {
      VitalsRepository.fuelServer = () async => {
        'updatedAt': '2026-12-16T01:00:00Z',
        'states': [
          {
            'state': 'Karnataka',
            'city': 'Bengaluru',
            'petrol': 110.93,
            'diesel': 98.8,
            'at': '2026-12-16T01:00:00Z',
          },
          {
            'state': 'Tamil Nadu',
            'city': 'Chennai',
            'petrol': 107.74,
            'diesel': 99.55,
          },
        ],
      };
      final hosts = <String>[];
      VitalsRepository.client = MockClient((request) async {
        hosts.add(request.url.host);
        return http.Response('{}', 200);
      });
      final vitals = await VitalsRepository.refresh();
      expect(vitals.readings['petrol']!.value, 110.93);
      expect(vitals.readings['diesel']!.value, 98.8);
      expect(hosts, isNot(contains('www.bankbazaar.com')));
    },
  );

  test('a state the server has no fuel row for is read from the sites', () {
    final body = {
      'states': [
        {
          'state': 'Karnataka',
          'city': 'Bengaluru',
          'petrol': 110.93,
          'diesel': 98.8,
        },
      ],
    };
    final at = DateTime(2026, 12, 16);
    expect(VitalsRepository.fuelFrom(body, 'Gangtok', 'Sikkim', at), isNull);
    expect(
      VitalsRepository.fuelFrom(body, null, 'karnataka', at)!['diesel']!.value,
      98.8,
    );
    expect(
      VitalsRepository.fuelFrom(null, 'Bengaluru', 'Karnataka', at),
      isNull,
    );
  });

  test("a state is found under the phone's other spellings of it", () {
    final body = {
      'states': [
        {
          'state': 'Odisha',
          'city': 'Bhubaneswar',
          'petrol': 108.97,
          'diesel': 100.68,
        },
        {'state': 'Delhi', 'city': 'Delhi', 'petrol': 102.12, 'diesel': 95.2},
        {
          'state': 'Jammu and Kashmir',
          'city': 'Srinagar',
          'petrol': 108.43,
          'diesel': 96.42,
        },
      ],
    };
    final at = DateTime(2026, 12, 16);
    double? petrol(String state) =>
        VitalsRepository.fuelFrom(body, null, state, at)?['petrol']?.value;
    expect(petrol('Orissa'), 108.97);
    expect(petrol('NCT of Delhi'), 102.12);
    expect(petrol('Jammu & Kashmir'), 108.43);
  });

  test('a state with no LPG price of its own takes Delhi’s', () {
    final body = {
      'states': [
        {'state': 'Sikkim', 'city': 'Sikkim', 'petrol': 110.8, 'diesel': 97.7},
        {
          'state': 'Delhi',
          'city': 'Delhi',
          'petrol': 102.12,
          'diesel': 95.2,
          'lpg': 942.0,
        },
      ],
    };
    final got = VitalsRepository.fuelFrom(
      body,
      null,
      'Sikkim',
      DateTime(2026),
    )!;
    expect(got['lpg']!.value, 942.0);
    expect(got.containsKey('cng'), isFalse);
  });

  testWidgets('Quick Pulse shows rain and UV, LPG, CNG, humidity and wind', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    VitalsRepository.server = () async => _served;
    VitalsRepository.fuelServer = () async => {
      'states': [
        {
          'state': 'Karnataka',
          'city': 'Bengaluru',
          'petrol': 110.93,
          'diesel': 98.8,
          'lpg': 944.5,
          'cng': 88.95,
        },
      ],
    };
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VitalsView(topInset: 58))),
    );
    await tester.pumpAndSettle();
    expect(find.text('40% · 7'), findsOneWidget);
    expect(find.text('₹944.50'), findsOneWidget);
    expect(find.text('₹88.95/kg'), findsOneWidget);
    expect(find.text('89% · 13 km/h'), findsOneWidget);
    expect(find.text('₹98.80/L'), findsOneWidget);
  });

  testWidgets(
    'Trending Pulse lists the Pulse page\'s first four events, each with its photo',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final was = PulseEvent.load;
      addTearDown(() => PulseEvent.load = was);
      PulseEvent.load = () async => [
        for (var i = 1; i <= 6; i++)
          PulseEvent(
            incidentId: 'e$i',
            name: 'Event $i 2027',
            status: i == 2 ? 'Ended' : 'Upcoming',
            type: 'Other',
            actualStartDate: '2027-02-0$i',
          ),
      ];
      VitalsRepository.server = () async => _served;
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: VitalsView(topInset: 58))),
      );
      await tester.pumpAndSettle();
      expect(find.text('Trending Pulse'), findsOneWidget);
      expect(find.text('Important Pulse'), findsNothing);
      // One screen: nothing to scroll, and the last block is on screen.
      expect(find.byType(Scrollable), findsNothing);
      expect(
        tester.getBottomLeft(find.text('Trending Pulse')).dy,
        lessThan(tester.view.physicalSize.height),
      );
      for (final n in [1, 2, 3, 4]) {
        expect(find.text('Event $n'), findsOneWidget);
      }
      expect(find.text('Event 5'), findsNothing);
      expect(find.text('Event 6'), findsNothing);
      expect(find.text('See all in Pulse'), findsNothing);
    },
  );

  testWidgets('the i button beside AQI lists what each level means', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    VitalsRepository.server = () async => _served;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VitalsView(topInset: 58))),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('aqi-info')));
    await tester.pumpAndSettle();
    expect(find.text('Air Quality Index'), findsOneWidget);
    expect(find.textContaining('Good · 0 – 50'), findsOneWidget);
    expect(find.textContaining('Moderate · 51 – 100'), findsOneWidget);
    expect(find.textContaining('Hazardous · 301 and above'), findsOneWidget);
    // The reading in the test is 162: Unhealthy.
    expect(find.textContaining('(you are here)'), findsOneWidget);
    expect(find.textContaining('Unhealthy · 151 – 200'), findsOneWidget);
  });

  testWidgets('Trending Pulse tries again when the first read fails', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final was = PulseEvent.load;
    addTearDown(() => PulseEvent.load = was);
    var reads = 0;
    PulseEvent.load = () async {
      if (++reads == 1) throw Exception('slow');
      return [
        const PulseEvent(
          incidentId: 'e1',
          name: 'Event 1 2027',
          status: 'Upcoming',
          type: 'Other',
        ),
      ];
    };
    VitalsRepository.server = () async => _served;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VitalsView(topInset: 58))),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.text('Trending Pulse'), findsOneWidget);
    expect(find.text('Other key trackers'), findsNothing);
  });

  testWidgets('Trending Pulse shimmers while the events are on their way', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final was = PulseEvent.load;
    addTearDown(() => PulseEvent.load = was);
    final answer = Completer<List<PulseEvent>>();
    PulseEvent.load = () => answer.future;
    VitalsRepository.server = () async => _served;
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VitalsView(topInset: 58))),
    );
    await tester.pump(const Duration(milliseconds: 300));
    // The block is there at once, as four shapes, and no scroll came with it.
    expect(find.text('Trending Pulse'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
    answer.complete([
      const PulseEvent(
        incidentId: 'e1',
        name: 'Event 1 2027',
        status: 'Upcoming',
        type: 'Other',
      ),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Event 1'), findsOneWidget);
  });
}
