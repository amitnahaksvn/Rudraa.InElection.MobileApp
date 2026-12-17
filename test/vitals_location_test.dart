import 'package:in_election/features/news/data/around_you.dart';
import 'package:in_election/features/settings/presentation/widgets/location_sheet.dart';
import 'package:in_election/features/vitals/data/vitals_location.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

/// A phone with permission given and no recent fix, so a fresh one is needed.
class _Phone extends GeolocatorPlatform {
  LocationSettings? asked;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => null;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    // The first way tried: a refused one is followed by Android's own.
    asked ??= locationSettings;
    reads++;
    final fix = gives;
    final android = locationSettings is AndroidSettings;
    if (refuseGoogle && !android) {
      throw const LocationServiceDisabledException();
    }
    if (fix == null) throw const LocationServiceDisabledException();
    return fix;
  }

  Position? gives;
  bool refuseGoogle = false;
  int reads = 0;
}

Position _at(double latitude) => Position(
  latitude: latitude,
  longitude: 77.59,
  timestamp: DateTime.now(),
  accuracy: 1000,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Phone phone;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AroundYou.init();
    VitalsPlace.kept.value = null;
    GeolocatorPlatform.instance = phone = _Phone();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  bool usesAndroidsOwn() =>
      phone.asked is AndroidSettings &&
      (phone.asked! as AndroidSettings).forceLocationManager;

  // Google's reader prompts for "Location Accuracy". A read nobody asked for
  // must not reach it, or the prompt returns every time it is cancelled.
  test('on Android a background read never reaches the prompt', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await VitalsPlace.read(ask: false, name: false);
    expect(usesAndroidsOwn(), isTrue);
  });

  test('on Android the reader\'s own tap may be prompted', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await VitalsPlace.read(ask: true, name: false);
    expect(usesAndroidsOwn(), isFalse);
  });

  test('on the iPhone nothing changes', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await VitalsPlace.read(ask: false, name: false);
    expect(phone.asked, isNot(isA<AndroidSettings>()));
  });

  Future<VitalsPlace> read({bool ask = false}) =>
      VitalsPlace.read(ask: ask, name: false);

  test('a place once given is saved and used without asking again', () async {
    phone.gives = _at(12.97);
    expect((await read(ask: true)).latitude, 12.97);
    phone.gives = _at(19.07);
    expect((await read()).latitude, 12.97);
    expect(phone.reads, 1);
    // The reader's own tap reads the phone afresh.
    expect((await read(ask: true)).latitude, 19.07);
    expect((await read()).latitude, 19.07);
  });

  test('once stopped, the phone is not read until shared again', () async {
    phone.gives = _at(12.97);
    await read(ask: true);
    await VitalsPlace.stop();
    expect((await read()).status, PlaceStatus.denied);
    expect(await VitalsPlace.saved(), isNull);
    expect(phone.reads, 1);
    expect((await read(ask: true)).status, PlaceStatus.found);
    expect((await read()).status, PlaceStatus.found);
  });

  testWidgets('a state can be chosen in Settings', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LocationSheet())),
    );
    expect(find.text('Not shared'), findsOneWidget);
    await tester.tap(find.text('Choose your state'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Assam'));
    await tester.pumpAndSettle();
    expect(find.text('Assam'), findsOneWidget);
    expect(find.text('Chosen by you for Around You news.'), findsOneWidget);
    expect(AroundYou.state.value, 'Assam');
  });

  testWidgets('a place Google would not give is read by Android\'s own', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    phone.gives = _at(12.97);
    phone.refuseGoogle = true;
    final place = await read(ask: true);
    debugDefaultTargetPlatformOverride = null;
    expect(place.status, PlaceStatus.found);
    // Google's first, then Android's.
    expect(phone.reads, 2);
  });

  testWidgets('Settings shows the saved place and can take it back', (
    tester,
  ) async {
    phone.gives = _at(12.97);
    await read(ask: true);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: LocationSheet())),
    );
    expect(find.text('Not shared'), findsNothing);
    await tester.tap(find.text('Stop using my location'));
    await tester.pumpAndSettle();
    expect(find.text('Not shared'), findsOneWidget);
    expect(find.text('Stop using my location'), findsNothing);
    expect(find.text('Use my location'), findsOneWidget);
  });
}
