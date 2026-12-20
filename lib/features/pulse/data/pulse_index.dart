import 'package:flutter/foundation.dart';

import '../../../core/storage/onboarding_storage.dart';
import '../../news/presentation/photo_prefetch.dart';
import 'pulse_event.dart';
import 'static_pulses.dart';

/// Which incidents are Pulse events, so a feed card can link to its event.
///
/// Fetched on first use, and again after the reader changes language, from the
/// same list Pulse shows (the API client caches it). Until it arrives, or if it
/// never does, no card has a link: the feed behaves as it did before.
class PulseIndex extends ChangeNotifier {
  PulseIndex._();
  static final PulseIndex instance = PulseIndex._();

  Map<String, PulseEvent> _byIncident = {
    for (final e in StaticPulses.events) e.incidentId: e,
  };
  String? _language;

  /// The Pulse event the incident belongs to, if it is one.
  PulseEvent? forIncident(String? incidentId) =>
      incidentId == null ? null : _byIncident[incidentId];

  /// Starts the fetch for the reader's language; later calls in the same
  /// language do nothing.
  void ensureLoaded() {
    final language = OnboardingStorage.languageCode;
    if (_language == language) return;
    _language = language;
    PulseEvent.fetch().then(
      (events) {
        // Overtaken by a later change of language.
        if (_language != language) return;
        _byIncident = {
          for (final e in StaticPulses.events) e.incidentId: e,
          for (final e in events) e.incidentId: e,
        };
        notifyListeners();
        // Pulse's pictures, on the phone before the tab is first opened.
        prefetchPhotos(events.map((e) => pulsePhoto(e.picture)));
        PulsePageContent.fetch().then(
          (page) => prefetchPhotos(page.images.map(pulsePhoto)),
        );
      },
      // A failed fetch leaves the feed without the link; the next launch
      // tries again.
      onError: (_) {},
    );
  }

  @visibleForTesting
  void setForTest(List<PulseEvent> events) {
    _language = OnboardingStorage.languageCode;
    _byIncident = {for (final e in events) e.incidentId: e};
    notifyListeners();
  }
}
