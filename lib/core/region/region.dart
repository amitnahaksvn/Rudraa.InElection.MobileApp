/// The reader's time zone, which decides when alerts may arrive.
///
/// Alerts go to a topic per UTC offset and the API holds each topic's high
/// alerts back from 9 PM to 6 AM on that offset's clock, so [alertOffset] is
/// what keeps a reader's nights quiet. It is always the phone's own clock: the
/// app no longer asks for a country or time zone.
class Region {
  /// The offset the reader's alerts follow: the phone's clock at [at] (now by
  /// default), daylight saving included.
  static Duration alertOffset({DateTime? at}) =>
      (at ?? DateTime.now()).timeZoneOffset;

  /// The topic suffix for [offset], as the API names it: `p0530`, `m0330`.
  static String topicKey(Duration offset) {
    final minutes = offset.inMinutes.abs();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${offset.isNegative ? 'm' : 'p'}${two(minutes ~/ 60)}${two(minutes % 60)}';
  }

  /// `GMT+5:30`, `GMT−3`, `GMT`.
  static String offsetLabel(Duration offset) {
    if (offset == Duration.zero) return 'GMT';
    final minutes = offset.inMinutes.abs();
    final rest = minutes % 60;
    return 'GMT${offset.isNegative ? '−' : '+'}${minutes ~/ 60}'
        '${rest == 0 ? '' : ':${rest.toString().padLeft(2, '0')}'}';
  }
}
