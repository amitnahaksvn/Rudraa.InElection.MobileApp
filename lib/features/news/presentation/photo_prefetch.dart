import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

import '../../../core/storage/data_saver_storage.dart';

/// Photo addresses already asked for, so a swipe back and forth does not ask again.
final Set<String> _requested = {};

/// Off in widget tests, which have no disk cache to write to.
bool photoPrefetchEnabled = true;

/// Starts downloading the photographs of the stories just ahead of the reader
/// into the same disk cache [CachedNetworkImage] reads, so by the time a story
/// is swiped to its photo is already on the phone and draws at once instead of
/// waiting for the network. Nothing is decoded and nothing is held in memory,
/// and a failure is ignored - the photo then loads when its story opens, as before.
void prefetchPhotos(Iterable<String?> urls) {
  if (!photoPrefetchEnabled || DataSaverStorage.isEnabled) return;
  for (final url in urls) {
    if (url == null || url.isEmpty || !_requested.add(url)) continue;
    DefaultCacheManager()
        .getSingleFile(url)
        .then(
          (_) {},
          onError: (_) {
            _requested.remove(url);
          },
        );
  }
}

/// Decodes the photographs of the very next stories into memory, as wide as
/// the story draws them. A photo only on disk is still read and decoded after
/// the swipe, and the loading effect showed while it was; one already in
/// memory draws on the first frame.
Future<void> precachePhotos(BuildContext context, Iterable<String?> urls) {
  if (DataSaverStorage.isEnabled) return Future<void>.value();
  final width =
      (MediaQuery.sizeOf(context).width *
              MediaQuery.devicePixelRatioOf(context))
          .round();
  final done = <Future<void>>[];
  for (final url in urls) {
    if (url == null || url.isEmpty) continue;
    done.add(
      precacheImage(
        // The same key the story's own image asks the memory cache for.
        ResizeImage.resizeIfNeeded(
          width,
          null,
          CachedNetworkImageProvider(url),
        ),
        context,
        onError: (_, _) {},
      ),
    );
  }
  return Future.wait(done).then((_) {});
}
