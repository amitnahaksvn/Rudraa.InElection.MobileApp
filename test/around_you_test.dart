import 'package:in_election/core/network/api_client.dart';
import 'package:in_election/features/news/data/around_you.dart';
import 'package:in_election/features/news/data/repositories/news_repository.dart';
import 'package:in_election/features/news/domain/entities/feed_tab.dart';
import 'package:in_election/features/vitals/data/vitals_location.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Paths extends ApiClient {
  final paths = <String>[];

  @override
  Future<dynamic> getPublic(String path, {Duration? cacheFor}) async {
    paths.add(path);
    return {'items': <dynamic>[], 'nextCursor': null};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  VitalsPlace at = const VitalsPlace(PlaceStatus.denied);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    at = const VitalsPlace(PlaceStatus.denied);
    AroundYou.locate = ({required ask}) async => at;
    await AroundYou.init();
  });

  Future<List<String>> read() async {
    final client = _Paths();
    await NewsRepository(client: client).getFeed(tab: FeedTab.aroundYou);
    return client.paths;
  }

  test('with no state nothing is asked of the server', () async {
    expect(await read(), isEmpty);
  });

  test('the phone\'s state is read, and follows the reader', () async {
    at = const VitalsPlace(PlaceStatus.found, state: 'Tamil Nadu');
    expect(await read(), ['/api/NewsFeed?limit=25&tab=state&state=Tamil+Nadu']);
    at = const VitalsPlace(PlaceStatus.found, state: 'Goa');
    expect(await read(), ['/api/NewsFeed?limit=25&tab=state&state=Goa']);
  });

  test('a picked state stands, and is kept', () async {
    at = const VitalsPlace(PlaceStatus.found, state: 'Goa');
    await AroundYou.choose('Kerala');
    await AroundYou.init();
    expect(await read(), ['/api/NewsFeed?limit=25&tab=state&state=Kerala']);
    expect(await AroundYou.useLocation(), isTrue);
    expect(AroundYou.state.value, 'Goa');
  });

  test('with no location, a picked state is not lost', () async {
    await AroundYou.choose('Kerala');
    expect(await AroundYou.useLocation(), isFalse);
    expect(AroundYou.state.value, 'Kerala');
  });
}
