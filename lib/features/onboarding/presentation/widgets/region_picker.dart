import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/region/region.dart';
import '../../../../core/widgets/civic_widgets.dart';

/// The reader's country and, from that country's zones, their time zone.
///
/// Choosing a country suggests its zone: the one the device's clock is on if
/// the country has it, else the country's main zone. A country with one zone
/// shows just that; one with several lists them, each with its offset today.
class RegionPicker extends StatelessWidget {
  final Country country;
  final String zone;
  final ValueChanged<({Country country, String zone})> onChanged;

  const RegionPicker({
    super.key,
    required this.country,
    required this.zone,
    required this.onChanged,
  });

  static const Key countryKey = ValueKey('regionCountry');

  /// The flag of an ISO 3166 country, drawn from its two regional indicators.
  static String flagOf(String code) => String.fromCharCodes(
    code.toUpperCase().codeUnits.map((u) => 0x1F1E6 + u - 0x41),
  );

  Future<void> _pickCountry(BuildContext context) async {
    final picked = await showModalBottomSheet<Country>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: civicColors(context).surface,
      builder: (_) => const _CountrySheet(),
    );
    if (picked == null) return;
    onChanged((country: picked, zone: Region.suggestedZone(picked)));
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final label = GoogleFonts.publicSans(
      color: c.inkSoft,
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('COUNTRY'), style: label),
        const SizedBox(height: 8),
        _Row(
          key: countryKey,
          leading: Text(
            flagOf(country.code),
            style: const TextStyle(fontSize: 22),
          ),
          title: tr(country.name),
          trailing: Icon(Icons.expand_more_rounded, color: c.inkSoft),
          selected: true,
          onTap: () => _pickCountry(context),
        ),
        const SizedBox(height: 22),
        Text(tr('TIME ZONE'), style: label),
        const SizedBox(height: 8),
        for (final z in country.zones) ...[
          _Row(
            key: ValueKey('zone:$z'),
            leading: Icon(
              z == zone
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: z == zone ? c.accent : c.inkFaint,
            ),
            title: Region.cityOf(z),
            trailing: Text(
              Region.offsetLabel(Region.offsetOf(z)),
              style: GoogleFonts.publicSans(
                color: c.inkSoft,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            selected: z == zone,
            onTap: () => onChanged((country: country, zone: z)),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  final Widget leading;
  final String title;
  final Widget trailing;
  final bool selected;
  final VoidCallback onTap;

  const _Row({
    super.key,
    required this.leading,
    required this.title,
    required this.trailing,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Material(
      color: selected ? c.accentSoft : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: selected ? c.accent : c.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.publicSans(
                    color: c.ink,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Every country, searchable by name or code.
class _CountrySheet extends StatefulWidget {
  const _CountrySheet();

  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final q = _query.trim().toLowerCase();
    // India first: it is where nearly every reader is.
    final countries = [
      ...kCountries.where((x) => x.code == 'IN'),
      ...kCountries.where((x) => x.code != 'IN'),
    ].where(
      (x) =>
          q.isEmpty ||
          x.name.toLowerCase().contains(q) ||
          tr(x.name).toLowerCase().contains(q) ||
          x.code.toLowerCase() == q,
    ).toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr('Search countries'),
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: c.surface2,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: countries.length,
              itemBuilder: (context, i) {
                final country = countries[i];
                return ListTile(
                  key: ValueKey('country:${country.code}'),
                  leading: Text(
                    RegionPicker.flagOf(country.code),
                    style: const TextStyle(fontSize: 22),
                  ),
                  title: Text(
                    tr(country.name),
                    style: GoogleFonts.publicSans(color: c.ink, fontSize: 15),
                  ),
                  onTap: () => Navigator.of(context).pop(country),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
