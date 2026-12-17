import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/names.dart';
import '../../../news/data/around_you.dart';
import '../../../news/presentation/widgets/around_you_widgets.dart';
import '../../../vitals/data/vitals_location.dart';
import '../../../vitals/data/vitals_repository.dart';

/// Where the reader gives, renews or takes back the app's use of their place.
Future<void> showLocationSheet(BuildContext context) => showModalBottomSheet(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => const LocationSheet(),
);

class LocationSheet extends StatefulWidget {
  const LocationSheet({super.key});

  @override
  State<LocationSheet> createState() => _LocationSheetState();
}

class _LocationSheetState extends State<LocationSheet> {
  bool _busy = false;
  String? _why;

  Future<void> _use() async {
    setState(() {
      _busy = true;
      _why = null;
    });
    await AroundYou.useLocation();
    final status = AroundYou.placeStatus.value;
    if (status == PlaceStatus.found) {
      await VitalsRepository.forget();
      VitalsPlace.changes.value++;
    } else if (status == PlaceStatus.off ||
        status == PlaceStatus.deniedForever) {
      await VitalsPlace.openSettings(status!);
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _why = switch (status) {
        PlaceStatus.found => null,
        PlaceStatus.off => tr('Location is turned off on this phone.'),
        PlaceStatus.deniedForever => tr(
          'Location is blocked for this app. Allow it in Settings.',
        ),
        _ => tr('Location is unavailable right now.'),
      };
    });
  }

  // The list has "Use my location" in it too, which saves a new place.
  Future<void> _chooseState() async {
    setState(() => _why = null);
    final before = VitalsPlace.kept.value;
    await pickAroundYouState(context);
    if (identical(before, VitalsPlace.kept.value)) return;
    await VitalsRepository.forget();
    VitalsPlace.changes.value++;
  }

  Future<void> _stop() async {
    await VitalsPlace.stop();
    await VitalsRepository.forget();
    AroundYou.forgetPlace();
    VitalsPlace.changes.value++;
    if (mounted) setState(() => _why = null);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: ListenableBuilder(
        listenable: Listenable.merge([
          VitalsPlace.kept,
          AroundYou.state,
          AroundYou.choices,
        ]),
        builder: (context, _) {
          final place = VitalsPlace.kept.value;
          final picked = AroundYou.chosen ? AroundYou.state.value : null;
          final where = [
            for (final name in {place?.city, place?.state})
              if (name != null) localName(name),
          ].join(', ');
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  picked != null
                      ? localName(picked)
                      : place == null
                      ? tr('Not shared')
                      : where.isEmpty
                      ? tr('Location')
                      : where,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                subtitle: picked != null
                    ? Text(tr('Chosen by you for Around You news.'))
                    : place != null
                    ? Text(
                        tr('Saved on this phone and used until you change it.'),
                      )
                    : null,
              ),
              ListTile(
                leading: const Icon(Icons.my_location_rounded),
                title: Text(_busy ? tr('Checking…') : tr('Use my location')),
                subtitle: _why == null ? null : Text(_why!),
                onTap: _busy ? null : _use,
              ),
              ListTile(
                leading: const Icon(Icons.map_outlined),
                title: Text(tr('Choose your state')),
                onTap: _busy ? null : _chooseState,
              ),
              if (place != null)
                ListTile(
                  leading: const Icon(Icons.location_off_outlined),
                  title: Text(tr('Stop using my location')),
                  onTap: _busy ? null : _stop,
                ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: Text(tr('Open settings')),
                onTap: () => VitalsPlace.openSettings(PlaceStatus.denied),
              ),
              const SizedBox(height: 8),
            ],
          );
        },
      ),
    ),
  );
}
