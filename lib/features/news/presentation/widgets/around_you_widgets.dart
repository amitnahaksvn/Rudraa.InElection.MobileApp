import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/names.dart';
import '../../../vitals/data/vitals_location.dart';
import '../../../vitals/presentation/vitals_view.dart';
import '../../data/around_you.dart';

/// Where a story in Around You is, on its photograph: "Bengaluru, KA" when it
/// names a district, else the state. A label only: the state the tab shows is
/// changed from You's Location setting.
class AroundYouChip extends StatelessWidget {
  static const chipKey = ValueKey('aroundYouState');

  /// The story's own state, else the one the tab is showing.
  final String? state;

  /// The district or city the story names, if it does.
  final String? district;

  const AroundYouChip({super.key, this.state, this.district});

  @override
  Widget build(BuildContext context) {
    final label = AroundYou.placeLabel(state, district);
    if (label == null) return const SizedBox.shrink();
    // Drawn as the like/dislike pill beside it is: the same height, frosted
    // dark fill, fine light edge, shadow, icon size and lettering.
    final radius = BorderRadius.circular(999);
    return IgnorePointer(
      child: DecoratedBox(
        key: chipKey,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 12,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0xB30A141C),
                borderRadius: radius,
                border: Border.all(color: const Color(0x33FFFFFF)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.place_outlined,
                    size: 19,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _gets = <LocationPerk>[
  LocationPerk(
    Icons.account_balance_rounded,
    'Government',
    'Decisions and\nnew schemes',
    Color(0xFF3FA9F5),
    null,
  ),
  LocationPerk(
    Icons.directions_transit_rounded,
    'Transport',
    'Metro, buses,\nroads and rail',
    Color(0xFF35E0A1),
    null,
  ),
  LocationPerk(
    Icons.water_drop_rounded,
    'Water & Power',
    'Supply cuts\nand limits',
    Color(0xFFFFA726),
    null,
  ),
  LocationPerk(
    Icons.wb_cloudy_rounded,
    'Weather',
    'Rain, floods\nand alerts',
    Color(0xFFFFC53D),
    'assets/vitals/weather.png',
  ),
  LocationPerk(
    Icons.gavel_rounded,
    'Courts & Safety',
    'Rulings and\npublic safety',
    Color(0xFFB0BEC5),
    null,
  ),
  LocationPerk(
    Icons.newspaper_rounded,
    'More Stories',
    'Other news from\nyour state',
    Color(0xFF9B6BFF),
    null,
  ),
];

/// What Around You shows with no state: the same ask as the Vitals page, with
/// picking a state as the other way in.
class AroundYouAsk extends StatefulWidget {
  final double topInset;

  const AroundYouAsk({super.key, required this.topInset});

  @override
  State<AroundYouAsk> createState() => _AroundYouAskState();
}

class _AroundYouAskState extends State<AroundYouAsk>
    with WidgetsBindingObserver {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the phone's settings, location may have been turned on.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) AroundYou.recheck();
  }

  Future<void> _allow() async {
    final status = AroundYou.placeStatus.value;
    if (status == PlaceStatus.off || status == PlaceStatus.deniedForever) {
      await VitalsPlace.openSettings(status!);
      return;
    }
    setState(() => _busy = true);
    final found = await AroundYou.useLocation();
    if (!mounted) return;
    setState(() => _busy = false);
    // Refused or not to be had: the other way in opens by itself.
    if (!found) await pickAroundYouState(context, locationFailed: true);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<PlaceStatus?>(
    valueListenable: AroundYou.placeStatus,
    builder: (context, status, _) => LocationAsk(
      key: const ValueKey('aroundYou-needs-location'),
      topInset: widget.topInset,
      name: tr('Around You'),
      about: tr(
        'Get the news from your state —\ngovernment, transport, water, weather and more.',
      ),
      status: status ?? PlaceStatus.denied,
      // A place was found, but in no state we have news for.
      note: status == PlaceStatus.found
          ? tr('Location is unavailable. Choose your state instead.')
          : null,
      busy: _busy,
      onAllow: _allow,
      otherWay: TextButton(
        onPressed: () => pickAroundYouState(context),
        child: Text(tr('Choose your state')),
      ),
      gets: _gets,
      privacy: tr('Only your state’s name is sent to get the news.'),
    ),
  );
}

/// The list of states to pick from, searchable, with the phone's own location
/// first.
Future<void> pickAroundYouState(
  BuildContext context, {
  bool locationFailed = false,
}) async {
  final picked = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _StatePicker(locationFailed: locationFailed),
  );
  if (picked != null) await AroundYou.choose(picked);
}

/// Pops with the state picked. The phone's own location is taken up here, so
/// that the list stays open when there is none to be had.
class _StatePicker extends StatefulWidget {
  /// Location was just asked for and not given.
  final bool locationFailed;
  const _StatePicker({required this.locationFailed});

  @override
  State<_StatePicker> createState() => _StatePickerState();
}

class _StatePickerState extends State<_StatePicker>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  late bool _failed = widget.locationFailed;
  bool _busy = false, _inSettings = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  // Back from the settings this list sent the reader to.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_inSettings) return;
    _inSettings = false;
    _takeLocation();
  }

  Future<void> _useLocation() async {
    final status = AroundYou.placeStatus.value;
    if (status == PlaceStatus.off || status == PlaceStatus.deniedForever) {
      _inSettings = true;
      await VitalsPlace.openSettings(status!);
      return;
    }
    await _takeLocation();
  }

  Future<void> _takeLocation() async {
    if (_busy) return;
    setState(() => _busy = true);
    final found = await AroundYou.useLocation();
    if (!mounted) return;
    if (found) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = false;
      _failed = true;
    });
  }

  /// Why the phone's location is not on offer, if it is not.
  String? _why(PlaceStatus? status) => switch (status) {
    PlaceStatus.off => tr('Location is turned off on this phone.'),
    PlaceStatus.deniedForever => tr(
      'Location is blocked for this app. Allow it in Settings.',
    ),
    _ =>
      _failed
          ? tr('Location is unavailable. Choose your state instead.')
          : null,
  };

  /// The states whose name has what was typed, in English or as shown.
  List<String> _matching(String typed) => [
    for (final name in AroundYou.states)
      if (name.toLowerCase().contains(typed) ||
          localName(name).toLowerCase().contains(typed))
        name,
  ];

  @override
  Widget build(BuildContext context) {
    final typed = _search.text.trim().toLowerCase();
    final found = _matching(typed);
    return Padding(
      // Above the keyboard, so the matches stay in sight while typing.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                // With one match left, the keyboard's search key takes it.
                onSubmitted: (text) {
                  // Matched again here: the list may not have redrawn yet.
                  final left = _matching(text.trim().toLowerCase());
                  if (left.length == 1) Navigator.pop(context, left.single);
                },
                decoration: InputDecoration(
                  isDense: true,
                  hintText: tr('Search states'),
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          tooltip: MaterialLocalizations.of(
                            context,
                          ).clearButtonTooltip,
                          onPressed: () => setState(_search.clear),
                        ),
                  filled: true,
                  // A tint of the text colour, so the box shows in light and dark.
                  fillColor: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.07),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  if (typed.isEmpty)
                    ValueListenableBuilder<PlaceStatus?>(
                      valueListenable: AroundYou.placeStatus,
                      builder: (context, status, _) => ListTile(
                        leading: const Icon(Icons.my_location_rounded),
                        title: Text(
                          _busy ? tr('Checking…') : tr('Use my location'),
                        ),
                        subtitle: switch (_why(status)) {
                          final why? => Text(why),
                          null => null,
                        },
                        onTap: _busy ? null : _useLocation,
                      ),
                    ),
                  for (final name in found)
                    ListTile(
                      title: Text(localName(name)),
                      selected: name == AroundYou.state.value,
                      trailing: name == AroundYou.state.value
                          ? const Icon(Icons.check_rounded)
                          : null,
                      onTap: () => Navigator.pop(context, name),
                    ),
                  if (found.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        tr('No state found'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
