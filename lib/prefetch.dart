import 'dart:async';

import 'core/network/api_client.dart';
import 'features/explore/data/election_repository.dart';
import 'features/map/data/repositories/map_repository.dart';
import 'features/summary/data/news_summary_repository.dart';
import 'features/summary/domain/news_summary.dart';

/// Reads what the summary and the map open with, just after the app starts,
/// while the reader is still on the feed. Their answers are kept for a while
/// (see [ApiClient.getPublic]), so opening either one finds its data already
/// there instead of waiting for the first read after a long time away.
///
/// Best effort: a read that fails is simply made again when the screen opens.
Future<void> prefetchScreens() async {
  await Future<void>.delayed(const Duration(seconds: 2));
  const client = ApiClient(timeout: Duration(seconds: 30));
  Future<void> quietly(Future<Object?> read) =>
      read.then<void>((_) {}, onError: (Object _) {});

  final summaries = NewsSummaryRepository();
  final maps = MapRepository(client);
  await Future.wait([
    quietly(summaries.getPage(SummaryKind.day)),
    quietly(summaries.getPage(SummaryKind.week)),
    quietly(_map(maps)),
  ]);
}

/// The reads the map makes when it opens: the years with results, the general
/// elections, and the results of the newest year.
Future<void> _map(MapRepository maps) async {
  const house = 'lok_sabha';
  final results = await Future.wait([
    maps.getYears(house: house),
    ElectionRepository(const ApiClient()).getElections(),
  ]);
  final years = <int>{
    ...(results[0] as List<int>),
    for (final e in (results[1] as List).where((e) => e.isGeneralElection))
      e.year as int,
  };
  if (years.isEmpty) return;
  final newest = years.reduce((a, b) => a > b ? a : b);
  await maps.getStateGovernments(year: newest, house: house);
}
