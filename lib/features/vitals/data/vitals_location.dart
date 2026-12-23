import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether the phone's place can be read, and why not.
enum PlaceStatus { found, denied, deniedForever, off, unknown }

class VitalsPlace {
  final PlaceStatus status;

  /// Rounded to about a kilometre: enough for weather, and no more of the
  /// reader's whereabouts than that leaves the phone.
  final double? latitude, longitude;
  final String? city, state;

  const VitalsPlace(
    this.status, {
    this.latitude,
    this.longitude,
    this.city,
    this.state,
  });

  /// The full name of an Indian state: the iPhone gives some as two letters.
  static String? stateName(String? area) => _states[area] ?? area;

  static const _states = {
    'AN': 'Andaman and Nicobar Islands',
    'AP': 'Andhra Pradesh',
    'AR': 'Arunachal Pradesh',
    'AS': 'Assam',
    'BR': 'Bihar',
    'CH': 'Chandigarh',
    'CG': 'Chhattisgarh',
    'CT': 'Chhattisgarh',
    'DH': 'Dadra and Nagar Haveli',
    'DN': 'Dadra and Nagar Haveli',
    'DD': 'Daman and Diu',
    'DL': 'Delhi',
    'GA': 'Goa',
    'GJ': 'Gujarat',
    'HR': 'Haryana',
    'HP': 'Himachal Pradesh',
    'JK': 'Jammu and Kashmir',
    'JH': 'Jharkhand',
    'KA': 'Karnataka',
    'KL': 'Kerala',
    'MP': 'Madhya Pradesh',
    'MH': 'Maharashtra',
    'MN': 'Manipur',
    'ML': 'Meghalaya',
    'MZ': 'Mizoram',
    'NL': 'Nagaland',
    'OD': 'Odisha',
    'OR': 'Odisha',
    'PY': 'Puducherry',
    'PB': 'Punjab',
    'RJ': 'Rajasthan',
    'SK': 'Sikkim',
    'TN': 'Tamil Nadu',
    'TS': 'Telangana',
    'TG': 'Telangana',
    'TR': 'Tripura',
    'UP': 'Uttar Pradesh',
    'UK': 'Uttarakhand',
    'UT': 'Uttarakhand',
    'WB': 'West Bengal',
  };

