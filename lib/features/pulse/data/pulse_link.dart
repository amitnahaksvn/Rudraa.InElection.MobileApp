import '../../../core/constants/api_constants.dart';

/// The shareable address of a Pulse topic: `{host}/p/{incidentId}`, or
/// `civix://pulse/{incidentId}` by custom scheme. With the app the link opens
/// the topic's own screen; without it, a page shows the topic and the stores.
class PulseLink {
  static Uri share(String incidentId) =>
      Uri.parse('$kShareBaseUrl/p/$incidentId');

  /// The topic [uri] names, or null when it isn't a Pulse link. Strict, as a
  /// link arrives from outside the app.
  static String? incidentIdOf(Uri uri) {
    final parts = [
      if (uri.scheme == 'civix') uri.host,
      ...uri.pathSegments.where((s) => s.isNotEmpty),
    ];
    final kind = switch (uri.scheme) {
      'civix' => 'pulse',
      'https' || 'http' => 'p',
      _ => null,
    };
    final id = parts.length == 2 && parts.first == kind ? parts.last : null;
    return id != null && RegExp(r'^[0-9a-fA-F]{24}$').hasMatch(id) ? id : null;
  }
}
