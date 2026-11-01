import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/branding/app_brand.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/localization/app_localizations.dart';

/// The link an invitation carries: one address that sends a phone to its own
/// store and anyone else to the site, so the sender needn't know what the
/// person they are telling about the app is holding. Served by the API's
/// `/get` route on the same host as a shared story.
final Uri kGetAppLink = Uri.parse('$kShareBaseUrl/get');

/// What an invitation says. Short: it is read in a chat thread, under a name
/// the recipient already knows, and the link does the rest.
String appShareText() =>
    '${trf('{app} — {tagline}', {'app': kAppName, 'tagline': kAppTagline})}\n'
    '${tr('Indian politics, explained: elections, parties, candidates and the money behind them.')}\n'
    '$kGetAppLink';

/// Opens the system share sheet with [appShareText], the way a reader passes
/// the app on to someone.
///
/// The sheet rather than the contact book on purpose. iOS and Android both put
/// frequent contacts at the top of it, so the reader reaches the same people
/// without this app asking for the contacts permission — which would mean a
/// new App Store privacy disclosure, a Play Data safety declaration and a
/// sensitive-permission review, for a list the sheet already shows.
Future<void> shareApp(BuildContext context) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null || !box.hasSize
      ? null
      : box.localToGlobal(Offset.zero) & box.size;
  try {
    await SharePlus.instance.share(
      ShareParams(
        text: appShareText(),
        subject: trf('Try {app}', {'app': kAppName}),
        sharePositionOrigin: origin,
      ),
    );
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Could not open sharing. Please try again.'))),
    );
  }
}
