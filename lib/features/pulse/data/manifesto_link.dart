import '../../../core/constants/api_constants.dart';

/// The shareable address of a state's manifesto page: `{host}/m/{incidentId}`,
/// or `civix://manifesto/{incidentId}` by custom scheme.
class ManifestoLink {
  static Uri share(String incidentId) =>
      Uri.parse('$kShareBaseUrl/m/$incidentId');

  /// The election a manifesto page's file is named for.
  static String? idOfFile(String? url) {
    final name = Uri.tryParse(url ?? '')?.pathSegments.lastOrNull;
    return _id(name?.replaceFirst(RegExp(r'\.json$'), ''));
  }

  /// The election [uri] names, or null when it isn't a manifesto link. Strict,
  /// as a link arrives from outside the app.
  static String? incidentIdOf(Uri uri) {
    final parts = [
      if (uri.scheme == 'civix') uri.host,
      ...uri.pathSegments.where((s) => s.isNotEmpty),
    ];
    final kind = switch (uri.scheme) {
      'civix' => 'manifesto',
      'https' || 'http' => 'm',
      _ => null,
    };
    return parts.length == 2 && parts.first == kind ? _id(parts.last) : null;
  }

  static String? _id(String? value) =>
      value != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(value)
      ? value
      : null;
}
