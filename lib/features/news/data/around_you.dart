import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/names.dart';
import '../../vitals/data/vitals_location.dart';
import '../../vitals/data/vitals_repository.dart';

/// The state the Around You tab shows: the one the reader picked, else the one
/// the phone is in.
class AroundYou {
  static const storageKey = 'around_you_state';

  /// The states and union territories, spelled as the news feed stores them.
  static const states = [
    'Andaman and Nicobar Islands',
    'Andhra Pradesh',
    'Arunachal Pradesh',
    'Assam',
    'Bihar',
    'Chandigarh',
    'Chhattisgarh',
    'Dadra and Nagar Haveli and Daman and Diu',
    'Delhi',
    'Goa',
    'Gujarat',
    'Haryana',
    'Himachal Pradesh',
    'Jammu and Kashmir',
    'Jharkhand',
    'Karnataka',
    'Kerala',
    'Ladakh',
    'Lakshadweep',
    'Madhya Pradesh',
    'Maharashtra',
    'Manipur',
    'Meghalaya',
    'Mizoram',
    'Nagaland',
    'Odisha',
    'Puducherry',
    'Punjab',
    'Rajasthan',
    'Sikkim',
    'Tamil Nadu',
    'Telangana',
    'Tripura',
    'Uttar Pradesh',
    'Uttarakhand',
    'West Bengal',
  ];

  /// The short forms of the states, as the post and the number plates write them.
  static const _short = {
    'Andaman and Nicobar Islands': 'AN',
    'Andhra Pradesh': 'AP',
    'Arunachal Pradesh': 'AR',
    'Assam': 'AS',
    'Bihar': 'BR',
    'Chandigarh': 'CH',
    'Chhattisgarh': 'CG',
    'Dadra and Nagar Haveli and Daman and Diu': 'DN',
    'Delhi': 'DL',
    'Goa': 'GA',
    'Gujarat': 'GJ',
    'Haryana': 'HR',
    'Himachal Pradesh': 'HP',
    'Jammu and Kashmir': 'JK',
    'Jharkhand': 'JH',
    'Karnataka': 'KA',
    'Kerala': 'KL',
    'Ladakh': 'LA',
    'Lakshadweep': 'LD',
    'Madhya Pradesh': 'MP',
    'Maharashtra': 'MH',
    'Manipur': 'MN',
    'Meghalaya': 'ML',
    'Mizoram': 'MZ',
    'Nagaland': 'NL',
    'Odisha': 'OD',
    'Puducherry': 'PY',
    'Punjab': 'PB',
    'Rajasthan': 'RJ',
    'Sikkim': 'SK',
    'Tamil Nadu': 'TN',
    'Telangana': 'TS',
    'Tripura': 'TR',
    'Uttar Pradesh': 'UP',
    'Uttarakhand': 'UK',
    'West Bengal': 'WB',
  };

  /// What a story's photograph says about where it is: "Bengaluru, KA" when
  /// the story names a district, else the state alone, in the reader's
  /// language. Null with no state.
  static String? placeLabel(String? state, String? district) {
    final name = state?.trim() ?? '';
    if (name.isEmpty) return null;
    final place = district?.trim() ?? '';
    final short = _short[name];
    if (place.isEmpty || short == null) return localName(name);
    return '$place, $short';
  }

  /// How the phone's place read last; null until it has been asked.
  static final ValueNotifier<PlaceStatus?> placeStatus = ValueNotifier(null);

  /// The state in use; null until the reader picks one or the phone gives one.
  static final ValueNotifier<String?> state = ValueNotifier(null);

  /// Counts the reader's choices, and moves found outside a load, which reload
  /// the tab. A state read while the tab is loading does not.
  static final ValueNotifier<int> choices = ValueNotifier(0);

  static Future<VitalsPlace> Function({required bool ask}) locate =
      ({required ask}) => VitalsPlace.read(ask: ask);

  static bool _chosen = false;

  /// Whether [state] is one the reader picked from the list.
  static bool get chosen => _chosen;

  static Future<void> init() async {
    final saved = (await SharedPreferences.getInstance()).getString(storageKey);
    _chosen = states.contains(saved);
    state.value = _chosen ? saved : null;
    placeStatus.value = null;
  }

  static Future<void> choose(String name) async {
    _chosen = true;
    state.value = name;
    choices.value++;
    await (await SharedPreferences.getInstance()).setString(storageKey, name);
  }

  /// Goes back to the phone's location, forgetting a picked state. With no
  /// state to be had from it, the picked one stays and this is false.
  static Future<bool> useLocation() async {
    final found = await _fromPhone(ask: true);
    if (found == null) return false;
    _chosen = false;
    state.value = found;
    choices.value++;
    await (await SharedPreferences.getInstance()).remove(storageKey);
    return true;
  }

  /// Looks again without prompting, for a reader back from the phone's
  /// settings with no state yet. The tab reloads if one is found.
  static Future<void> recheck() async {
    if (state.value != null) return;
    final found = await _fromPhone(ask: false);
    if (found == null || state.value != null) return;
    state.value = found;
    choices.value++;
  }

  /// Moves with the reader without prompting, for the saved place was otherwise
  /// used for good. The phone is left alone once they have picked a state.
  static Future<void> follow() async {
    if (_chosen) return;
    final place = await VitalsPlace.follow();
    if (place == null) return;
    // What Vitals read was for the old place.
    await VitalsRepository.forget();
    VitalsPlace.changes.value++;
    final found = states.contains(place.state) ? place.state : null;
    if (_chosen || found == null) return;
    placeStatus.value = place.status;
    if (found == state.value) return;
    state.value = found;
    choices.value++;
  }

  /// The reader stopped sharing their location: a state read from it goes,
  /// one they picked themselves stays.
  static void forgetPlace() {
    placeStatus.value = PlaceStatus.denied;
    if (!_chosen) state.value = null;
    choices.value++;
  }

  /// The state to read the tab with. A picked one stands; otherwise the phone
  /// is asked, without showing the permission prompt, so it follows the reader.
  static Future<String?> current() async {
    if (!_chosen) state.value = await _fromPhone(ask: false) ?? state.value;
    return state.value;
  }

  static Future<String?> _fromPhone({required bool ask}) async {
    final place = await locate(ask: ask);
    placeStatus.value = place.status;
    return states.contains(place.state) ? place.state : null;
  }
}
