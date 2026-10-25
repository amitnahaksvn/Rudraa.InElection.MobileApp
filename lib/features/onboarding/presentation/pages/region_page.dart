import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/notifications/push_notifications.dart';
import '../../../../core/region/region.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../widgets/region_picker.dart';

/// Country and time zone, from You > Settings: the same choice onboarding
/// offers, saved on Save.
class RegionPage extends StatefulWidget {
  const RegionPage({super.key});

  static const Key saveKey = ValueKey('regionSave');

  /// The row's value in Settings: `India · GMT+5:30`, or the device's clock
  /// when no zone has been chosen.
  static String summary() {
    final country = Region.country(OnboardingStorage.countryCode);
    final offset = Region.offsetLabel(Region.alertOffset());
    // Not chosen: alerts follow the device's own clock.
    return country == null
        ? '${tr('Automatic')} · $offset'
        : '${tr(country.name)} · $offset';
  }

  @override
  State<RegionPage> createState() => _RegionPageState();
}

class _RegionPageState extends State<RegionPage> {
  late Country _country = Region.initialCountry();
  late String _zone = Region.suggestedZone(_country);
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    await OnboardingStorage.setRegion(_country.code, _zone);
    // Alerts already on move to this zone's topic now.
    await PushNotifications.refresh();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      appBar: AppBar(
        backgroundColor: c.page,
        foregroundColor: c.ink,
        title: Text(
          tr('Country & time zone'),
          style: GoogleFonts.publicSans(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(
                        'Alerts follow your time zone: no high-priority alerts between 9 PM and 6 AM your time.',
                      ),
                      style: GoogleFonts.publicSans(
                        color: c.inkSoft,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    RegionPicker(
                      country: _country,
                      zone: _zone,
                      onChanged: (r) => setState(() {
                        _country = r.country;
                        _zone = r.zone;
                      }),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: RegionPage.saveKey,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _saving ? null : _save,
                  child: Text(
                    tr('Save'),
                    style: GoogleFonts.publicSans(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
