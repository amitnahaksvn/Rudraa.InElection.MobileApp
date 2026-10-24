import 'dart:ui' show PlatformDispatcher;

import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../storage/onboarding_storage.dart';
import 'countries.dart';

export 'countries.dart' show Country, kCountries;

/// Where the reader is: their country and its time zone.
///
/// The time zone decides when alerts may arrive. Alerts go to a topic per UTC
/// offset and the API holds each topic's high alerts back from 9 PM to 6 AM on
/// that offset's clock, so [alertOffset] is what keeps a reader's nights quiet.
class Region {
  static bool _loaded = false;

  static void _ensureLoaded() {
    if (_loaded) return;
    tz_data.initializeTimeZones();
    _loaded = true;
  }

  static Country? country(String? code) {
    for (final c in kCountries) {
      if (c.code == code) return c;
    }
    return null;
  }

  /// The country to start the picker on: the saved one, else the device's
  /// region, else India.
  static Country initialCountry() =>
      country(OnboardingStorage.countryCode) ??
      country(PlatformDispatcher.instance.locale.countryCode) ??
      country('IN')!;

  /// [zone]'s offset from UTC at [at] (now by default), daylight saving
  /// included.
  static Duration offsetOf(String zone, {DateTime? at}) {
    _ensureLoaded();
    final location = tz.getLocation(kZoneAliases[zone] ?? zone);
    return location
        .timeZone((at ?? DateTime.now()).millisecondsSinceEpoch)
        .offset;
  }

  /// The zone in [country] to suggest: the saved one if it is there, else the
  /// one whose offset matches the device's clock, else the country's main
  /// zone.
  static String suggestedZone(Country country, {Duration? deviceOffset}) {
    final saved = OnboardingStorage.timeZone;
    if (saved != null && country.zones.contains(saved)) return saved;
    final device = deviceOffset ?? DateTime.now().timeZoneOffset;
    for (final zone in country.zones) {
      if (offsetOf(zone) == device) return zone;
    }
    return country.zones.first;
  }

  /// The offset the reader's alerts follow: their chosen time zone's today,
  /// or the device's clock when they have not chosen one.
  static Duration alertOffset({DateTime? at}) {
    final zone = OnboardingStorage.timeZone;
    if (zone != null) {
      try {
        return offsetOf(zone, at: at);
      } catch (_) {
        // A zone a later tz release dropped: fall back to the device.
      }
    }
    return (at ?? DateTime.now()).timeZoneOffset;
  }

  /// The topic suffix for [offset], as the API names it: `p0530`, `m0330`.
  static String topicKey(Duration offset) {
    final minutes = offset.inMinutes.abs();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${offset.isNegative ? 'm' : 'p'}${two(minutes ~/ 60)}${two(minutes % 60)}';
  }

  /// `GMT+5:30`, `GMT−3`, `GMT`.
  static String offsetLabel(Duration offset) {
    if (offset == Duration.zero) return 'GMT';
    final minutes = offset.inMinutes.abs();
    final rest = minutes % 60;
    return 'GMT${offset.isNegative ? '−' : '+'}${minutes ~/ 60}'
        '${rest == 0 ? '' : ':${rest.toString().padLeft(2, '0')}'}';
  }

  /// The place a zone is named after: `America/Indiana/Knox` is `Knox`.
  static String cityOf(String zone) =>
      zone.split('/').last.replaceAll('_', ' ');
}