  /// How a fresh fix is asked for. On Android, Google's reader puts up its
  /// "Location Accuracy" prompt whenever that setting is off, and closing the
  /// prompt brings the reader back to the app, which reads again: cancelled,
  /// it came straight back, for ever. So only a read the reader asked for
  /// ([ask]) may use it. The rest use Android's own, which never prompts.
  static LocationSettings _settings({required bool ask}) {
    const accuracy = LocationAccuracy.low;
    const limit = Duration(seconds: 8);
    if (!ask && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: accuracy,
        timeLimit: limit,
        forceLocationManager: true,
      );
    }
    return const LocationSettings(accuracy: accuracy, timeLimit: limit);
  }

  static const _savedKey = 'saved_place';
  static const _stoppedKey = 'location_stopped';

  /// The place saved on this phone, for pages that show it.
  static final ValueNotifier<VitalsPlace?> kept = ValueNotifier(null);

  /// Counts changes of place, made in Settings or found by [follow], after which
  /// what was read for the old place is read again.
  static final ValueNotifier<int> changes = ValueNotifier(0);

  /// Where the reader is. Once the phone has given a place it is saved and
  /// used, without asking the phone again, until [follow] finds the reader
  /// elsewhere, or they ask for a new one or stop sharing it. [ask] is only for
  /// a reader's own tap: it reads the phone afresh, showing its prompts if
  /// something has not been allowed.
  static Future<VitalsPlace> read({required bool ask, bool name = true}) async {
    if (!ask) {
      if (await _stopped()) return const VitalsPlace(PlaceStatus.denied);
      var place = await saved();
      if (place != null) {
        // Vitals saves a place without its names, which Around You needs.
        if (name && place.state == null) {
          final (city, state) = await nameOf(place.latitude!, place.longitude!);
          if (state != null) {
            place = VitalsPlace(
              PlaceStatus.found,
              latitude: place.latitude,
              longitude: place.longitude,
              city: city,
              state: state,
            );
            await _keep(place);
          }
        }
        return place;
      }
    }
    final place = await _fromPhone(ask: ask, name: name);
    if (place.status == PlaceStatus.found) await _keep(place);
    return place;
  }

  /// How long after one look the phone is not looked at again.
  static const _followEvery = Duration(minutes: 30);
  static DateTime? _followed;

  /// Looks whether the reader has left the saved place, only where the phone
  /// already allows it: never a prompt. Saves and returns the new place when
  /// its city or state differs; null when the saved one stands.
  static Future<VitalsPlace?> follow() async {
    final time = DateTime.now();
    final last = _followed;
    if (last != null && time.difference(last) < _followEvery) return null;
    if (await _stopped()) return null;
    final before = await saved();
    if (before == null) return null;
    _followed = time;
    final place = await _fromPhone(ask: false, name: true);
    // With no name to be had, the old place is better than a blank one.
    if (place.status != PlaceStatus.found || place.state == null) return null;
    if (place.city == before.city && place.state == before.state) return null;
    // The reader may have stopped sharing, or read afresh, in the meantime.
    final latest = await saved();
    if (latest?.latitude != before.latitude ||
        latest?.longitude != before.longitude ||
        await _stopped()) {
      return null;
    }
    await _keep(place);
    return place;
  }

  /// The saved place; null when there is none.
  static Future<VitalsPlace?> saved() async {
    try {
      final text = (await SharedPreferences.getInstance()).getString(_savedKey);
      if (text == null) return kept.value = null;
      final map = jsonDecode(text) as Map<String, dynamic>;
      return kept.value = VitalsPlace(
        PlaceStatus.found,
        latitude: (map['latitude'] as num).toDouble(),
        longitude: (map['longitude'] as num).toDouble(),
        city: map['city'] as String?,
        state: map['state'] as String?,
      );
    } catch (_) {
      return null;
    }
  }

  /// Forgets the saved place, and reads the phone no more until the reader
  /// shares it again.
  static Future<void> stop() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_stoppedKey, true);
    await prefs.remove(_savedKey);
    kept.value = null;
  }

  static Future<bool> _stopped() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_stoppedKey) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _keep(VitalsPlace place) async {
    kept.value = place;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_stoppedKey);
      await prefs.setString(
        _savedKey,
        jsonEncode({
          'latitude': place.latitude,
          'longitude': place.longitude,
          'city': place.city,
          'state': place.state,
        }),
      );
    } catch (_) {}
  }

  static Future<VitalsPlace> _fromPhone({
    required bool ask,
    required bool name,
  }) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const VitalsPlace(PlaceStatus.off);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const VitalsPlace(PlaceStatus.deniedForever);
      }
      if (permission == LocationPermission.denied) {
        return const VitalsPlace(PlaceStatus.denied);
      }
      // The phone's last fix, when it is recent, is at once; a fresh one can
      // take many seconds, and weather does not change over a kilometre.
      Position? position;
      try {
        position = await Geolocator.getLastKnownPosition();
      } catch (_) {}
      if (position == null ||
          DateTime.now().difference(position.timestamp) >
              const Duration(minutes: 30)) {
        final stale = position;
        try {
          position = await Geolocator.getCurrentPosition(
            locationSettings: _settings(ask: ask),
          );
        } catch (_) {
          position = stale;
          // Google's prompt was closed, with location allowed all the same:
          // Android's own reader needs nothing more.
          if (ask && defaultTargetPlatform == TargetPlatform.android) {
            try {
              position = await Geolocator.getCurrentPosition(
                locationSettings: _settings(ask: false),
              );
            } catch (_) {}
          }
        }
      }
      if (position == null) return const VitalsPlace(PlaceStatus.unknown);
      final latitude = (position.latitude * 100).round() / 100;
      final longitude = (position.longitude * 100).round() / 100;
      String? city, state;
      if (name) (city, state) = await nameOf(latitude, longitude);
      return VitalsPlace(
        PlaceStatus.found,
        latitude: latitude,
        longitude: longitude,
        city: city,
        state: state,
      );
    } catch (_) {
      return const VitalsPlace(PlaceStatus.unknown);
    }
  }

  /// The city and state at a spot, or nulls where they cannot be had at once.
  /// The weather is still right without the place's name.
  static Future<(String?, String?)> nameOf(
    double latitude,
    double longitude,
  ) async {
    try {
      final mark =
          (await Geocoding()
                  .placemarkFromCoordinates(latitude, longitude)
                  .timeout(const Duration(seconds: 3)))
              .firstOrNull;
      final city = [
        mark?.locality,
        mark?.subAdministrativeArea,
        mark?.administrativeArea,
      ].where((name) => name != null && name.isNotEmpty).firstOrNull;
      return (city, stateName(mark?.administrativeArea));
    } catch (_) {
      return (null, null);
    }
  }

  static Future<void> openSettings(PlaceStatus status) async {
    if (status == PlaceStatus.off) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}
