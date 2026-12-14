import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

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

  /// Reads where the phone is. With [ask], the phone's own permission prompt
  /// is shown if it has not been answered.
  static Future<VitalsPlace> read({required bool ask}) async {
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
      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } catch (_) {
        position = await Geolocator.getLastKnownPosition();
      }
      if (position == null) return const VitalsPlace(PlaceStatus.unknown);
      final latitude = (position.latitude * 100).round() / 100;
      final longitude = (position.longitude * 100).round() / 100;
      String? city, state;
      try {
        final mark = (await Geocoding().placemarkFromCoordinates(
          latitude,
          longitude,
        )).firstOrNull;
        city = [
          mark?.locality,
          mark?.subAdministrativeArea,
          mark?.administrativeArea,
        ].where((name) => name != null && name.isNotEmpty).firstOrNull;
        state = stateName(mark?.administrativeArea);
      } catch (_) {
        // The weather is still right without the place's name.
      }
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

  static Future<void> openSettings(PlaceStatus status) async {
    if (status == PlaceStatus.off) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}
