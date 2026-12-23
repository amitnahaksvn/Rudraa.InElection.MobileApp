import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/ads/data/seen_ads.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// The native side: what the ad under each key says.
  var ads = <String, String>{};
  var time = DateTime(2026, 1, 1, 9);

  setUp(() {
    SeenAds.reset();
    time = DateTime(2026, 1, 1, 9);
    SeenAds.now = () => time;
    messenger.setMockMethodCallHandler(
      SeenAds.channel,
      (call) async => ads.remove(call.arguments),
    );
  });
  tearDown(() => messenger.setMockMethodCallHandler(SeenAds.channel, null));

  Future<bool> load(String ad) {
    final key = SeenAds.newKey();
    ads[key] = ad;
    return SeenAds.allow(key);
  }

  test('One ad is shown twice an hour and no more', () async {
    expect(await load('Acme | Buy'), isTrue);
    expect(await load('Acme | Buy'), isTrue);
    expect(await load('Acme | Buy'), isFalse);
    expect(await load('Other | Try'), isTrue, reason: 'another ad still shows');

    time = time.add(SeenAds.window);
    expect(await load('Acme | Buy'), isTrue);
  });

  test('An ad that cannot be told apart is let through', () async {
    for (var i = 0; i < 3; i++) {
      expect(await SeenAds.allow(SeenAds.newKey()), isTrue);
    }
    messenger.setMockMethodCallHandler(SeenAds.channel, null);
    expect(await SeenAds.allow(SeenAds.newKey()), isTrue);
  });
}
