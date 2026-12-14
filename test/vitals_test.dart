import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      {'city': 'Delhi', 'petrol': 94.72},
      {'city': 'Bengaluru', 'petrol': 102.94},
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
    expect(vitals.readings['sensex']!.change, closeTo(0.417, 0.01));
    expect(vitals.readings['bitcoin']!.value, 45437.65);
    expect(vitals.readings['gold24']!.value, 128460);
    expect(vitals.readings['gold24']!.change, -0.25);
    expect(vitals.readings['gold22']!.change, 0.08);
    expect(vitals.readings['silver']!.value, 170000);
    expect(vitals.readings['silver']!.change, 0);
    expect(vitals.readings['petrol']!.value, 110.93);
  });

  test("the server's Indian rates are used for the reader's city", () async {
    VitalsRepository.server = () async => _served;
    final vitals = await VitalsRepository.refresh();
    expect(vitals.readings['gold24']!.value, 127300);
    expect(vitals.readings['petrol']!.value, 102.94);
    expect(vitals.readings['silver']!.change, 0.37);
  });

  test('what was read stands for an hour', () async {
    final first = await VitalsRepository.refresh();
    now = now.add(const Duration(minutes: 59));
    expect(VitalsRepository.isFresh(await VitalsRepository.cached()), isTrue);
    now = now.add(const Duration(minutes: 2));
    expect(VitalsRepository.isFresh(first), isFalse);
  });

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
}
