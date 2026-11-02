import 'package:flutter_cache_manager/flutter_cache_manager.dart';

/// Photo addresses already asked for, so a swipe back and forth does not ask again.
final Set<String> _requested = {};

/// Starts downloading the photographs of the stories just ahead of the reader
/// into the same disk cache [CachedNetworkImage] reads, so by the time a story
/// is swiped to its photo is already on the phone and draws at once instead of
/// waiting for the network. Nothing is decoded and nothing is held in memory,
/// and a failure is ignored - the photo then loads when its story opens, as before.
void prefetchPhotos(Iterable<String?> urls) {
  for (final url in urls) {
    if (url == null || url.isEmpty || !_requested.add(url)) continue;
    DefaultCacheManager().getSingleFile(url).then(
      (_) {},
      onError: (_) => _requested.remove(url),
    );
  }
}
