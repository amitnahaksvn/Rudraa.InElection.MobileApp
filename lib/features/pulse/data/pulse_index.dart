import 'package:flutter/foundation.dart';

import 'pulse_event.dart';

/// Which incidents are Pulse events, so a feed card can link to its event.
///
/// Fetched once, on first use, from the same list Pulse shows (the API client
/// caches it). Until it arrives, or if it never does, no card has a link: the
/// feed behaves as it did before.
class PulseIndex extends ChangeNotifier {
  PulseIndex._();
  static final PulseIndex instance = PulseIndex._();

  Map<String, PulseEvent> _byIncident = const {};
  bool _started = false;

  /// The Pulse event the incident belongs to, if it is one.
  PulseEvent? forIncident(String? incidentId) =>
      incidentId == null ? null : _byIncident[incidentId];

  /// Starts the one fetch; later calls do nothing.
  void ensureLoaded() {
    if (_started) return;
    _started = true;
    PulseEvent.fetch().then(
      (events) {
        _byIncident = {for (final e in events) e.incidentId: e};
        notifyListeners();
      },
      // A failed fetch leaves the feed without the link; the next launch
      // tries again.
      onError: (_) {},
    );
  }

  @visibleForTesting
  void setForTest(List<PulseEvent> events) {
    _started = true;
    _byIncident = {for (final e in events) e.incidentId: e};
    notifyListeners();
  }
}
