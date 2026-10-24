import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../localization/app_localizations.dart';

Future<void> openCivicSource(BuildContext context, String source) async {
  final uri = Uri.tryParse(source.trim());
  var opened = false;
  if (uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.isNotEmpty) {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      /* Show retry guidance below. */
    }
  }
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('Could not open this source. Please try again.')),
      ),
    );
  }
}

class SourceLink extends StatelessWidget {
  final String source;
  final String label;
  const SourceLink({
    super.key,
    required this.source,
    this.label = 'View source',
  });
  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(source.trim());
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      return SelectableText(trf('Source: {url}', {'url': source}));
    }
    return TextButton.icon(
      onPressed: () => openCivicSource(context, source),
      icon: const Icon(Icons.open_in_new, size: 16),
      label: Text(tr(label)),
    );
  }
}
